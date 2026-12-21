// Standalone integration test child. Every CLI operation is supplied in memory.
const {request}=require('../sources/orca/index.cjs')
let scenario
let loads=0
async function simulate(command,verb,...args){
  if(scenario==='offline')throw Error('fixture disconnected')
  const names=scenario==='initial'?['A','B','C']:scenario==='removed'?['C','A','D']:['C','B','A']
  if(command==='worktree'&&verb==='ps'){
    loads++
    return {worktrees:[{worktreeId:'demo',displayName:'Demo',agents:names.map(name=>({
      agentType:name,paneKey:'tab:'+name,state:'working'
    }))}]}
  }
  if(command==='terminal'&&verb==='list'){
    return {terminals:names.filter(n=>n!=='C').map(name=>({
      tabId:'tab',leafId:name,handle:name+loads,worktreeId:'demo',connected:true
    }))}
  }
  if(command==='terminal'&&verb==='switch'&&args[0]==='--terminal'){
    if(scenario==='retry'&&args[1]==='B1')throw Error('stale handle')
    if(scenario==='retry'&&args[1]==='B2')return {focus:{navigated:true,handle:'B2',worktreeId:'demo'}}
    return {focus:{navigated:true,handle:'wrong-target',worktreeId:'demo'}}
  }
  throw Error('unexpected command')
}
require('../sources/host.cjs').serve(input=>{
  scenario=input.fixture
  return request(input.focus||undefined,simulate,input.summaries)
})
