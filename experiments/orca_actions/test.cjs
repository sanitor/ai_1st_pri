const test=require('node:test')
const assert=require('node:assert/strict')
const {inventory,classify}=require('./coverage.cjs')
const chat={kind:'chat',state:'done',worktreeId:'w',paneKey:'t:l',hostId:'host',
  orcaSessionId:'session',updatedAt:7,lastAssistantMessage:'private'}
const show={kind:'chat',orcaSessionId:'session',places:[chat]}

test('only a unique, unchanged completed chat is a follow-up candidate',()=>{
  assert.equal(classify(chat,[chat],show),'followUpCandidate')
  for (const state of ['waiting','blocked','working']) {
    const current={...chat,state}
    assert.equal(classify(current,[current],{...show,places:[current]}),'notFinished')
  }
  assert.equal(classify({...chat,kind:'terminal'},[chat],show),'terminal')
  assert.equal(classify(chat,[chat,{...chat,paneKey:'other'}],show),'ambiguous')
  assert.equal(classify(chat,[chat],{...show,places:[chat,chat]}),'changed')
  for (const key of ['kind','state','hostId','orcaSessionId','worktreeId','paneKey','updatedAt'])
    assert.equal(classify(chat,[chat],{...show,places:[{...chat,[key]:'different'}]}),'changed')
})

test('check candidates against the actual desktop mapping, report only counts',async()=>{
  const list={agents:[chat]}
  const worktree={worktreeId:'w',agents:[chat]}
  const tl={terminals:[]}
  const run=async (...args)=>{
    const data={'agent list':list,'agent show --id session':show,
      'worktree ps':{worktrees:[worktree]},'terminal list':tl}[args.join(' ')]
    assert.ok(data)
    return data
  }
  assert.equal((await inventory(run)).linkedCandidates,0)
  tl.terminals.push({worktreeId:'w',tabId:'t',leafId:'l',connected:true,handle:'private'})
  const result=await inventory(run)
  assert.equal(result.linkedCandidates,1)
  assert.ok(Object.values(result).every(Number.isInteger))
  worktree.agents=[{...chat,orcaSessionId:'replaced'}]
  assert.equal((await inventory(run)).linkedCandidates,0)
  list.truncated=true
  await assert.rejects(inventory(run),/Incomplete/)
})
