// Only inspect the selected source. Cache OS lookup hints in the caller, never
// CLI arguments, registry commands, session text, or downloaded code.
const fs = require('node:fs')
const path = require('node:path')
const {homedir} = require('node:os')
const exec = require('node:util').promisify(require('node:child_process').execFile)
const mac = require('./macos.cjs')
const linux = require('./linux.cjs')
const winHelper = path.join(__dirname,'../.godot/ThinkRailDesktop.exe')

async function registered(id, signal) {
  if (process.platform==='linux') return linux.registered(id,signal)
  const helper = process.platform==='darwin' ? mac.helper : winHelper
  if (!fs.existsSync(helper)) return {helperMissing:true}
  try {
    const {stdout} = await exec(helper,['locate',id],{signal,timeout:3000,windowsHide:true})
    const lines = stdout.split(/\r?\n/)
    return {paths:[...new Set(lines.filter(p=>path.isAbsolute(p)))],protocol:lines.includes('protocol')}
  } catch {
    signal.throwIfAborted()
    return {unknown:true}
  }
}

function installedFile(file) {
  try { return fs.statSync(file).isFile() } catch { return false }
}

function locate(id, lookup, platform=process.platform, env=process.env, home=homedir(), file=installedFile) {
  const windows = platform==='win32'
  const isLinux = platform==='linux'
  const p = windows ? path.win32 : path.posix
  const names = {orca:['Orca'], t3code:['T3 Code (Beta)','T3 Code'], thinkrail:['ThinkRail'], codex:['Codex','ChatGPT']}[id]
  const paths = [...(lookup.paths||[])]
  if (windows) {
    const local = env.LOCALAPPDATA
    if (local && id==='thinkrail') paths.push(p.join(local,'ai.thinkrail.app','stable','app','bin','bun.exe'))
    for (const root of [local && p.join(local,'Programs'),env.ProgramFiles,env.ProgramW6432,env['ProgramFiles(x86)']]) {
      if (!root) continue
      for (const name of names) paths.push(p.join(root,id==='t3code'?'t3code':name,name+'.exe'))
    }
  } else if (isLinux) {
    const dataHome = env.XDG_DATA_HOME || p.join(home,'.local/share')
    if (id==='orca') {
      paths.push('/opt/Orca/orca-ide','/usr/lib/orca-ide/orca-ide',p.join(home,'.local/opt/Orca/orca-ide'))
    } else if (id==='t3code') {
      paths.push('/opt/T3 Code (Beta)/t3code','/opt/T3 Code/t3code','/opt/t3code/t3code',p.join(home,'.local/opt/t3code/t3code'))
    } else if (id==='thinkrail') {
      paths.push(p.join(dataHome,'ai.thinkrail.app','stable','app','bin','bun'),
        '/opt/ThinkRail/app/bin/bun','/opt/ThinkRail/resources/app/bin/bun')
    }
  } else {
    for (const root of ['/Applications',p.join(home,'Applications')])
      for (const name of names) paths.push(p.join(root,name+'.app'))
  }
  let desktop = '', runtime = ''
  for (const location of paths) {
    if (!p.isAbsolute(location) || (windows && !/^[a-z]:\\/i.test(location))) continue
    if (isLinux) {
      if (!file(location)) continue
      if (id==='orca') {
        if (linux.isScreenReader(location)) continue
        desktop ||= location
        const root = p.dirname(location)
        const cli = ['resources/bin/orca-ide','resources/bin/orca'].map(rel=>p.join(root,rel)).find(file)
        if (!cli) continue
        runtime = cli
        desktop = location
        break
      } else if (id==='t3code') {
        desktop ||= location
        const root = p.dirname(location)
        const archive = ['resources/server.asar','resources/app.asar'].map(rel=>p.join(root,rel)).find(file)
        if (!archive) continue
        runtime = location
        desktop = location
        break
      } else if (id==='thinkrail') {
        if (/\/app\/bin\/bun$/.test(location)) {
          desktop = p.resolve(location,'../../..')
          runtime = location
          break
        }
        desktop ||= location
        const root = p.dirname(location)
        const bun = ['app/bin/bun','resources/app/bin/bun'].map(rel=>p.join(root,rel)).find(file)
        if (!bun) continue
        desktop = location
        runtime = bun
        break
      } else {
        desktop = location
        runtime = location
        break
      }
    }
    if (!windows && file(p.join(location,'Contents/Info.plist'))) desktop ||= location
    if (windows && id==='thinkrail' && /\\app\\bin\\bun\.exe$/i.test(location) && file(location)) {
      desktop = p.resolve(location,'../../..')
      runtime = location
      break
    }
    const executable = windows ? location : names.map(name=>p.join(location,'Contents/MacOS',id==='thinkrail'?'bun':name)).find(file)
    if (!executable || !file(executable)) continue
    if (windows && !names.some(n=>p.basename(location).toLowerCase()===n.toLowerCase()+'.exe')) continue
    desktop ||= location
    const root = windows ? p.dirname(location) : p.join(location,'Contents')
    if (id==='orca') {
      const cli = p.join(root,windows?'resources/bin/orca.exe':'Resources/bin/orca')
      if (!file(cli)) continue
      runtime = cli
    } else if (id==='t3code') {
      const archive = p.join(root,windows?'resources/server.asar':'Resources/app.asar')
      if (!file(archive)) continue
      runtime = executable
    } else if (id==='thinkrail' && windows) {
      continue
    } else runtime = executable
    desktop = location
    break
  }
  return {desktop,runtime}
}

