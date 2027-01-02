// One request per process. The catalog is bundled code, never a path from preferences.
const {artifacts}=require('./artifacts.cjs')
const catalog = require('./catalog.json')
const {createInterface} = require('node:readline')
const {SourceError, required} = require('./shared.cjs')

function plugin(id) {
  const spec = catalog.find(entry => entry.id === id)
  if (!spec || !/^[a-z][a-z0-9_]*$/.test(id)) throw new SourceError('unknownSource')
  return {spec, create:require('./'+id+'/index.cjs').create}
}

function versionWarning(actual, tested) {
  const match = typeof actual === 'string' && /^v?(\d+)\.(\d+)\.(\d+)(?:-[\w.-]+)?(?:\+[\w.-]+)?$/.exec(actual.trim())
  if (!match || match[1] !== tested.split('.')[0]) throw new SourceError('version')
  return match[2] === tested.split('.')[1] ? '' : match[0]
}

// Only the small view model crosses into Godot. Never forward provider objects.
function present(row, summaries, actions) {
  const questions = actions.length > 0
  const {id,projectId,projectName,agent,workspace,mode,linked,attention,canFocus=linked,revision=''} = row
  for (const key of [id,projectId,agent,workspace,projectName]) required(key)
  if (!['idle','wait','write','error','done'].includes(mode) ||
      [linked,attention,canFocus].some(x=>typeof x!=='boolean')) throw Error('Invalid session')
  const view = {id,projectId,projectName,agent,workspace,mode,linked,attention,canFocus,revision}
  if (linked && mode==='idle' && typeof row.completionKey==='string' && /^[a-f0-9]{64}$/.test(row.completionKey))
    view.completionKey=row.completionKey
  if (attention && typeof row.eventId==='string' && /^[a-f0-9]{64}$/.test(row.eventId)) view.eventId=row.eventId
  if (questions && linked && row.followKey) view.followKey=row.followKey
  if (summaries && linked && row.activity) view.activity=row.activity
  if (questions && linked && row.hint) view.hint=row.hint
  if (questions && linked && row.prompt && actions.includes(row.prompt.kind)) view.prompt = row.prompt
  if (summaries && linked && row.conversation) view.conversation=row.conversation
  if (summaries && linked && row.summary && row.summaryRole==='user') view.summaryRole='user'
  if (summaries && linked && row.reply) view.reply = row.reply
  if (summaries && linked && row.summary) view.summary = row.summary
  return view
}

async function dispatch(input, signal = new AbortController().signal, overrides={}) {
  const {spec,create} = plugin(input.source)
  let warning = ''
  const checkVersion = actual => { warning = versionWarning(actual,spec.version) }
  const options = {...overrides,folders:spec.folders ? input.folders : []}
  if (input.source==='orca' && Object.hasOwn(input,'orcaScope')) {
    if (typeof input.orcaScope!=='string' || (input.orcaScope!=='local' && !/^[a-f0-9]{64}$/.test(input.orcaScope)))
      throw Error('Invalid Orca host')
    options.orcaPoll={scope:input.orcaScope}
  }
  const source = create({spec,options,signal,checkVersion})
  try {
    const questions = spec.actions?.length > 0 && typeof source.answer === "function" && input.terminalQuestions===true &&
      input.summaries===true && ['darwin','win32','linux'].includes(process.platform)
    if (Object.hasOwn(input,'artifact')) {
      const {id,token}=input.artifact||{}
      if (input.summaries!==true || input.focus || input.answer || !/^[a-f0-9]{64}$/.test(id)) return {ok:false}
      const matches=(await source.snapshot(true,null,id)).filter(row=>row.id===id)
      const file=matches.length===1 && artifacts(matches[0]).find(item=>item.token===token)
      if (!file) return {ok:false,changed:true}
      return file.imageUrl?{ok:true,imageUrl:file.imageUrl}:{ok:true,file:file.file}
    }
    if (Object.hasOwn(input,'answer')) {
      if (!questions || input.focus || !input.answer || !/^[a-f0-9]{64}$/.test(input.answer.id)) return {ok:false}
      return await source.answer(input.answer)
    }
    if (input.focus) {
      if (!/^[a-f0-9]{64}$/.test(input.focus)) return {ok:false}
      return await source.focus(input.focus,input.revision)
    }
    const summaries = input.summaries === true
    const hover=summaries && /^[a-f0-9]{64}$/.test(input.hover)?input.hover:null
    const seats = (await source.snapshot(summaries,questions?hover:null,hover)).map(row=>{
      const view=present(row,summaries,questions ? spec.actions : [])
      if (row.id===hover) {
        const files=artifacts(row).map(({name,token,imageUrl})=>imageUrl?{name,token,external:true}:{name,token})
        if(files.length) view.artifacts=files
      }
      return view
    })
    if (new Set(seats.map(s=>s.id)).size !== seats.length) throw Error('Duplicate session')
    const reply={ok:true,seats,warning}
    if (options.orcaPoll) reply.orcaPoll=options.orcaPoll
    return reply
  } finally {
    await source.close?.()
  }
}

function failure(error) {
  const reason = error instanceof SourceError ? error.code :
    error.code === 'ORCA_CLI_MISSING' ? 'cliMissing' : 'offline'
  return {ok:false,reason}
}

async function handle(input,signal = new AbortController().signal) {
  plugin(input.source)
  const {installation,options} = await require('./install.cjs').inspect(input.source,signal,input.lookup)
  if (input.inspectOnly===true) return {ok:true,installation}
  const reply = await dispatch(input,signal,options).catch(failure)
  return {...reply,installation}
}

function serve(handler) {
  const controller = new AbortController()
  const lines = createInterface({input:process.stdin})
  let started = false
  const cancel = () => controller.abort()
  lines.once('close',cancel)
  lines.on('line',async line=>{
    if (started) return cancel()
    started = true
    let reply
    try {
      reply = await handler(JSON.parse(line),controller.signal)
    } catch(error) {
      reply = failure(error)
    }
    process.stdout.write(JSON.stringify(reply)+'\n',()=>process.exit(0))
  })
}
if (require.main === module) serve(handle)
module.exports = {handle,dispatch,serve,plugin,versionWarning}
