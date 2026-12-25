// Offline adapter replay. Only sanitized seat state goes back to the lab.
const {combine}=require('../../apps/desktop/sources/orca/client.cjs')
const {seat}=require('../../apps/desktop/sources/orca/index.cjs')
const {worktrees,terminals,targets}=JSON.parse(require('node:fs').readFileSync(0,'utf8'))
const rows=[...combine(worktrees,terminals).values()]
const mapped=targets.map(({handle,incarnationId,worktreeId,paneKey,client})=>{
  const terms=terminals.filter(t=>t.handle===handle && t.incarnationId===incarnationId &&
    t.worktreeId===worktreeId && t.tabId+':'+t.leafId===paneKey)
  const matches=rows.filter(r=>r.handle===handle && r.view.agent===client)
  if(terms.length!==1 || matches.length!==1)return null
  const {id,mode,linked,attention}=seat(matches[0])
  return linked?{id,mode,attention}:null
})
process.stdout.write(JSON.stringify(mapped))
