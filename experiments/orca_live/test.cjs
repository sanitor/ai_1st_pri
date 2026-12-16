const assert=require('node:assert/strict')
const {combine,focus}=require('./server.cjs')
const test=require('node:test')
const agent={paneKey:'tab:leaf',agentType:'codex',state:'working',prompt:'private'}
const w={repo:'demo',displayName:'main',worktreeId:'w',agents:[agent]}
const t={handle:'secret',worktreeId:'w',tabId:'tab',leafId:'leaf',connected:true}
const row=(work=w,terminals=[t])=>[...combine([work],terminals).values()][0]
test('only exact unique live panes are actionable',()=>{
  for(const terminals of [[],[t,t],[{...t,connected:false}],[{...t,orphaned:true}],[{...t,worktreeId:'other'}],[{...t,leafId:'unknown'}]]){
    assert.equal(row(w,terminals).view.linked,false)
  }
  assert.equal(row().view.linked,true)
  assert.equal(row().view.workspace,'demo · main')
  assert.doesNotMatch(JSON.stringify(row().view),/private|secret|paneKey|prompt/)
})
test('interruption overrides busy state, unread controls attention',()=>{
  for(const [state,interrupted,unread,expected,attention] of [
    ['blocked',false,false,'waiting_user',true],['waiting',false,false,'waiting_user',true],
    ['working',true,false,'failed',true],['done',false,true,'completed',true],
    ['done',false,false,'completed',false],['working',false,false,'working',false]
  ]){
    const {view}=row({...w,unread,agents:[{...agent,state,interrupted}]})
    assert.equal(view.state,expected)
    assert.equal(view.attention,attention)
  }
})
test('resolve a new handle once, never switch to a missing pane',async()=>{
  let n=0
  const load=async()=>combine([w],[{...t,handle:'h'+n++}])
  const calls=[]
  const run=async(...args)=>{
    calls.push(args)
    if(calls.length===1)throw Error('stale')
    return {navigated:true}
  }
  assert.equal(await focus(row().view.id,load,run),true)
  assert.equal(await focus('missing',load,run),false)
  assert.deepEqual(calls,['h0','h1'].map(handle=>['terminal','switch','--terminal',handle]))
})
