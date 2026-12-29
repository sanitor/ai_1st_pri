const fs = require('node:fs')
const path = require('node:path')
const {homedir} = require('node:os')
const {promisify} = require('node:util')
const exec = promisify(require('node:child_process').execFile)

function isFileDefault(file) {
  try { return fs.statSync(file).isFile() } catch { return false }
}

function readHeadDefault(file, bytes=512) {
  let fd
  try {
    fd = fs.openSync(file, 'r')
    const buf = Buffer.alloc(bytes)
    const len = fs.readSync(fd, buf, 0, bytes, 0)
    return buf.toString('utf8', 0, len)
  } catch {
    return ''
  } finally {
    if (fd !== undefined) {
      try { fs.closeSync(fd) } catch { /* ignore */ }
    }
  }
}

function desktopDirs(env=process.env, home=homedir()) {
  const dataHome = env.XDG_DATA_HOME || path.posix.join(home, '.local/share')
  const systemDirs = (env.XDG_DATA_DIRS || '/usr/local/share:/usr/share')
    .split(':').filter(Boolean).map(dir => path.posix.join(dir, 'applications'))
  const dirs = [
    path.posix.join(dataHome, 'applications'),
    ...systemDirs,
    '/var/lib/flatpak/exports/share/applications',
    path.posix.join(home, '.local/share/flatpak/exports/share/applications'),
  ]
  return [...new Set(dirs.filter(dir => path.posix.isAbsolute(dir)))]
}

function splitExecTokens(value) {
  const tokens = []
  let current = '', quote = ''
  for (let i = 0; i < value.length; i++) {
    const ch = value[i]
    if (quote) {
      if (ch === '\\' && quote === '"' && i + 1 < value.length) {
        current += value[++i]
      } else if (ch === quote) {
        quote = ''
      } else {
        current += ch
      }
    } else if (ch === '"' || ch === "'") {
      quote = ch
    } else if (/\s/.test(ch)) {
      if (current) { tokens.push(current); current = '' }
    } else if (ch === '\\' && i + 1 < value.length) {
      current += value[++i]
    } else {
      current += ch
    }
  }
  if (current) tokens.push(current)
  return tokens
}

// Desktop files are hints only. Never execute command lines from .desktop files.
function parseDesktopFile(text) {
  const entry = {name:'', exec:'', execPath:'', tryExec:'', wmClass:'', mimeTypes:[], noDisplay:false}
  let inEntry = false
  for (const raw of String(text || '').split(/\r?\n/)) {
    const line = raw.trim()
    if (!line || line.startsWith('#')) continue
    if (line.startsWith('[')) {
      inEntry = line === '[Desktop Entry]'
      continue
    }
    if (!inEntry) continue
    const sep = line.indexOf('=')
    if (sep <= 0) continue
    const key = line.slice(0, sep).trim()
    const val = line.slice(sep + 1).trim()
    if (key === 'Name') entry.name = val
    else if (key === 'Exec') entry.exec = val
    else if (key === 'TryExec') entry.tryExec = val
    else if (key === 'StartupWMClass') entry.wmClass = val
    else if (key === 'NoDisplay') entry.noDisplay = val.toLowerCase() === 'true'
    else if (key === 'MimeType') entry.mimeTypes = val.split(';').map(s => s.trim()).filter(Boolean)
  }
  const tokens = splitExecTokens(entry.exec)
  let index = 0
  if (tokens[index] === 'env' || tokens[index] === '/usr/bin/env') {
    index++
    while (index < tokens.length && (/^[A-Za-z_][A-Za-z0-9_]*=/.test(tokens[index]) || tokens[index].startsWith('-'))) {
      index++
    }
  }
  entry.execPath = tokens[index] || entry.tryExec || ''
  return entry
}

// Ubuntu installs the GNOME Screen Reader at /usr/bin/orca. Never confuse it
// with the Orca IDE CLI.
function isScreenReader(file, readHead=readHeadDefault) {
  const base = path.posix.basename(file)
  if (base !== 'orca') return false
  if (file === '/usr/bin/orca' || file === '/bin/orca') return true
  const head = readHead(file)
  return /python3?\b/i.test(head) && (/The Orca Team|orca\.orca|screen reader/i.test(head) || /import\s+orca\b/.test(head))
}

