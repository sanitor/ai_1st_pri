const {execFile} = require('node:child_process')
const {promisify} = require('node:util')
const {statSync,readFileSync} = require('node:fs')
const {homedir} = require('node:os')
const path = require('node:path')
const {SourceError,required,linkedSession,browserPlugin,key,sentence} = require('../shared.cjs')

// Windows installers create .cmd launchers. Invoke their actual entry points
// directly, so a project path is never interpreted by cmd.exe.
function executable(env=process.env,home=homedir(),isFile=file=>statSync(file,{throwIfNoEntry:false})?.isFile(),runtime) {
  const dirs = [...(env.PATH || '').split(path.delimiter),
    path.join(home,'.local','bin'),path.join(home,'.t3','bin')]
  if (process.platform==='darwin') dirs.push('/opt/homebrew/bin','/usr/local/bin')
  if (process.platform==='linux') dirs.push('/usr/local/bin')
  if (env.APPDATA) dirs.push(path.join(env.APPDATA,'npm'))
  for (const value of dirs) {
    const dir = value.replace(/^"(.*)"$/,'$1')
    if (!path.isAbsolute(dir)) continue
    const file = path.join(dir,process.platform==='win32'?'t3.exe':'t3')
    if (isFile(file)) return {file,args:[]}
    if (process.platform!=='win32') continue
    const npm = path.join(dir,'node_modules','t3')
    const entry = path.join(npm,'bin','t3.mjs')
    if (isFile(entry)) {
      let version
      try { version = JSON.parse(readFileSync(path.join(npm,'package.json'),'utf8')).version }
      catch { continue }
      if (/^\d+\.\d+\.\d+$/.test(version)) {
        const cached = path.join(env.T3CODE_HOME||path.join(home,'.t3'),'runtime','versions',version,'t3.exe')
        if (isFile(cached)) return {file:cached,args:[]}
      }
      return {file:process.execPath,args:[entry]}
    }
  }
  if (runtime) {
    const dir = path.dirname(runtime)
    const archive = process.platform==='darwin'
      ? path.join(dir,'../Resources/app.asar')
      : process.platform==='linux'
        ? (['resources/server.asar','resources/app.asar'].map(rel=>path.join(dir,rel)).find(isFile) || path.join(dir,'resources/server.asar'))
        : path.join(dir,'resources/server.asar')
    return {file:runtime,args:[path.join(archive,'apps/server/dist/bin.mjs')],
      env:{...env,ELECTRON_RUN_AS_NODE:'1',T3CODE_DESKTOP_CLI_LAUNCHER:'1'}}
  }
  if (process.platform==='darwin') {
    const bundle = require('../macos.cjs').t3Bundle(env,home,isFile)
    if (bundle) return bundle
  }
  if (process.platform==='linux') {
    const bundle = require('../linux.cjs').t3Bundle(env,home,isFile)
    if (bundle) return bundle
  }
  if (env.LOCALAPPDATA) {
    const root = path.join(env.LOCALAPPDATA,'Programs','t3code')
    const file = path.join(root,'T3 Code (Beta).exe')
    const bundle = path.join(root,'resources','server.asar')
    if (isFile(file) && isFile(bundle)) {
      return {file,args:[path.join(bundle,'apps','server','dist','bin.mjs')],
        env:{...env,ELECTRON_RUN_AS_NODE:'1',T3CODE_DESKTOP_CLI_LAUNCHER:'1'}}
    }
  }
  throw new SourceError('cliMissing')
}

