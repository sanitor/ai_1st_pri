const fs = require('node:fs')
const path = require('node:path')
const {homedir} = require('node:os')
const {promisify} = require('node:util')
const exec = promisify(require('node:child_process').execFile)
const {SourceError} = require('../shared.cjs')

function parseStarts(text) {
  const starts = []
  let pid
  for (const line of text.split('\n')) {
    if (!/logging initialized|listening on port/.test(line)) continue
    let row
    try { row = JSON.parse(line) } catch { continue }
    if (row.scope==='log') pid = Number(/^logging initialized \(thinkrail .+?, pid (\d+),/.exec(row.msg)?.[1])
    if (pid && row.scope==='host') {
      const port = Number(/^listening on port (\d+)$/.exec(row.msg)?.[1])
      if (port>0 && port<=65535) starts.push({pid,port})
    }
  }
  return starts.reverse()
}

async function desktop(action,{pid,port},signal,fields) {
  if (process.platform==='linux') {
    const linux = require('../linux.cjs')
    if (action==='verify') {
      linux.verifyThinkRailProcess(pid,port,signal)
      return
    }
    if (action==='show') {
      await linux.revealThinkRail(pid,signal)
      return
    }
    if (action==='workspace' || action==='tab') return
    throw Error('Unsupported ThinkRail desktop action')
  }
  const mac = process.platform==='darwin' ? require('../macos.cjs') : null
  if (mac && action==='verify') await mac.verifyPort(pid,port,signal)
  const helper = mac ? mac.helper : path.join(__dirname,'../../.godot/ThinkRailDesktop.exe')
  const task = exec(helper,[action,String(pid),String(port)],{windowsHide:true,timeout:3500,signal})
  if (fields) {
    task.child.stdin.on('error',()=>{})
    task.child.stdin.end(Buffer.from(fields.join('\0')).toString('base64')+'\n')
  }
  await task
}

async function discover(signal,dir=path.join(process.env.THINKRAIL_DATA_DIR||path.join(homedir(),'.thinkrail'),'logs'),verify=desktop) {
  if (!fs.existsSync(dir)) throw new SourceError('desktopMissing')
  const logs = fs.readdirSync(dir).filter(name=>/^thinkrail\.\d{4}-\d\d-\d\d\.\d+\.jsonl$/.test(name))
    .sort((a,b)=>b.localeCompare(a,'en',{numeric:true})).slice(0,8)
  for (const name of logs) {
    signal.throwIfAborted()
    const fd = fs.openSync(path.join(dir,name),'r')
    const header = Buffer.alloc(65536)
    let length
    try { length = fs.readSync(fd,header,0,header.length,0) }
    finally { fs.closeSync(fd) }
    for (const candidate of parseStarts(header.toString('utf8',0,length))) {
      try {
        await verify('verify',candidate,signal)
        return candidate
      } catch { signal.throwIfAborted() }
    }
  }
  throw new SourceError('desktopMissing')
}
function currentRoute() {
  try {
    if (process.platform==='linux') {
      const dirs = [
        process.env.THINKRAIL_DESKTOP_USER_DATA,
        path.join(process.env.XDG_CONFIG_HOME || path.join(homedir(),'.config'),'ai.thinkrail.app','stable'),
        path.join(process.env.XDG_DATA_HOME || path.join(homedir(),'.local','share'),'ai.thinkrail.app','stable'),
      ].filter(Boolean)
      for (const dir of dirs) {
        const file = path.join(dir,'routes.json')
        if (fs.existsSync(file)) return JSON.parse(fs.readFileSync(file,'utf8')).routes['local:main'] || ''
      }
      return ''
    }
    const dir = process.platform==='darwin'
      ? process.env.THINKRAIL_DESKTOP_USER_DATA || path.join(homedir(),'Library','Application Support','ai.thinkrail.app','stable')
      : path.join(process.env.LOCALAPPDATA,'ai.thinkrail.app','stable')
    const file = path.join(dir,'routes.json')
    return JSON.parse(fs.readFileSync(file,'utf8')).routes['local:main'] || ''
  } catch { return '' }
}

async function navigate(endpoint,row,signal,run=desktop,route=currentRoute) {
  const {target,projectName,workspace} = row
  const {path:expected,projects,branch,title} = target
  const prefix = expected.split('/chats/')[0]
  const inWorkspace = () => {
    const current = route()
    return current===prefix || current.startsWith(prefix+'/')
  }
  const wait = async ready=>{
    for (let n=0;n<12 && !ready();n++) {
      signal.throwIfAborted()
      await require('node:timers/promises').setTimeout(80,undefined,{signal})
    }
  }
  let shown = true
  try { await run('show',endpoint,signal) }
  catch (error) {
    if (error.code!==2) throw error
    shown = false
  }
  if (!inWorkspace() && projects.filter(name=>name===projectName).length===1 &&
      !projects.some(name=>/[\r\n\0]/.test(name))) {
    await run('workspace',endpoint,signal,[projectName,workspace,branch,projects.join('\n')])
    await wait(inWorkspace)
  }
  if (inWorkspace() && route()!==expected && title) {
    await run('tab',endpoint,signal,[title])
    await wait(()=>route()===expected)
  }
  return {ok:true,windowOnly:route()!==expected,background:!shown}
}
module.exports = {discover,desktop,parseStarts,navigate}
