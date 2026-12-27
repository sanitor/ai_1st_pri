// Orca's DSH hook bridge reports PostToolUse output as lastAssistantMessage and
// cannot read DSH transcripts. While a turn runs the bubble should show what
// the agent is doing; once it finishes it should show the final reply. Read the
// matching local DSH session log and activity projection read-only for that.
const fs = require('node:fs')
const os = require('node:os')
const path = require('node:path')
const zlib = require('node:zlib')

const MAX_COMPRESSED = 16 * 1024 * 1024
const MAX_TEXT = 32 * 1024 * 1024
const LOG = /^session(?:\.[a-z0-9]+)?\.jsonl(?:\.zstd)?$/i
const ACTIVITY = {
  pwsh: '正在执行命令', bash: '正在执行命令', shell: '正在执行命令', terminal: '正在执行命令',
  exec: '正在执行命令', run_command: '正在执行命令',
  write: '正在修改文件', edit: '正在修改文件', apply_patch: '正在修改文件', patch: '正在修改文件',
  multiedit: '正在修改文件',
  read: '正在读取文件', view: '正在读取文件',
  web_search: '正在搜索', search: '正在搜索', web_fetch: '正在获取网页', fetch: '正在获取网页',
  ask_user_question: '正在等待你的回答', request_user_input_async: '正在等待你的回答'
}

function roots(env) {
  const list = []
  if (typeof env.DSH_TUI_SESSION_ROOT === 'string' && env.DSH_TUI_SESSION_ROOT.trim())
    list.push(env.DSH_TUI_SESSION_ROOT.trim())
  const dshHome = typeof env.DSH_HOME === 'string' && env.DSH_HOME.trim()
    ? env.DSH_HOME.trim() : path.join(os.homedir(), '.dsh')
  list.push(path.join(dshHome, 'sessions'))
  list.push(path.join(os.homedir(), '.dsh-tui', 'sessions'))
  return [...new Set(list)]
}

function samePath(a, b) {
  try {
    const left = path.resolve(a), right = path.resolve(b)
    return process.platform === 'win32' ? left.toLowerCase() === right.toLowerCase() : left === right
  } catch { return false }
}

function decode(file, compressed) {
  const stat = fs.lstatSync(file)
  if (!stat.isFile() || stat.size > MAX_COMPRESSED) return null
  const buf = fs.readFileSync(file)
  if (!compressed) return buf.length > MAX_TEXT ? null : buf.toString('utf8')
  if (typeof zlib.zstdDecompressSync !== 'function') return null
  const raw = zlib.zstdDecompressSync(buf, { maxOutputLength: MAX_TEXT })
  return raw.length > MAX_TEXT ? null : raw.toString('utf8')
}

function messageText(message) {
  if (!Array.isArray(message?.content)) return ''
  return message.content
    .filter(block => block?.type === 'text' && typeof block.text === 'string')
    .map(block => block.text).join('')
}

function candidates(env) {
  const found = []
  for (const root of roots(env)) {
    const home = path.dirname(root)
    let workspaces
    try { workspaces = fs.readdirSync(root, { withFileTypes: true }) } catch { continue }
    for (const workspace of workspaces) {
      if (!workspace.isDirectory()) continue
      const workspaceDir = path.join(root, workspace.name)
      let sessions
      try { sessions = fs.readdirSync(workspaceDir, { withFileTypes: true }) } catch { continue }
      for (const session of sessions) {
        if (!session.isDirectory()) continue
        const dir = path.join(workspaceDir, session.name)
        let files
        try { files = fs.readdirSync(dir) } catch { continue }
        const names = files.filter(name => LOG.test(name)).sort((a, b) => b.localeCompare(a, 'en', { numeric: true }))
        for (const name of names) {
          try {
            const file = path.join(dir, name)
            const stat = fs.lstatSync(file)
            if (!stat.isFile()) continue
            found.push({ file, home, sessionId: session.name, compressed: name.toLowerCase().endsWith('.zstd'), mtime: stat.mtimeMs })
            break
          } catch { /* Try the next session directory. */ }
        }
      }
    }
  }
  found.sort((a, b) => b.mtime - a.mtime)
  return found
}