function matchesDesktop(id, filename, entry) {
  const base = filename.toLowerCase()
  const wm = entry.wmClass.toLowerCase()
  const execBase = entry.execPath ? path.posix.basename(entry.execPath).toLowerCase() : ''
  const mimes = entry.mimeTypes.map(m => m.toLowerCase())
  if (id === 'orca') {
    if (base === 'orca.desktop' || execBase === 'orca') return false
    return base === 'orca-ide.desktop' || base === 'com.stablyai.orca.desktop' ||
      wm === 'orca-ide' || execBase === 'orca-ide' || mimes.includes('x-scheme-handler/orca')
  }
  if (id === 't3code') {
    return ['t3code.desktop', 't3-code.desktop', 'com.t3tools.t3code.desktop'].includes(base) ||
      mimes.includes('x-scheme-handler/t3code') || /^t3[\s-]?code/.test(wm) || /^t3[\s-]?code/.test(execBase)
  }
  if (id === 'thinkrail') {
    return ['thinkrail.desktop', 'ai.thinkrail.app.desktop'].includes(base) ||
      wm === 'thinkrail' || execBase === 'thinkrail'
  }
  if (id === 'codex') {
    return ['codex.desktop', 'chatgpt.desktop', 'com.openai.codex.desktop'].includes(base) ||
      mimes.includes('x-scheme-handler/codex') || wm === 'codex' || wm === 'chatgpt'
  }
  return false
}

function findDesktopFile(name, dirs) {
  if (!name || name.includes('/') || name.includes('..') || !name.endsWith('.desktop')) return ''
  for (const dir of dirs) {
    const candidate = path.posix.join(dir, name)
    if (isFileDefault(candidate)) return candidate
  }
  return ''
}

async function hasProtocol(scheme, signal, env=process.env, home=homedir()) {
  const dirs = desktopDirs(env, home)
  try {
    const {stdout} = await exec('xdg-mime', ['query', 'default', 'x-scheme-handler/' + scheme], {signal, timeout:2000})
    const handler = stdout.trim()
    if (handler && findDesktopFile(handler, dirs)) return true
  } catch {
    signal?.throwIfAborted?.()
  }
  return false
}

async function registered(id, signal, env=process.env, home=homedir()) {
  const dirs = desktopDirs(env, home)
  const paths = []
  let protocol = false
  const scheme = id === 'codex' ? 'codex' : id === 't3code' ? 't3code' : id === 'orca' ? 'orca' : ''
  for (const dir of dirs) {
    let entries
    try { entries = fs.readdirSync(dir) } catch { continue }
    for (const file of entries) {
      if (!file.endsWith('.desktop')) continue
      let text
      try { text = fs.readFileSync(path.posix.join(dir, file), 'utf8') } catch { continue }
      const parsed = parseDesktopFile(text)
      if (!matchesDesktop(id, file, parsed)) continue
      if (parsed.execPath && path.posix.isAbsolute(parsed.execPath) && isFileDefault(parsed.execPath)) {
        paths.push(parsed.execPath)
      }
      if (scheme && parsed.mimeTypes.map(m => m.toLowerCase()).includes('x-scheme-handler/' + scheme)) {
        protocol = true
      }
    }
  }
  if (id === 'codex' && !protocol) {
    protocol = await hasProtocol('codex', signal, env, home)
  }
  return {paths:[...new Set(paths)], protocol}
}

