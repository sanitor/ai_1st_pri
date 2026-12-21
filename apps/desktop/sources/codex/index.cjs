const {existsSync,readdirSync} = require('node:fs')
const {homedir} = require('node:os')
const path = require('node:path')
const {execFile} = require('node:child_process')
const {promisify} = require('node:util')
const {SourceError,linkedSession} = require('../shared.cjs')

const uuid = /^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/i

function database(home,base) {
  const versions = readdirSync(home).filter(name=>new RegExp('^'+base+'_[0-9]+\\.sqlite$').test(name))
  const name = versions.sort((a,b)=>b.localeCompare(a,'en',{numeric:true}))[0]
  if (!name) return
  const {DatabaseSync} = require('node:sqlite')
  const db = new DatabaseSync(path.join(home,name),{readOnly:true})
  db.exec('PRAGMA query_only=ON; PRAGMA busy_timeout=500')
  return db
}

function mode(status,unread) {
  switch (status) {
    case 'inProgress': return 'write'
    case 'failed': case 'interrupted': return 'error'
    case 'completed': return unread ? 'done' : 'idle'
    default: return 'idle'
  }
}

// A separate app-server cannot see another process's loaded threads. Read the
// local projections, never the rollout, item bodies, auth.json or provider logs.
function readRows(home,summaries) {
  if (!existsSync(home)) throw new SourceError('noIndex')
  let state,history
  try {
    state = database(home,'state')
    if (!state) throw new SourceError('noIndex')
    history = database(home,'thread_history')
    const columns = new Set(state.prepare('PRAGMA table_info(threads)').all().map(c=>c.name))
    const hasReceipts = state.prepare("SELECT 1 FROM sqlite_master WHERE name='thread_read_receipts'").get()
    const filters = ['archived=0',"source IN ('cli','vscode','appServer','app_server','desktop')"]
    if (columns.has('thread_source')) filters.push("(thread_source IS NULL OR thread_source='user')")
    if (columns.has('attached_thread_parent_id')) filters.push('attached_thread_parent_id IS NULL')
    if (columns.has('agent_role')) filters.push('agent_role IS NULL')
    const rows = state.prepare(
      'SELECT id,cwd,'+(columns.has('project_id')?'project_id':'NULL')+' AS project,'+
      (summaries?'substr(title,1,512)':'NULL')+' AS title,length(title)>0 AS started,'+
      (hasReceipts?'EXISTS(SELECT 1 FROM thread_read_receipts r WHERE r.thread_id=threads.id AND r.first_unread_turn IS NOT NULL)':'0')+
      ' AS unread FROM threads WHERE '+filters.join(' AND ')+' ORDER BY updated_at DESC,id'
    ).all()
    const latest = history?.prepare('SELECT status FROM thread_turns WHERE thread_id=? ORDER BY rollout_ordinal DESC LIMIT 1')
    const seats = []
    for (const row of rows) {
      if (!uuid.test(row.id) || !row.cwd) continue
      const status = latest?.get(row.id)?.status
      if (!status && !row.started) continue
      const folder = path.normalize(row.cwd)
      const project = row.project || (process.platform==='win32'?folder.toLowerCase():folder)
      const url = 'codex://threads/'+row.id
      const seat = linkedSession({source:'codex',instance:home,project,name:path.basename(folder)||'Codex',
        space:project,session:row.id,workspace:row.id.slice(-8),agent:'Codex',
        mode:mode(status,row.unread),title:row.title,url},summaries)
      seats.push({...seat,thread:row.id})
    }
    return seats
  } catch (error) {
    if (/no such (table|column)/i.test(error.message)) throw new SourceError('version')
    throw error
  } finally {
    history?.close()
    state?.close()
  }
}

async function desktopAvailable(signal) {
  try {
    if (process.platform==='darwin') {
      await promisify(execFile)(require('../macos.cjs').helper,['codex'],{timeout:2000,signal})
      return true
    }
    if (process.platform!=='win32') return false
    await promisify(execFile)(path.join(process.env.SystemRoot,'System32','reg.exe'),
      ['query','HKCR\\codex','/v','URL Protocol'],{windowsHide:true,timeout:2000,signal})
    return true
  } catch { signal.throwIfAborted(); return false }
}

function create({signal},home=process.env.CODEX_HOME||path.join(homedir(),'.codex'),available=desktopAvailable) {
  async function snapshot(summaries) {
    signal.throwIfAborted()
    return readRows(home,summaries)
  }
  return {
    snapshot,
    async focus(id,revision) {
      const row = (await snapshot(false)).find(s=>s.id===id && s.revision===revision)
      if (!row) return {ok:false}
      const clipboardText = 'codex resume '+row.thread
      return await available(signal) ? {ok:true,url:row.url,clipboardText} : {ok:true,clipboardText}
    }
  }
}
module.exports = {create}