function threadLink(raw,id) {
  if (typeof raw !== 'string') return
  const match = /^(https:\/\/app\.t3\.codes\/threads\/|t3-thread:\/\/v2\/)([^/?#]+)\/([^/?#]+)$/.exec(raw)
  if (!match) return
  try {
    const parts = match.slice(2).map(decodeURIComponent)
    if (parts[1]!==id || parts.some(p=>!p.trim() || p==='.' || p==='..' || /[\/\\\x00-\x1f\x7f]/.test(p))) return
    return match[1]+parts.map(encodeURIComponent).join('/')
  } catch { return }
}

function desktopLink(url) {
  // Only called for a canonical, revalidated threadLink.
  return url.replace(/^(https:\/\/app\.t3\.codes\/threads\/|t3-thread:\/\/v2\/)/,'t3code://threads/')
}

function mode(row) {
  const status = required(row.status)
  if (row.waitingForInput===true) return 'wait'
  if (['preparing','queued','starting','running','waiting'].includes(status)) return 'write'
  if (['completed','idle'].includes(status)) return 'idle'
  if (['interrupted','failed','cancelled','rolled_back'].includes(status)) return 'error'
  throw Error('Unsupported T3 state')
}

function create({options,signal,checkVersion},run) {
  async function snapshot(summaries,hover,detail) {
    if (!Array.isArray(options.folders) || !options.folders.length) throw new SourceError('folders')
    if (!run) {
      const binary = options.binary || executable()
      run = async (args,text) => {
        const job=promisify(execFile)(binary.file,[...binary.args,...args],{env:binary.env,
          signal,windowsHide:true,timeout:8000,maxBuffer:16*1024*1024})
        if (text!==undefined && job.child.stdin) {
          job.child.stdin.on('error',()=>{})
          job.child.stdin.end(text)
        }
        return (await job).stdout
      }
    }
    checkVersion((await run(['--version'])).trim().replace(/^t3\s+/,''))
    const seats = new Map()
    for (const folder of new Set(options.folders)) {
      const rows = JSON.parse(await run(['thread','list','--project',required(folder),'--json']))
      if (!Array.isArray(rows)) throw Error('Invalid threads')
      for (const row of rows) {
        if (row.relationshipToParent==='subagent' || row.settled===true) continue
        const session = required(row.threadId)
        const seat = linkedSession({source:'t3code',project:row.projectId,name:path.basename(folder)||folder,
          space:row.projectId,workspace:'T3 Code · '+session.split(':').at(-1).slice(0,8),session,
          agent:row.providerInstanceId||'T3 Code',mode:mode(row),title:row.title,lastAssistantMessage:row.lastAssistantMessage,
          url:threadLink(row.link,session)},summaries)
        // T3 exposes a stable run ID but no read receipt. Let the classroom
        // compare consecutive snapshots, never light every historical thread.
        if (row.status==='completed' && seat.mode==='idle' && typeof row.latestRunId==='string' && row.latestRunId.trim())
          seat.completionKey=key(seat.id,row.latestRunId)
        if (summaries && (detail===seat.id || hover===seat.id)) {
          if (seat.mode==='wait') seat.hint='unsupported'
          if (seat.mode==='idle' && seat.canFocus) {
            // "send" can also answer whatever question is pending. Only
            // offer it on a finished run, after a separate thread check.
            try {
              const {thread,messages}=JSON.parse(await run(['thread','show',session,'--messages','1','--json']))
              const last=messages.at(-1)
              if (thread.threadId===session && thread.projectId===row.projectId &&
                  !thread.readOnly && !thread.settled && !thread.archived && !thread.delegatedFrom &&
                  !thread.pendingQuestionRequestIds?.length && thread.latestRunId===row.latestRunId &&
                  (!thread.link || threadLink(thread.link,session)===seat.url) &&
                  ['completed','idle'].includes(thread.status) && thread.pendingRequestCount===0 &&
                  !thread.activeRunId && thread.latestRunId && !thread.waitingForInput &&
                  last?.role==='assistant' && last.runId===thread.latestRunId && typeof last.text==='string') {
                seat.root=thread.worktreePath || folder
                seat.lastAssistantMessage=last.text
                Object.assign(seat,require('../seat_summary.cjs').hoverDetails(seat))
                if (hover===seat.id) {
                  seat.prompt={kind:'follow',options:[],question:'',multiple:false,
                    token:key(seat.id,folder,seat.revision,thread.latestRunId,last.text)}
                  seat.destination={session}
                }
              }
            } catch { signal.throwIfAborted() }
          }
        }
        if (!seats.has(seat.id)) seats.set(seat.id,seat)
        else if (seat.id===hover || seat.id===detail) {
          const prior=seats.get(seat.id)
          delete prior.prompt
          delete prior.root
        }
      }
    }
    return [...seats.values()]
  }
  return {...browserPlugin(snapshot,desktopLink),async answer(input) {
    if (!sentence(input.text,true) || !Array.isArray(input.indices) || input.indices.length) return {ok:false}
    const row=(await snapshot(true,input.id)).find(s=>s.id===input.id)
    if (!row?.prompt || row.prompt.token!==input.token) return {ok:false,changed:true}
    signal.throwIfAborted()
    const {session}=row.destination
    const result=JSON.parse(await run(['thread','send',session,'-','--json'],input.text))
    return {ok:result.threadId===session && ['queued','started','restarted'].includes(result.delivery)}
  }}
}
module.exports = {create,threadLink,desktopLink,executable}
