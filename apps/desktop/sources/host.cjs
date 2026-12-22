// One request per process. The catalog is bundled code, never a path from preferences.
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
function present(row, summaries) {
  const {id,projectId,projectName,agent,workspace,mode,linked,attention,canFocus=linked,revision=''} = row
  for (const key of [id,projectId,agent,workspace,projectName]) required(key)
  if (!['idle','wait','write','error','done'].includes(mode) ||
      [linked,attention,canFocus].some(x=>typeof x!=='boolean')) throw Error('Invalid session')
  const view = {id,projectId,projectName,agent,workspace,mode,linked,attention,canFocus,revision}
  if (summaries && linked && row.reply) view.reply = row.reply
  if (summaries && linked && row.summary) view.summary = row.summary
  return view
}

async function dispatch(input, signal = new AbortController().signal, overrides={}) {
  const {spec,create} = plugin(input.source)
  let warning = ''
  const checkVersion = actual => { warning = versionWarning(actual,spec.version) }
  const options = {...overrides,folders:spec.folders ? input.folders : []}
  const source = create({spec,options,signal,checkVersion})
  try {
    if (input.focus) {
      if (!/^[a-f0-9]{64}$/.test(input.focus)) return {ok:false}
      return await source.focus(input.focus,input.revision)
    }
    const summaries = input.summaries === true
    const seats = (await source.snapshot(summaries)).map(row=>present(row,summaries))
    if (new Set(seats.map(s=>s.id)).size !== seats.length) throw Error('Duplicate session')
    return {ok:true,seats,warning}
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
