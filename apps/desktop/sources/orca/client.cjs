const {execFile}=require('node:child_process')
const {createHash}=require('node:crypto')
const {statSync}=require('node:fs')
const {win32}=require('node:path')
const exec=require('node:util').promisify(execFile)
const {inspect:dshInspect}=require('./dsh.cjs')
// Explorer does not inherit the PATH Orca adds to its own terminals. Resolve
// again on every attempt, including when Orca was installed after startup.
function windowsCli(env, isFile=file=>statSync(file,{throwIfNoEntry:false})?.isFile()){
  const dirs=(env.PATH||env.Path||'').split(';').map(dir=>dir.trim().replace(/^"(.*)"$/,'$1'))
  const user=env.LOCALAPPDATA && win32.join(env.LOCALAPPDATA,'Programs')
  for(const base of [user,env.ProgramFiles,env.ProgramW6432]){
    if(base)dirs.push(win32.join(base,'Orca','resources','bin'))
  }
  for(const dir of dirs){
    // Never search the current directory or run the Electron GUI as the CLI.
    if(!win32.isAbsolute(dir)||win32.parse(dir).root.length===1)continue
    const candidate=win32.join(dir,'orca.exe')
    try{
      if(!isFile(candidate))continue
      const bundled=win32.join(dir,'resources','bin','orca.exe')
      if(isFile(bundled))return bundled
      if(isFile(win32.join(dir,'resources','app.asar')))continue
      return candidate
    }catch{ /* An inaccessible PATH entry must not block the next one. */ }
  }
  throw Object.assign(Error('Orca CLI not found'),{code:'ORCA_CLI_MISSING'})
}
async function execute(signal,...args){
  const cli=process.platform==='win32'?windowsCli(process.env):
    process.platform==='darwin'?require('../macos.cjs').orcaCli():'orca'
  return executeWith(cli,signal,...args)
}
async function executeWith(cli,signal,...args){
  const {stdout}=await exec(cli,[...args,'--json'],{signal,windowsHide:true,timeout:10000,maxBuffer:16*1024*1024})
  const data=JSON.parse(stdout)
  if(!data.ok||!data.result)throw Error('Orca unavailable')
  return data.result
}
const orca=execute.bind(null,undefined)
function state(a){
  if(a.interrupted)return 'failed'
  switch(a.state){
    case 'blocked':case 'waiting':return 'waiting_user'
    case 'working':return 'working'
    case 'done':return 'completed'
    default:return 'idle'
  }
}
function combine(worktrees,terminals,describe){
  const rows=new Map()
  for(const w of worktrees){
    if(w.isArchived)continue
    // Older Orca builds only report worktree unread. It can identify a
    // completion only when there is a single candidate in that worktree.
    const finished=w.agents.filter(a=>state(a)==='completed')
    for(const a of w.agents){
      if(!w.worktreeId||!a.paneKey)continue
      const id=createHash('sha256').update(JSON.stringify([w.worktreeId,a.paneKey])).digest('hex')
      const matches=terminals.filter(t=>t.connected===true&&t.orphaned!==true&&t.tabId&&t.leafId&&t.worktreeId===w.worktreeId&&
        t.tabId+':'+t.leafId===a.paneKey)
      const handle=!rows.has(id)&&matches.length===1&&typeof matches[0].handle==='string'?matches[0].handle:null
      const status=state(a)
      const repo=typeof w.repo==='string'?w.repo.split(/[\\/]/).pop():''
      const view={id,agent:a.agentType||'agent',workspace:[repo,w.displayName].filter(Boolean).join(' · ')||'未命名工作区',
        state:status,linked:!!handle,attention:status==='waiting_user'||status==='failed'||
        (status==='completed' && (typeof a.activity?.unread==='boolean'
          ? a.activity.unread : finished.length===1 && !!w.unread))}
      const key=w.repoId?['repoId',w.repoId]:w.repo?['repo',w.repo]:['worktree',w.worktreeId]
      const projectId=createHash('sha256').update(JSON.stringify(key)).digest('hex')
      const row={view,handle,tabId:matches[0]?.tabId,leafId:matches[0]?.leafId,worktreeId:w.worktreeId,projectId,projectName:repo||w.displayName||'未命名项目'}
      if(handle && matches[0].incarnationId && terminals.filter(t=>t.handle===handle).length===1)
        row.incarnationId=matches[0].incarnationId
      const terminal=matches[0]
      const dsh=a.agentType==='dsh'
      if (describe && handle && (!w.environment || w.environment.id==='local')) {
        row.root=w.path
        if(dsh){
          const info=dshInspect(w.path,a.prompt,status)
          if(info.activity)row.activity=info.activity
          row.lastAssistantMessage=info.reply
        }else row.lastAssistantMessage=a.lastAssistantMessage
      }
      if(row.incarnationId && terminal.agentIdentity===a.agentType && terminal.writable===true &&
         terminal.verdict==='live' && a.stateStartedAt && (!w.environment || w.environment.id==='local')) {
        // A follow-up key ties the bubble input to one local terminal and session.
        if (a.orcaSessionId && ['codex','claude','opencode','dsh'].includes(a.agentType) &&
            ['working','completed'].includes(status) && !a.agentWait)
          row.followKey=createHash('sha256').update(JSON.stringify([id,row.incarnationId,a.orcaSessionId,a.agentType])).digest('hex')
        // Codex and DSH queue a message with Tab while a turn is still running.
        if (a.orcaSessionId && ['codex','dsh'].includes(a.agentType) && status==='working' && !a.agentWait)
          row.queue=JSON.stringify([a.orcaSessionId,a.stateStartedAt])
        if (a.agentWait?.source==='hook' && a.agentWait.since) {
          row.waitSince=a.agentWait.since
          if (a.toolName==='Write') Object.assign(row,{root:w.path,toolName:a.toolName,toolInput:a.toolInput})
        }
        // An async Codex question alternates between title and hook while
        // tools run. Require the named request AND the live queue in menu.cjs.
        if (a.agentType==='codex' && status==='waiting_user' && a.toolName==='request_user_input_async' &&
            ['title','hook'].includes(a.agentWait?.source) && typeof a.toolInput==='string' && a.toolInput.trim()) {
          Object.assign(row,{waitSince:a.stateStartedAt,toolName:a.toolName,toolInput:a.toolInput.trim()})
        }
        if (status==='completed' && !a.agentWait)
          row.completion=JSON.stringify([a.orcaSessionId,a.stateStartedAt])
      }
      if(a.stateStartedAt&&view.attention)row.eventId=createHash('sha256').update(
        JSON.stringify([id,a.orcaSessionId,a.stateStartedAt,status])).digest('hex')
      if(typeof a.displayName==='string')row.agentName=a.displayName.trim()
      // Excerpts stay outside the HTTP view and are opt-in for the desktop bridge.
      if(describe&&handle){
        Object.assign(row,describe(dsh?{...a,lastAssistantMessage:row.lastAssistantMessage}:a))
        row.conversation=require('../seat_summary.cjs').caption(a.conversationName,a.displayName,a.taskTitle,a.prompt,terminal.title)
      }
      rows.set(id,row)
    }
  }
  return rows
}
async function snapshot(run=orca,describe,wait=false){
  const [w,t]=await Promise.all([run('worktree','ps',...(wait?['--agent-wait']:[])),run('terminal','list')])
  return combine(w.worktrees,t.terminals,describe)
}
// A switch receipt describes the requested terminal. Restoring the window can
// still leave a different tab or split selected in the same worktree.
function selected(node,row){
  if(!node||typeof node!=='object')return false
  if(node.type==='group'){
    return node.activeTabId===row.tabId&&node.tabs?.some(tab=>
      tab.tabId===row.tabId&&tab.activeLeafId===row.leafId)
  }
  return Object.values(node).some(child=>selected(child,row))
}