function loadTracker(candidate, env) {
  const homes = [candidate.home]
  if (typeof env.DSH_HOME === 'string' && env.DSH_HOME.trim()) homes.push(env.DSH_HOME.trim())
  homes.push(path.join(os.homedir(), '.dsh'))
  for (const home of new Set(homes)) {
    try {
      const file = path.join(home, 'storages', 'session_projcache', 'sessions', candidate.sessionId + '.json')
      const stat = fs.lstatSync(file)
      if (!stat.isFile() || stat.size > MAX_COMPRESSED) continue
      const parsed = JSON.parse(fs.readFileSync(file, 'utf8'))
      const tracker = parsed?.record?.rows?.workingActivity?.val?.tracker
      if (tracker && typeof tracker === 'object') return tracker
    } catch { /* Fall back to the session log alone. */ }
  }
  return null
}

function toolActivity(name) {
  if (typeof name === 'string' && Object.hasOwn(ACTIVITY, name.trim())) return ACTIVITY[name.trim()]
  return '正在使用工具…'
}

function activityFromTracker(tracker) {
  if (!tracker || typeof tracker !== 'object') return null
  if ((Array.isArray(tracker.pendingApprovalIds) && tracker.pendingApprovalIds.length > 0) ||
      tracker.pendingAnonymousApprovals > 0) return '正在等待授权'
  if (tracker.waitingReason) return '正在等待你的回答'
  const active = Array.isArray(tracker.activeTools) ? tracker.activeTools : []
  const current = active.at(-1)
  if (current && typeof current === 'object') return toolActivity(current.name)
  if (tracker.phase === 'tool') return '正在执行工具…'
  if (tracker.phase === 'thinking') return '正在思考…'
  if (tracker.phase === 'waiting') return tracker.pendingKind?.kind === 'model' ? '正在连接模型…' : '正在等待…'
  return null
}

function activityFromEvents(events) {
  const settled = new Set()
  for (const event of events) {
    if (event?.type === 'tool/result') {
      const id = event.data?.message?.toolCallId
      if (id) settled.add(id)
    }
  }
  for (let i = events.length - 1; i >= 0; i--) {
    const event = events[i]
    if (event?.type === 'tool/call') {
      const id = event.data?.callId
      if (id && settled.has(id)) break
      return toolActivity(event.data?.name)
    }
    if (event?.type === 'turn/end') break
    if (['assistant/message', 'step/start', 'step/end', 'request/header', 'request/context', 'user/message', 'tool/result'].includes(event?.type))
      return '正在思考…'
  }
  return '正在思考…'
}

function finalReply(events) {
  for (let i = events.length - 1; i >= 0; i--) {
    const event = events[i]
    if (event?.type !== 'assistant/message') continue
    const value = messageText(event.data?.message).trim()
    if (value) return value
  }
  return undefined
}

// status is Orca's mapped agent state: working, waiting_user, completed, failed or idle.
function inspect(cwd, prompt, status, env = process.env) {
  if (typeof cwd !== 'string' || !cwd || typeof prompt !== 'string' || !prompt) return {}
  let checked = 0
  for (const candidate of candidates(env)) {
    if (++checked > 40) break
    let text
    try { text = decode(candidate.file, candidate.compressed) } catch { continue }
    if (!text) continue
    let header = null
    let latestUser = null
    const events = []
    for (const line of text.split(/\r?\n/)) {
      if (!line) continue
      let event
      try { event = JSON.parse(line) } catch { continue }
      if (!header && event?.type === 'session') { header = event; continue }
      events.push(event)
      if (event?.type === 'user/message' && event.data?.source?.kind === 'user') {
        const value = messageText(event.data)
        if (value) latestUser = value
      }
    }
    if (!header || !samePath(header.cwd, cwd) || latestUser !== prompt) continue
    if (status === 'completed' || status === 'failed' || status === 'idle') {
      return { reply: finalReply(events) }
    }
    const tracker = loadTracker(candidate, env)
    if (status === 'waiting_user')
      return { activity: activityFromTracker(tracker) || '正在等待你的回复' }
    return { activity: activityFromTracker(tracker) || activityFromEvents(events) }
  }
  return {}
}

module.exports = { inspect }
