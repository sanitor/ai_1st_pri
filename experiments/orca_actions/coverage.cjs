// Read-only inventory. A chat candidate is not permission to submit an answer.
const {execFile} = require('node:child_process')
const {promisify} = require('node:util')
const {combine} = require('../../apps/desktop/sources/orca/client.cjs')

async function local(...args) {
  const {stdout} = await promisify(execFile)('orca',[...args,'--environment','local','--json'],
    {timeout:10000,maxBuffer:16*1024*1024,windowsHide:true})
  const response = JSON.parse(stdout)
  if (!response.ok) throw Error('Orca unavailable')
  return response.result
}

function samePlace(a,b) {
  return !!a.worktreeId && !!a.paneKey && a.worktreeId===b.worktreeId && a.paneKey===b.paneKey
}

function classify(agent, agents, current) {
  if (agent.kind==='terminal') return 'terminal'
  if (agent.kind!=='chat' || !agent.orcaSessionId) return 'unknown'
  if (agents.filter(a=>a.orcaSessionId===agent.orcaSessionId).length!==1 ||
      agents.filter(a=>samePlace(agent,a)).length!==1) return 'ambiguous'
  const place=current?.places?.[0]
  if (current?.kind!=='chat' || agent.orcaSessionId!==current.orcaSessionId ||
      current.places?.length!==1 || !place || !samePlace(agent,place) ||
      place.kind!=='chat' || place.orcaSessionId!==agent.orcaSessionId ||
      place.hostId!==agent.hostId || place.state!==agent.state ||
      !agent.updatedAt || place.updatedAt!==agent.updatedAt) return 'changed'
  // Busy chats can queue behind a turn. A waiting question needs a typed response.
  return agent.state==='done' ? 'followUpCandidate' : 'notFinished'
}

async function inventory(run=local) {
  const [list,ps,tl] = await Promise.all([run('agent','list'),run('worktree','ps'),run('terminal','list')])
  if ([list,ps,tl].some(data=>data.truncated)) throw Error('Incomplete inventory')
  const agents=list.agents
  const seats=[...combine(ps.worktrees,tl.terminals).values()]
  const counts={agents:agents.length,linkedSeats:seats.filter(s=>s.handle).length,
    terminal:0,terminalWithSession:0,unknown:0,ambiguous:0,changed:0,notFinished:0,
    followUpCandidate:0,linkedCandidates:0}
  for (const agent of agents) {
    const current=agent.kind==='chat' && agent.orcaSessionId
      ? await run('agent','show','--id',agent.orcaSessionId) : null
    const kind=classify(agent,agents,current)
    counts[kind]++
    if (kind==='terminal' && agent.orcaSessionId) counts.terminalWithSession++
    if (kind!=='followUpCandidate') continue
    const matches=ps.worktrees.filter(w=>!w.isArchived && w.worktreeId===agent.worktreeId)
      .flatMap(w=>w.agents.filter(a=>a.paneKey===agent.paneKey && a.orcaSessionId===agent.orcaSessionId))
    if (matches.length===1 && matches[0].state==='done' && !matches[0].interrupted &&
        seats.some(s=>s.handle && s.worktreeId===agent.worktreeId && s.tabId+':'+s.leafId===agent.paneKey))
      counts.linkedCandidates++
  }
  return counts
}

if(require.main===module) inventory().then(counts=>console.log(JSON.stringify(counts,null,2))).catch(()=>{
  console.error('Could not verify a complete local Orca inventory.')
  process.exitCode=1
})
module.exports={inventory,classify}
