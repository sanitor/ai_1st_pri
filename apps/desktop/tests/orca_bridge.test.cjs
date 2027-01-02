const assert=require('node:assert/strict')
const test=require('node:test')
const {combine,focus,windowsCli}=require('../sources/orca/client.cjs')
const {seat}=require('../sources/orca/index.cjs')
const agent={paneKey:'tab:leaf',state:'working',prompt:'private'}
const w={worktreeId:'w',agents:[agent]}
const t={handle:'secret',worktreeId:'w',tabId:'tab',leafId:'leaf',connected:true}
const snapshot=(work=w,terms=[t])=>combine([work],terms)
const first=rows=>seat([...rows.values()][0])

test('Explorer launch finds the installed CLI without Orca terminal environment',()=>{
  const env={Path:'C:\\Windows\\System32',LOCALAPPDATA:'C:\\Users\\Test User\\AppData\\Local'}
  const cli=env.LOCALAPPDATA+'\\Programs\\Orca\\resources\\bin\\orca.exe'
  const files=new Set()
  const lookup=()=>windowsCli(env,file=>files.has(file))
  assert.throws(lookup,{code:'ORCA_CLI_MISSING'})
  files.add(cli)
  assert.equal(lookup(),cli)
  assert.equal(windowsCli({...env},file=>files.has(file)),cli)
  files.clear()
  assert.throws(lookup,{code:'ORCA_CLI_MISSING'})
})

test('Windows CLI discovery handles custom PATH, GUI folder and system installation',()=>{
  const env={PATH:';.;relative;C:bin;"D:\\Tools 中文";C:\\Orca',ProgramFiles:'C:\\Program Files'}
  const custom='D:\\Tools 中文\\orca.exe'
  const gui='C:\\Orca\\Orca.exe'
  const bundled='C:\\Orca\\resources\\bin\\orca.exe'
  const system='C:\\Program Files\\Orca\\resources\\bin\\orca.exe'
  const files=new Set([custom,gui.toLowerCase(),bundled,system].map(s=>s.toLowerCase()))
  const lookup=()=>windowsCli(env,file=>{
    assert.match(file,/^[A-Z]:\\/)
    return files.has(file.toLowerCase())
  })
  assert.equal(lookup(),custom)
  files.delete(custom.toLowerCase())
  assert.equal(lookup(),bundled)
  files.delete(gui.toLowerCase())
  assert.equal(lookup(),system)
})

