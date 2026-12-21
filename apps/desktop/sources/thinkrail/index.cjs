const {linkedSession,required} = require('../shared.cjs')

const {discover,navigate} = require('./desktop.cjs')

function mode(state) {
  if (state.needsInput!=null) return 'wait'
  if (state.execution==='running' || state.backgroundWork===true) return 'write'
  const outcome = state.completion?.outcome
  if (['failed','interrupted','cancelled'].includes(outcome)) return 'error'
  return outcome && state.completionUnread===true ? 'done' : 'idle'
}

function segment(id) {
  if (['.','..'].includes(required(id)) || /[\/\\]/.test(id)) throw Error('Invalid route')
  return encodeURIComponent(id)
}

// The protocol starts with a welcome event. Only one RPC is outstanding at a
// time so broadcasts and unrelated responses never enter a snapshot.
async function load(socket,signal,checkVersion,summaries) {
  let pending, sequence = 0, failure
  function fail() {
    failure = Error('ThinkRail disconnected')
    pending?.reject(failure)
  }
  function receive(key,value) {
    signal.throwIfAborted()
    if (failure) throw failure
    return new Promise((resolve,reject)=>{ pending = {key,value,resolve,reject} })
  }
  socket.addEventListener('message',({data})=>{
    try {
      const msg = JSON.parse(data)
      if (pending && msg[pending.key]===pending.value) {
        pending.resolve(msg)
        pending = null
      }
    } catch { fail() }
  })
  socket.addEventListener('error',fail)
  socket.addEventListener('close',fail)
  signal.addEventListener('abort',fail,{once:true})
  async function rpc(method,params) {
    const id = 'classroom-'+(++sequence)
    socket.send(JSON.stringify({id,method,params}))
    const reply = await receive('id',id)
    if (reply.ok!==true || !Array.isArray(reply.result)) throw Error('Invalid response')
    return reply.result
  }
  try {
    const {data} = await receive('channel','server.welcome')
    checkVersion(data.appVersion)
    const projects = new Map(data.projects.filter(p=>!p.closed).map(p=>[required(p.id),required(p.name)]))
    const rows = await rpc('session.stateList',{})
    const spaces = new Map()
    for (const projectId of new Set(rows.map(r=>required(r.projectId)))) {
      if (!projects.has(projectId)) continue
      const list = await rpc('workspace.list',{projectId,includeDiffStats:false})
      spaces.set(projectId,new Map(list.filter(w=>w.projectId===projectId && !w.deletionPending)
        .map(w=>[required(w.id),{name:required(w.name),branch:w.branch||""}])))
    }
    const seats = []
    for (const row of rows) {
      const {projectId:project,workspaceId:space,sessionId:session} = row
      const info = spaces.get(project)?.get(required(space))
      if (!info) continue
      const workspace = info.name
      const route = ['projects',project,'workspaces',space,'chats',session].map(segment).join('/')
      const seat = linkedSession({source:'thinkrail',project,name:projects.get(project),space,workspace,
        session,agent:'ThinkRail',mode:mode(row.state),title:row.title,lastAssistantMessage:row.lastAssistantMessage,prompt:row.firstPrompt,
        url:'thinkrail-desktop:'+route},summaries)
      seat.target = {path:'#/v1/'+route,branch:info.branch,projects:[...projects.values()],title:row.title}
      seats.push(seat)
    }
    return seats
  } finally {
    signal.removeEventListener('abort',fail)
    socket.close()
  }
}

function create({signal,checkVersion},connect=url=>new WebSocket(url),locate=discover,show=navigate) {
  async function read(endpoint,summaries) {
    signal.throwIfAborted()
    return load(connect('ws://127.0.0.1:'+endpoint.port+'/ws?protocol=147'),
      AbortSignal.any([signal,AbortSignal.timeout(5000)]),checkVersion,summaries)
  }
  return {
    async snapshot(summaries) { return read(await locate(signal),summaries) },
    async focus(id,revision) {
      const endpoint = await locate(signal)
      const seats = await read(endpoint,false)
      const matches = seats.filter(row=>row.id===id)
      if (matches.length!==1 || matches[0].revision!==revision) return {ok:false}
      const row = matches[0]
      const workspace = row.target.path.split('/chats/')[0]
      if (seats.some(other=>other!==row && other.target.path.startsWith(workspace+'/chats/') &&
          other.target.title===row.target.title)) row.target.title = null
      return show(endpoint,row,signal)
    }
  }
}
module.exports = {create}
