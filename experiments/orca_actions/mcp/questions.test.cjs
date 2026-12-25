const test=require('node:test')
const assert=require('node:assert/strict')
const fs=require('node:fs')
const {spawn}=require('node:child_process')
const {once}=require('node:events')
const {createInterface}=require('node:readline')
const {setTimeout:delay}=require('node:timers/promises')
const {dispatch}=require('./replay.cjs')

test('Orca tool binds one live question to one unique incarnation', {skip:process.platform!=='darwin',timeout:12000},async t=>{
  const home=process.env.HOME
  process.env.HOME=fs.mkdtempSync('/tmp/pri-q-')
  const handle='synthetic'
  const child=spawn(process.execPath,[require.resolve('./ask.cjs')],{
    env:{HOME:process.env.HOME,ORCA_TERMINAL_HANDLE:handle},stdio:['pipe','pipe','inherit']
  })
  t.after(async()=>{
    child.stdin.end()
    if(child.exitCode===null)await once(child,'exit')
    fs.rmSync(process.env.HOME,{recursive:true,force:true})
    process.env.HOME=home
  })
  const responses=createInterface({input:child.stdout})[Symbol.asyncIterator]()
  const send=(method,id,params)=>child.stdin.write(JSON.stringify({method,id,params,jsonrpc:'2.0'})+'\n')
  const next=async()=>JSON.parse((await responses.next()).value)
  send('initialize',1,{protocolVersion:'2025-06-18'})
  assert.equal((await next()).result.serverInfo.name,'ai-1st-pri')
  send('tools/list',2)
  assert.equal((await next()).result.tools[0].name,'ask_student')
  const terms=['a','b'].map(tabId=>({tabId,handle:tabId==='a'?handle:'other',worktreeId:'w',
    leafId:'leaf',incarnationId:'first',connected:true}))
  const agents=terms.map(t=>({paneKey:t.tabId+':leaf',state:'working',agentType:'codex'}))
  const run=async(cmd,op)=>{
    if(cmd==='status')return {runtime:{reachable:true,appVersion:'1.4.319'}}
    if(cmd==='terminal' && op==='list')return {terminals:terms}
    if(cmd==='worktree' && op==='ps')return {worktrees:[{worktreeId:'w',displayName:'p',agents}]}
    throw Error('Unexpected Orca operation')
  }
  const get=(input={})=>dispatch({source:'orca',summaries:true,questions:true,...input},undefined,{run})
  const start=async(id,multiple=false)=>{
    send('tools/call',id,{name:'ask_student',arguments:{question:'Which?',options:['PNG','JPG'],multiple}})
    for(let i=0;i<80;i++){
      const {seats}=await get()
      if(seats[0].prompt){
        assert.equal(seats[1].mode,'write')
        assert.equal(seats[0].mode,'wait')
        assert.equal(seats[0].attention,true)
        assert.ok(!JSON.stringify(seats).includes(handle))
        return {id:seats[0].id,token:seats[0].prompt.token,indices:[1]}
      }
      await delay(15)
    }
    assert.fail('No question')
  }
  const answer=await start(3)
  for(const disabled of [{summaries:false},{questions:false}]){
    assert.equal((await get(disabled)).seats[0].prompt,undefined)
    assert.equal((await get({...disabled,answer})).ok,false)
  }
  for(const indices of [[0,1],[-1],[2],[],[0,0],['0']])
    assert.equal((await get({answer:{...answer,indices}})).ok,false)
  terms[1].handle=handle
  assert.ok((await get()).seats.every(row=>!row.prompt))
  terms[1].handle='other'
  terms[0].incarnationId='replacement'
  assert.equal((await get()).seats[0].prompt,undefined)
  assert.equal((await get({answer})).ok,false)
  terms[0].incarnationId='first'
  send('notifications/cancelled',undefined,{requestId:3})
  send('ping',4)
  assert.equal((await next()).id,4)
  const fresh=await start(5)
  assert.notEqual(fresh.token,answer.token)
  assert.equal((await get({answer})).ok,false)
  const replies=await Promise.all([get({answer:fresh}),get({answer:fresh})])
  assert.equal(replies.filter(r=>r.ok).length,1)
  const reply=await next()
  assert.equal(reply.id,5)
  assert.deepEqual(JSON.parse(reply.result.content[0].text).answers,['JPG'])
  const multi=await start(6,true)
  assert.ok((await get({answer:{...multi,indices:[0,1]}})).ok)
  assert.deepEqual(JSON.parse((await next()).result.content[0].text).answers,['PNG','JPG'])
  assert.equal((await get()).seats[0].mode,'write')
})