async function verifySelection(row,run=orca){
  const [{visualLayouts},{worktrees}]=await Promise.all([
    run('terminal','list','--worktree','id:'+row.worktreeId,'--include-visual-layouts'),
    run('worktree','ps')
  ])
  const worktree=worktrees.find(w=>w.worktreeId===row.worktreeId)
  if(!worktree||worktree.isActive===false||worktree.isArchived)return false
  // Older CLI responses only support receipt validation.
  if(visualLayouts===undefined)return true
  const layout=visualLayouts.find(item=>item.worktreeId===row.worktreeId)
  return selected(layout?.root,row)
}

async function focus(id,load=snapshot,run=orca,confirm){
  for(let attempt=0;attempt<2;attempt++){
    const row=(await load()).get(id)
    if(!row?.handle)return false
    try{
      const receipt=await run('terminal','switch','--terminal',row.handle)
      const target=Object.hasOwn(receipt,'focus')?receipt.focus:receipt
      if(target?.navigated===true&&
        (!Object.hasOwn(target,'handle')||target.handle===row.handle)&&
        (!Object.hasOwn(target,'worktreeId')||target.worktreeId===row.worktreeId)&&
        (!Object.hasOwn(target,'tabId')||target.tabId===row.tabId)&&
        (!Object.hasOwn(target,'leafId')||target.leafId===row.leafId)&&
        (!confirm||await confirm(row)))return true
    }catch{ /* Resolve the pane again after a stale handle. */ }
  }
  return false
}
module.exports={combine,focus,verifySelection,snapshot,windowsCli,execute,executeWith}