async function inspect(id,signal,cached) {
  const lookup = cached || await registered(id,signal)
  const result = locate(id,lookup)
  const {desktop,runtime} = result
  const options = {}
  let issue = ''
  if (id==='orca' || id==='t3code') {
    try {
      if (id==='orca') {
        const {windowsCli} = require('./orca/client.cjs')
        options.cli = runtime || (process.platform==='darwin'?mac.orcaCli(process.env,homedir(),installedFile):
          process.platform==='linux'?linux.orcaCli(process.env,homedir(),installedFile):
          windowsCli(process.env,installedFile))
        result.runtime = options.cli
      } else {
        options.binary = require('./t3code/index.cjs').executable(process.env,homedir(),installedFile,runtime)
        result.runtime = options.binary.file===process.execPath ? options.binary.args[0] : options.binary.file
      }
    } catch (error) {
      if (!['ORCA_CLI_MISSING','cliMissing'].includes(error.code)) throw error
      issue = desktop ? 'cliMissing' : 'notFound'
    }
  } else if (id==='thinkrail' && !runtime) {
    issue = desktop ? 'bunMissing' : 'notFound'
  } else if (id==='codex') {
    const home = process.env.CODEX_HOME || path.join(homedir(),'.codex')
    try {
      const db = require('./codex/index.cjs').databasePath(home,'state')
      result.runtime = db && installedFile(db) ? db : ''
    } catch { result.runtime = '' }
    const dirs = [...(process.env.PATH||'').split(path.delimiter),path.join(homedir(),'.local/bin')]
    if (process.env.APPDATA) dirs.push(path.join(process.env.APPDATA,'npm'))
    if (process.platform==='darwin') dirs.push('/opt/homebrew/bin','/usr/local/bin')
    if (process.platform==='linux') dirs.push('/usr/local/bin')
    const names = process.platform==='win32' ? ['codex.exe','codex.cmd'] : ['codex']
    result.cli = dirs.filter(dir=>path.isAbsolute(dir)).flatMap(dir=>names.map(n=>path.join(dir,n))).find(installedFile) || ''
    if (!desktop && !lookup.protocol && !result.runtime && !result.cli) issue = 'notFound'
  }
  const missingReveal = process.platform==='win32' && id==='orca' &&
    !installedFile(path.join(__dirname,'..','.godot','RevealOrca.exe'))
  if (lookup.helperMissing || missingReveal)
    issue = 'helperMissing'
  else if (lookup.unknown && issue==='notFound') issue = 'unknown'
  return {options,installation:{...result,issue,lookup}}
}
module.exports = {inspect,locate,registered}