test('without excerpts the agent field only uses explicit names',()=>{
  const named=displayName=>first(snapshot({...w,agents:[{...agent,agentType:'codex',displayName,conversationName:'private'}]}))
  assert.equal(named('  Atlas  ').agent,'Atlas')
  assert.equal(named('  ').agent,'codex')
  assert.equal(named(null).agent,'codex')
})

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
  for(const wrong of [{handle:'elsewhere'},{worktreeId:'other'},{tabId:'other'},{leafId:'other'}]){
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

test('summary is opt-in, local to the bridge and limited to uniquely linked seats',async()=>{
  const {request}=require('../sources/orca/index.cjs')
  const work={...w,agents:[{...agent,taskTitle:'Finish layout',toolArguments:'secret arguments'}]}
  const run=async command=>command==='worktree'?{worktrees:[work]}:{terminals:[t]}
  const normal=await request(undefined,run)
  assert.equal('summary' in normal.seats[0],false)
  const enabled=await request(undefined,run,true)
  assert.equal(enabled.seats[0].summary,'Finish layout')
  assert.doesNotMatch(JSON.stringify(enabled),/secret|private|tab:leaf/)
  const detached=await request(undefined,async command=>command==='worktree'?{worktrees:[work]}:{terminals:[]},true)
  assert.equal('summary' in detached.seats[0],false)
  const row=[...combine([work],[t],()=>({summary:'excerpt'})).values()][0]
  assert.equal(row.summary,'excerpt')
  assert.equal('summary' in row.view,false)
})

test('keep the decision or caveat, not fenced code, URLs, tool data or control codes',()=>{
  const {hoverDetails}=require('../sources/seat_summary.cjs')
  const excerpt=a=>hoverDetails(a).reply||hoverDetails(a).summary||''
  const reply='# **请确认** [布局](https://invalid.example)\n```js\nsecret\n```\n- 下一步'
  for(const state of ['waiting','blocked'])
    assert.equal(excerpt({state,prompt:'prompt',lastAssistantMessage:reply}),'请确认 布局\n\n下一步')
  assert.equal(excerpt({state:'done',lastAssistantMessage:'已完成。验证通过。尚未测试多屏。'}),'已完成。验证通过。尚未测试多屏。')
  assert.equal(excerpt({state:'working',prompt:'\x1b[31m任务\x1b[0m'}),'任务')
  assert.equal(excerpt({toolArguments:'secret',terminal:'secret'}),'')
  assert.equal(excerpt({prompt:'👩‍💻'.repeat(1100)}),'👩‍💻'.repeat(1023)+'…')
  assert.equal(excerpt({interrupted:true,lastAssistantMessage:'停止\n```hidden'}),'停止')
})

test('reveal Orca once, only after the selected agent tab is confirmed',async()=>{
  const {request}=require('../sources/orca/index.cjs')
  const id=first(snapshot()).id
  const log=[]
  let receipt={focus:{navigated:true,handle:t.handle,worktreeId:w.worktreeId}}
  let terminals=[t]
  const run=async (command,verb,...args)=>{
    if(command==='worktree')return {worktrees:[w]}
    if(verb==='list')return {terminals}
    assert.deepEqual([command,verb,...args],['terminal','switch','--terminal',t.handle])
    log.push('switch')
    return receipt
  }
  const reveal=async()=>{log.push('reveal')}
  assert.deepEqual(await request(id,run,false,reveal),{ok:true})
  assert.deepEqual(log.splice(0),['switch','reveal'])
  assert.deepEqual(await request(id,run,false,async()=>{throw Error('denied')}),{ok:true,revealed:false})
  assert.deepEqual(log.splice(0),['switch'])
  receipt={focus:{navigated:true,handle:'unrelated'}}
  assert.deepEqual(await request(id,run,false,reveal),{ok:false})
  assert.deepEqual(log.splice(0),['switch','switch'])
  terminals=[]
  assert.deepEqual(await request(id,run,false,reveal),{ok:false})
  assert.deepEqual(log,[])
})

test('latest agent reply wins over title in every state and stays behind the opt-in',async()=>{
  const {request}=require('../sources/orca/index.cjs')
  const {hoverDetails}=require('../sources/seat_summary.cjs')
  for (const state of ['working','idle','waiting','done','blocked']) {
    const work={...w,agents:[{...agent,state,taskTitle:'Old task',lastAssistantMessage:'**Latest** answer'}]}
    const run=async cmd=>cmd==='worktree'?{worktrees:[work]}:{terminals:[t]}
    assert.equal((await request(undefined,run,false)).seats[0].reply,undefined)
    const seat=(await request(undefined,run,true)).seats[0]
    assert.equal(seat.reply,'Latest answer')
    assert.equal(seat.summary,undefined)
  }
  const long=hoverDetails({lastAssistantMessage:'好了。'+'过程。'.repeat(80)+'尚未验证多屏。'})
  assert.equal(long.reply,'好了。'+'过程。'.repeat(80)+'尚未验证多屏。')
  assert.equal(hoverDetails({lastAssistantMessage:'长'.repeat(5000)}).reply,'长'.repeat(4095)+'…')
  assert.deepEqual(hoverDetails({lastAssistantMessage:' ',taskTitle:'Fallback'}),{summary:'Fallback'})
})

test('check the active agent after reveal and retry once within the same worktree',async()=>{
  const {request}=require('../sources/orca/index.cjs')
  const work={...w,isActive:true,agents:[{...agent,paneKey:'other:leaf'},agent]}
  const terms=[{...t,tabId:'other',handle:'other'},t]
  const id=first(snapshot()).id
  const log=[]
  let activeTabId='other',activeLeafId='leaf'
  const run=async(command,verb,...args)=>{
    if(command==='worktree')return {worktrees:[work]}
    if(verb==='switch'){
      assert.deepEqual(args,['--terminal',t.handle])
      log.push('switch')
      return {focus:{navigated:true,handle:t.handle,worktreeId:'w',tabId:t.tabId}}
    }
    if(!args.length)return {terminals:terms}
    assert.deepEqual(args,['--worktree','id:w','--include-visual-layouts'])
    log.push('verify')
    const group={type:'group',activeTabId,tabs:[{tabId:t.tabId,activeLeafId}]}
    activeTabId=t.tabId
    return {visualLayouts:[{worktreeId:'w',root:{type:'split',children:[group]}}]}
  }
  const reveal=async()=>log.push('reveal')
  assert.deepEqual(await request(id,run,false,reveal),{ok:true})
  assert.deepEqual(log.splice(0),['switch','reveal','verify','switch','verify'])
  activeLeafId='wrong'
  assert.deepEqual(await request(id,run,false,reveal),{ok:false})
  assert.deepEqual(log.splice(0),['switch','reveal','verify','switch','verify'])
  activeLeafId='leaf'
  work.isActive=false
  assert.deepEqual(await request(id,run,false,reveal),{ok:false})
})

test('Orca attention identifies a new state without exposing the session or prompt',async()=>{
  const {request}=require('../sources/orca/index.cjs')
  async function read(stateStartedAt){
    const work={...w,agents:[{...agent,state:'waiting',orcaSessionId:'private',stateStartedAt}]}
    const result=await request(undefined,async cmd=>cmd==='worktree'?{worktrees:[work]}:{terminals:[t]})
    return result.seats[0]
  }
  const row=await read(1)
  assert.match(row.eventId,/^[a-f0-9]{64}$/)
  assert.doesNotMatch(JSON.stringify(row),/private/)
  assert.equal((await read(1)).eventId,row.eventId)
  assert.notEqual((await read(2)).eventId,row.eventId)
  assert.equal((await read(null)).eventId,undefined)
})

test('opt-in captions use the conversation, prompt or matched tab without changing identity',async()=>{
  const {request}=require('../sources/orca/index.cjs')
  const a={...agent,agentType:'codex',conversationName:'  Export cover  ',prompt:'请'.repeat(40)}
  const run=async cmd=>cmd==='worktree'?{worktrees:[{...w,agents:[a]}]}:{terminals:[{...t,title:'Cover tab'}]}
  const read=async summaries=>(await request(undefined,run,summaries)).seats[0]
  const privateSeat=await read(false)
  assert.equal(privateSeat.conversation,undefined)
  const seat=await read(true)
  assert.equal(seat.agent,'codex')
  assert.equal(seat.conversation,'Export cover')
  assert.equal(seat.summaryRole,'user')
  delete a.conversationName
  assert.equal((await read(true)).conversation,'请'.repeat(25)+'…')
  delete a.prompt
  assert.equal((await read(true)).conversation,'Cover tab')
  a.lastAssistantMessage='结果\n| A | B |\n| --- | --- |\n| 1 | 2 |'
  const done=await read(true)
  assert.equal(done.reply,a.lastAssistantMessage)
  assert.equal(done.summaryRole,undefined)
  assert.equal(done.id,privateSeat.id)
})

test('worktree unread never lights up sibling agents',()=>{
  const agents=[false,true,false].map((unread,i)=>({...agent,paneKey:'tab:'+i,state:'done',activity:{unread}}))
  const terms=agents.map((_,i)=>({...t,leafId:String(i),handle:'term'+i}))
  const modes=unread=>[...snapshot({...w,agents,unread},terms).values()].map(row=>seat(row).mode)
  assert.deepEqual(modes(true),['idle','done','idle'])
  assert.deepEqual(modes(false),['idle','done','idle'])
  for(const a of agents)delete a.activity
  assert.deepEqual(modes(true),['idle','idle','idle'])
  agents[0].state=agents[2].state='working'
  assert.deepEqual(modes(true),['write','done','write'])
})

test('paired remote Orca environments aggregate safely, isolate IDs, route --environment and tolerate offline peers',async()=>{
  const {request}=require('../sources/orca/index.cjs')
  const {remoteEnvironments}=require('../sources/orca/client.cjs')
  const hostScope={
    hostIds:['local'],
    omittedHostIds:['runtime:peer-1','runtime:peer-down','runtime:local','invalid id'],
    omittedHostSelectors:[{hostId:'runtime:peer-1',selector:'--environment workstation'}]
  }
  assert.deepEqual(remoteEnvironments(hostScope),[
    {id:'peer-1',name:'workstation'},
    {id:'peer-down',name:'peer-down'}
  ])
  const localWork={worktreeId:'w',repoId:'same-repo',repo:'/home/u/ai_1st_pri',displayName:'ai_1st_pri',path:'/home/u/ai_1st_pri',
    environment:{id:'local',name:'local'},agents:[{...agent,lastAssistantMessage:'Local reply'}]}
  const remoteWork={worktreeId:'w',repoId:'same-repo',repo:'/home/u/ai_1st_pri',displayName:'ai_1st_pri',path:'/remote/secret',
    environment:{id:'peer-1',name:'workstation'},isActive:false,agents:[{...agent,lastAssistantMessage:'Remote reply'}]}
  const calls=[]
  const run=async(cmd,verb,...args)=>{
    calls.push([cmd,verb,...args])
    const envIdx=args.indexOf('--environment')
    const env=envIdx>=0?args[envIdx+1]:'local'
    if(env==='peer-down')throw Error('Peer offline')
    if(cmd==='worktree'){
      return env==='local'?{worktrees:[localWork],hostScope}:{worktrees:[remoteWork]}
    }
    if(verb==='list'){
      return {terminals:[{...t,handle:env==='local'?'h-local':'h-remote'}]}
    }
    if(verb==='switch'){
      return {focus:{navigated:true,handle:env==='local'?'h-local':'h-remote',worktreeId:'w',tabId:t.tabId,leafId:t.leafId}}
    }
    throw Error('Unexpected '+cmd+' '+verb)
  }
  const snap=await request(undefined,run,true)
  assert.equal(snap.seats.length,2)
  const [localSeat,remoteSeat]=snap.seats
  assert.notEqual(localSeat.id,remoteSeat.id)
  assert.notEqual(localSeat.projectId,remoteSeat.projectId)
  assert.equal(localSeat.projectName,'ai_1st_pri')
  assert.equal(remoteSeat.projectName,'ai_1st_pri @workstation')
  const {dispatch}=require('../sources/host.cjs')
  const scoped=scope=>dispatch({source:'orca',orcaScope:scope},undefined,{
    run:(cmd,...args)=>cmd==='status'?{runtime:{reachable:true,appVersion:'1.4.329'}}:run(cmd,...args)
  })
  calls.length=0
  await assert.rejects(scoped('../bad'),/Invalid Orca host/)
  const local=await scoped('local')
  assert.deepEqual(local.seats.map(s=>s.id),[localSeat.id])
  assert.ok(!calls.some(args=>args.includes('--environment')))
  const [up,down]=local.orcaPoll.peers
  const online=await scoped(up)
  assert.deepEqual(online.seats.map(s=>s.id),[remoteSeat.id])
  assert.deepEqual(online.orcaPoll.failed,[])
  assert.equal(online.orcaPoll.hosts[up],'workstation')
  const wrong=await dispatch({source:'orca',orcaScope:'local',focus:remoteSeat.id},undefined,{
    run:(cmd,...args)=>cmd==='status'?{runtime:{reachable:true,appVersion:'1.4.329'}}:run(cmd,...args)
  })
  assert.equal(wrong.ok,false)
  assert.ok(!calls.some(args=>args.includes('switch')))
  assert.ok(!calls.some(args=>args.includes('peer-down')))
  assert.deepEqual((await scoped(down)).orcaPoll.failed,[down])
  assert.equal(remoteSeat.reply,'Remote reply')
  assert.equal(remoteSeat.root,undefined)
  assert.doesNotMatch(JSON.stringify(remoteSeat),/\/remote\/secret|peer-1/)
  calls.length=0
  const revealed=[]
  const res=await request(remoteSeat.id,run,false,async()=>{revealed.push('reveal')})
  assert.deepEqual(res,{ok:true})
  assert.deepEqual(revealed,['reveal'])
  assert.ok(calls.some(c=>c[0]==='terminal'&&c[1]==='switch'&&c.includes('--terminal')&&c.includes('h-remote')&&c.includes('--environment')&&c.includes('peer-1')))
})

test('paired remote agents link to live client-owned PTYs via recordedPaneKey while local orphaned panes stay unlinked',async()=>{
  const {request}=require('../sources/orca/index.cjs')
  const remoteAgent={paneKey:'tab-r:leaf-r',address:'term-remote',hasLivePty:true,state:'working',agentType:'antigravity',lastAssistantMessage:'Running remotely'}
  const remoteTerm={handle:'term-remote',worktreeId:'w-r',tabId:'pty:w-r@@abc',leafId:'pty:w-r@@abc',recordedPaneKey:'tab-r:leaf-r',connected:true,orphaned:true}
  const localWork={worktreeId:'w-l',repo:'/home/u/local',displayName:'local',environment:{id:'local',name:'local'},agents:[{...agent,paneKey:'tab-l:leaf-l'}]}
  const localTerm={handle:'term-local',worktreeId:'w-l',tabId:'pty:w-l@@xyz',leafId:'pty:w-l@@xyz',recordedPaneKey:'tab-l:leaf-l',connected:true,orphaned:true}
  const remoteWork={worktreeId:'w-r',repo:'/home/u/demo-app',displayName:'demo-app',environment:{id:'peer-1',name:'workstation'},agents:[remoteAgent]}
  const hostScope={hostIds:['local'],omittedHostIds:['runtime:peer-1'],omittedHostSelectors:[{hostId:'runtime:peer-1',selector:'--environment workstation'}]}
  const run=async(cmd,verb,...args)=>{
    const envIdx=args.indexOf('--environment')
    const env=envIdx>=0?args[envIdx+1]:'local'
    if(cmd==='worktree')return env==='local'?{worktrees:[localWork],hostScope}:{worktrees:[remoteWork]}
    if(verb==='list')return {terminals:[env==='local'?localTerm:remoteTerm]}
    if(verb==='switch')return {focus:{navigated:true,handle:'term-remote',worktreeId:'w-r',tabId:'tab-r',leafId:'leaf-r'}}
    throw Error('Unexpected '+cmd+' '+verb)
  }
  const snap=await request(undefined,run,true)
  assert.equal(snap.seats.length,2)
  const [localSeat,remoteSeat]=snap.seats
  assert.equal(localSeat.linked,false)
  assert.equal(remoteSeat.linked,true)
  assert.equal(remoteSeat.mode,'write')
  assert.equal(remoteSeat.reply,'Running remotely')
  assert.deepEqual(await request(remoteSeat.id,run,false,async()=>{}),{ok:true})
})
