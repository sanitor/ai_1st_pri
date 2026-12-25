const {question,clean}=require('./question.cjs')
const {linkedSession,required,key,sentence} = require('../shared.cjs')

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
async function load(socket,signal,checkVersion,summaries,hover,detail,answer,instance) {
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
    signal.throwIfAborted()
    const id = 'classroom-'+(++sequence)
    socket.send(JSON.stringify({id,method,params}))
    const reply = await receive('id',id)
    if (reply.ok!==true || reply.result==null) throw Error('Invalid response')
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
        .map(w=>[required(w.id),{name:required(w.name),branch:w.branch||"",root:w.worktreePath}])))
    }
    const seats = []
    let send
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
      const {completion,needsInput,execution,queuedCount,backgroundWork}=row.state
      if (completion?.completionId && seat.mode==='done') seat.eventId=key(seat.id,completion.completionId)
      if (detail===seat.id && summaries && !answer && ['done','idle'].includes(seat.mode) && completion?.completionId) {
        try {
          const data=await rpc('session.getMessages',{sessionId:session,workspaceId:space})
          const last=data.messages.at(-1)
          if (last?.role==='assistant' && Array.isArray(last.content)) {
            const text=last.content.filter(c=>c.type==='text').map(c=>c.text).join('\n')
            if (text) {
              Object.assign(seat,require('../seat_summary.cjs').hoverDetails({lastAssistantMessage:text}))
              seat.root=info.root
              seat.lastAssistantMessage=text
              delete seat.summary
            }
          }
        } catch { signal.throwIfAborted() }
      }
      if (hover===seat.id && summaries) {
        const req=needsInput?.request
        async function verified(receipt) {
          if (receipt.ok!==true) return {ok:false}
          const latest=await rpc('session.stateList',{})
          const updated=latest.filter(r=>r.sessionId===session && r.workspaceId===space && r.projectId===project)
          return {ok:updated.length===1 && updated[0].state.needsInput?.interactionId!==needsInput.interactionId}
        }
        if (needsInput?.kind==='tool-response') {
          let action
          try {
            const data=await rpc('session.getMessages',{sessionId:session,workspaceId:space})
            action=question(data.messages,needsInput,instance,seat.id)
          } catch { signal.throwIfAborted() }
          if (action) {
            seat.prompt=action.prompt
            send=async a=>{
              const response=action.response(a)
              if (!response) return {ok:false}
              return verified(await rpc('session.respondToTool',{sessionId:session,toolCallId:needsInput.toolCallId,response}))
            }
          } else seat.hint='unsupported'
        } else if (needsInput?.kind==='dialog' && req?.sessionId===session && clean(req.id) &&
            needsInput.interactionId==='dialog:'+req.id && !req.toolCallId && !req.toolInput &&
            clean(req.title) && (req.kind==='input' || (req.kind==='select' &&
            Array.isArray(req.options) && req.options.length>=2 && req.options.length<=8 &&
            req.options.every(clean) && new Set(req.options).size===req.options.length))) {
          const options=req.kind==='select'?req.options:[]
          seat.prompt={kind:options.length?'question':'input',token:key(instance,seat.id,needsInput),
            multiple:false,question:req.title,options}
          send=async a=>{
            if (!Array.isArray(a.indices)) return {ok:false}
            const choice=a.indices[0]
            if (options.length ? (a.indices.length!==1 || !Number.isInteger(choice) || !options[choice] || a.text!==undefined)
                               : (a.indices.length || !sentence(a.text,true))) return {ok:false}
            return verified(await rpc('session.extUiReply',{response:{id:req.id,value:options[choice]??a.text}}))
          }
        } else if (needsInput) seat.hint='unsupported'
        else if (completion?.outcome==='succeeded' && completion.completionId && execution==='idle' &&
                 queuedCount===0 && backgroundWork===false) {
          seat.prompt={kind:'follow',multiple:false,question:'',options:[],token:key(instance,seat.id,completion)}
          send=async a=>{
            if (!sentence(a.text,true) || !Array.isArray(a.indices) || a.indices.length) return {ok:false}
            // nudge is reserved for control messages. A user follow-up is
            // a plain prompt, only after checking the idle completion again.
            const fresh=await rpc('session.stateList',{})
            const target=fresh.filter(r=>r.sessionId===session && r.workspaceId===space && r.projectId===project)
            const state=target[0]?.state
            if (target.length!==1 || state?.completion?.completionId!==completion.completionId ||
                state.execution!=='idle' || state.needsInput || state.backgroundWork!==false || state.queuedCount!==0)
              return {ok:false,changed:true}
            const receipt=await rpc('session.prompt',{sessionId:session,text:a.text})
            return {ok:receipt.ok===true}
          }
        }
      }
      seats.push(seat)
    }
    if (answer) {
      const matches=seats.filter(s=>s.id===answer.id)
      if (matches.length!==1 || !send || matches[0].prompt?.token!==answer.token) return {ok:false,changed:true}
      signal.throwIfAborted()
      return await send(answer)
    }
    return seats
  } finally {
    signal.removeEventListener('abort',fail)
    socket.close()
  }
}

function create({signal,checkVersion},connect=url=>new WebSocket(url),locate=discover,show=navigate) {
  async function read(endpoint,summaries,hover,detail,answer) {
    signal.throwIfAborted()
    return load(connect('ws://127.0.0.1:'+endpoint.port+'/ws?protocol=147'),
      AbortSignal.any([signal,AbortSignal.timeout(5000)]),checkVersion,summaries,hover,detail,answer,[endpoint.pid,endpoint.port])
  }
  return {
    async snapshot(summaries,hover,detail) { return read(await locate(signal),summaries,hover,detail) },
    async answer(input) { return read(await locate(signal),true,input.id,null,input) },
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