function orcaCli(env=process.env, home=homedir(), isFile=isFileDefault, readHead=readHeadDefault) {
  const configHome = env.XDG_CONFIG_HOME || path.posix.join(home, '.config')
  const shimDir = path.posix.join(configHome, 'orca', 'linux-orca-cli-shim')
  const directCandidates = [
    path.posix.join(shimDir, 'orca-ide'),
    path.posix.join(shimDir, 'orca'),
    '/opt/Orca/resources/bin/orca-ide',
    '/opt/Orca/resources/bin/orca',
    '/usr/lib/orca-ide/resources/bin/orca-ide',
    path.posix.join(home, '.local/opt/Orca/resources/bin/orca-ide'),
  ]
  for (const candidate of directCandidates) {
    if (isFile(candidate) && !isScreenReader(candidate, readHead)) return candidate
  }
  const pathDirs = [
    ...(env.PATH || '').split(':'),
    '/usr/local/bin',
    path.posix.join(home, '.local/bin'),
  ].filter(dir => dir && path.posix.isAbsolute(dir))
  for (const name of ['orca-ide', 'orca']) {
    for (const dir of pathDirs) {
      const candidate = path.posix.join(dir, name)
      if (!isFile(candidate)) continue
      // Prefer bundled CLI over the Electron GUI binary if an app dir is on PATH.
      const bundled = path.posix.join(dir, 'resources/bin/orca-ide')
      if (isFile(bundled)) return bundled
      if (isFile(path.posix.join(dir, 'resources/app.asar'))) continue
      if (isScreenReader(candidate, readHead)) continue
      return candidate
    }
  }
  throw Object.assign(Error('Orca CLI not found'), {code:'ORCA_CLI_MISSING'})
}

function t3Bundle(env=process.env, home=homedir(), isFile=isFileDefault) {
  const roots = [
    '/opt/T3 Code (Beta)',
    '/opt/T3 Code',
    '/opt/t3code',
    path.posix.join(home, '.local/opt/t3code'),
    path.posix.join(home, '.local/share/t3code'),
  ]
  for (const root of roots) {
    const file = ['t3code', 'T3 Code (Beta)', 'T3 Code'].map(n => path.posix.join(root, n)).find(isFile)
    if (!file) continue
    const archive = ['resources/server.asar', 'resources/app.asar'].map(r => path.posix.join(root, r)).find(isFile)
    if (!archive) continue
    return {
      file,
      args:[path.posix.join(archive, 'apps/server/dist/bin.mjs')],
      env:{...env, ELECTRON_RUN_AS_NODE:'1', T3CODE_DESKTOP_CLI_LAUNCHER:'1'},
    }
  }
}

function verifyPort(pid, port, signal, procRoot='/proc') {
  signal?.throwIfAborted?.()
  if (!Number.isInteger(pid) || pid <= 0 || !Number.isInteger(port) || port <= 0 || port > 65535) {
    throw Error('Invalid desktop listener')
  }
  const expectedLocal = '0100007F:' + port.toString(16).toUpperCase().padStart(4, '0')
  let table
  try { table = fs.readFileSync(path.posix.join(procRoot, 'net/tcp'), 'utf8') }
  catch { throw Error('Invalid desktop listener') }
  const inodes = new Set()
  for (const line of table.split('\n').slice(1)) {
    const cols = line.trim().split(/\s+/)
    if (cols.length >= 10 && cols[1].toUpperCase() === expectedLocal && cols[3] === '0A') {
      inodes.add(cols[9])
    }
  }
  if (!inodes.size) throw Error('Invalid desktop listener')
  let fds
  try { fds = fs.readdirSync(path.posix.join(procRoot, String(pid), 'fd')) }
  catch { throw Error('Invalid desktop listener') }
  for (const fd of fds) {
    let target
    try { target = fs.readlinkSync(path.posix.join(procRoot, String(pid), 'fd', fd)) }
    catch { continue }
    const match = /^socket:\[(\d+)\]$/.exec(target)
    if (match && inodes.has(match[1])) return
  }
  throw Error('Invalid desktop listener')
}

function verifyThinkRailProcess(pid, port, signal, procRoot='/proc') {
  signal?.throwIfAborted?.()
  if (!Number.isInteger(pid) || pid <= 0) throw Error('Invalid ThinkRail process')
  let exe
  try { exe = fs.readlinkSync(path.posix.join(procRoot, String(pid), 'exe')) }
  catch { throw Error('Invalid ThinkRail process') }
  const clean = exe.replace(/ \(deleted\)$/, '')
  if (!/\/app\/bin\/bun$/.test(clean) && !/thinkrail/i.test(clean)) {
    throw Error('Invalid ThinkRail process')
  }
  verifyPort(pid, port, signal, procRoot)
}

