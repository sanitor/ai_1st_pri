const assert=require('node:assert/strict')
const test=require('node:test')
const {combine,focus}=require('../../orca_live/server.cjs')
const {seat}=require('./orca_bridge.cjs')
const agent={paneKey:'tab:leaf',state:'working',prompt:'private'}
const w={worktreeId:'w',agents:[agent]}
const t={handle:'secret',worktreeId:'w',tabId:'tab',leafId:'leaf',connected:true}
const snapshot=(work=w,terms=[t])=>combine([work],terms)
const first=rows=>seat([...rows.values()][0])

test('project state into the five actions without exposing prompts or handles',()=>{
  for(const [state,unread,interrupted,mode] of [
    ['working',false,false,'write'],['blocked',false,false,'wait'],['waiting',false,false,'wait'],
    ['working',false,true,'error'],['done',true,false,'done'],['done',false,false,'idle']
  ]){
    const view=first(snapshot({...w,unread,agents:[{...agent,state,interrupted}]}))
    assert.equal(view.mode,mode)
    assert.doesNotMatch(JSON.stringify(view),/private|secret|tab:leaf/)
  }
})
test('missing or ambiguous seats cannot trigger a switch',async()=>{
  const id=first(snapshot()).id
  let calls=0
  for(const rows of [snapshot({...w,isArchived:true}),snapshot(w,[]),snapshot(w,[t,t]),
    snapshot({...w,agents:[agent,agent]}),snapshot(w,[{...t,orphaned:true}])]){
    assert.equal(await focus(id,async()=>rows,async()=>{calls++}),false)
  }
  assert.equal(calls,0)
})
test('validate nested and legacy receipts, refresh a stale handle once',async()=>{
  const id=first(snapshot()).id
  for(const receipt of [{focus:{navigated:true,handle:'secret',worktreeId:'w'}},{navigated:true}]){
    assert.equal(await focus(id,async()=>snapshot(),async()=>receipt),true)
  }
  for(const wrong of [{handle:'elsewhere'},{worktreeId:'other'}]){
    let calls=0
    assert.equal(await focus(id,async()=>snapshot(),async()=>{
      calls++
      return {focus:{navigated:true,...wrong}}
    }),false)
    assert.equal(calls,2)
  }
  let attempt=0
  assert.equal(await focus(id,async()=>snapshot(w,[{...t,handle:String(++attempt)}]),
    async(...args)=>({focus:{navigated:args.at(-1)==='2',handle:'2'}})),true)
})

test('group workspaces by repository identity with a scoped fallback',()=>{
  const project=work=>first(snapshot({...w,...work})).projectId
  assert.equal(project({repoId:'one'}),project({repoId:'one',worktreeId:'two'}))
  assert.notEqual(project({repoId:'one',repo:'demo'}),project({repoId:'two',repo:'demo'}))
  assert.equal(project({repo:'/a/demo'}),project({repo:'/a/demo',worktreeId:'two'}))
  assert.notEqual(project({repo:'/a/demo'}),project({repo:'/b/demo'}))
  assert.notEqual(project({}),project({worktreeId:'two'}))
  assert.equal(first(snapshot({...w,repo:'/a/demo'})).projectName,'demo')
})