function parseClientList(stdout) {
  const ids = new Set()
  for (const match of String(stdout || '').matchAll(/0x([0-9a-f]+)/gi)) {
    ids.add(String(parseInt(match[1], 16)))
  }
  return ids
}

async function revealViaGnome(wmClasses, pid, signal) {
  for (const cls of wmClasses.length ? wmClasses : ['']) {
    try {
      const {stdout} = await exec('gdbus', [
        'call', '--session',
        '--dest', 'org.aifirstpri.Desktop',
        '--object-path', '/org/aifirstpri/Desktop',
        '--method', 'org.aifirstpri.Desktop.ActivateWindow',
        cls, String(pid > 0 ? pid : 0),
      ], {signal, timeout:2500})
      if (/\(true,?\)/.test(stdout)) return true
    } catch {
      signal?.throwIfAborted?.()
      return false
    }
  }
  return false
}

async function revealViaX11(wmClasses, pid, signal) {
  if (!process.env.DISPLAY) return false
  let managed = null
  try {
    const {stdout} = await exec('xprop', ['-root', '_NET_CLIENT_LIST'], {signal, timeout:1500})
    const parsed = parseClientList(stdout)
    if (parsed.size) managed = parsed
  } catch {
    signal?.throwIfAborted?.()
  }
  const candidates = []
  const search = async args => {
    try {
      const {stdout} = await exec('xdotool', ['search', ...args], {signal, timeout:2000})
      for (const line of stdout.split(/\r?\n/)) {
        const wid = line.trim()
        if (/^\d+$/.test(wid) && !candidates.includes(wid)) candidates.push(wid)
      }
    } catch {
      signal?.throwIfAborted?.()
    }
  }
  if (pid > 0) await search(['--pid', String(pid)])
  for (const cls of wmClasses) await search(['--class', cls])
  const ordered = managed
    ? [...candidates.filter(id => managed.has(id)), ...candidates.filter(id => !managed.has(id))]
    : candidates
  for (const wid of ordered) {
    try {
      await exec('xdotool', ['windowactivate', '--sync', wid], {signal, timeout:2500})
      const {stdout} = await exec('xdotool', ['getactivewindow'], {signal, timeout:1500})
      if (stdout.trim() === wid) return true
    } catch {
      signal?.throwIfAborted?.()
    }
  }
  for (const cls of wmClasses) {
    try {
      await exec('wmctrl', ['-xa', cls], {signal, timeout:2000})
      return true
    } catch {
      signal?.throwIfAborted?.()
    }
  }
  return false
}

async function revealWindow({wmClasses=[], pid=0}, signal) {
  if (await revealViaGnome(wmClasses, pid, signal)) return
  if (await revealViaX11(wmClasses, pid, signal)) return
  if (process.env.SWAYSOCK) {
    for (const cls of wmClasses) {
      try {
        await exec('swaymsg', [`[app_id="${cls}"] focus`], {signal, timeout:2000})
        return
      } catch { signal?.throwIfAborted?.() }
    }
  }
  if (process.env.HYPRLAND_INSTANCE_SIGNATURE) {
    for (const cls of wmClasses) {
      try {
        await exec('hyprctl', ['dispatch', 'focuswindow', 'class:' + cls], {signal, timeout:2000})
        return
      } catch { signal?.throwIfAborted?.() }
    }
  }
  throw Object.assign(Error('Unable to reveal window'), {code:2})
}

async function revealOrca(pid=0, signal) {
  await revealWindow({wmClasses:['orca-ide', 'Orca'], pid}, signal)
}

async function revealThinkRail(pid=0, signal) {
  await revealWindow({wmClasses:['ThinkRail', 'thinkrail', 'ai.thinkrail.app'], pid}, signal)
}

module.exports = {
  desktopDirs,
  parseDesktopFile,
  isScreenReader,
  registered,
  hasProtocol,
  orcaCli,
  t3Bundle,
  verifyPort,
  verifyThinkRailProcess,
  parseClientList,
  revealWindow,
  revealOrca,
  revealThinkRail,
}
