const test=require('node:test')
const assert=require('node:assert/strict')
const fs=require('node:fs'),os=require('node:os'),path=require('node:path'),zlib=require('node:zlib')
const {dispatch}=require('../sources/host.cjs')
const {parse}=require('../sources/orca/menu.cjs')

const codex=[
  'Question 1/1 (1 unanswered)','选择格式',
  '› 1. PNG       透明背景','2. JPG       照片',
  '3. None of the above  Optionally, add details in notes (tab)',
  'tab to add notes | enter to submit answer | esc to interrupt'
]
const claude=['☐ Format','Choose format','❯ 1. PNG','Image','2. JPG','Photo','3. Type something.',
  '────────','4. Chat about this','Enter to select · ↑/↓ to navigate · Esc to cancel']
const opencode=['▣  Build · mock','┃','┃  Choose format','┃','┃  1. PNG','┃     Image',
  '┃  2. JPG','┃     Photo','┃  3. Type your own answer','┃','┃  ↑↓ select  enter submit  esc dismiss','┃']
const frame=tail=>({tail,source:'screen',status:'running',handle:'private',latestCursor:10})

test('native menus require complete numbered options, prompt and footer',()=>{
  for(const [name,lines] of Object.entries({codex,claude,opencode})){
    assert.equal(parse(name,frame(lines)).options.length,2)
    for(const tail of [lines.slice(0,-1),lines.slice(1),[...lines,'$ '],
        lines.map(l=>l.replace('2. JPG','1. JPG')),lines.map(l=>l.replace('JPG','PNG')),
        lines.map(l=>l.replace('2. JPG','2. JPG ✓'))]){
      assert.equal(parse(name,frame(tail)),null)
    }
    for(const update of [{draft:'unsent'},{source:'stream'},{status:'exited'}])
      assert.equal(parse(name,{...frame(lines),...update}),null)
  }
  assert.equal(parse('claude',frame(['Do you want to create a file?','❯ 1. Yes','2. No','Esc to cancel · Tab to amend'])),null)
  assert.equal(parse('opencode',frame(['┃  △ Permission required','┃  Allow once   Allow always   Reject'])),null)
})

function fixture(client='codex',lines=codex){
  const a={paneKey:'t:l',state:'waiting',agentType:client,stateStartedAt:42,agentWait:{source:'hook',since:42}}
  const term={worktreeId:'w',tabId:'t',leafId:'l',handle:'private',incarnationId:'one',
    agentIdentity:client,verdict:'live',connected:true,writable:true}
  const worktree={worktreeId:'w',displayName:'Demo',agents:[a]}
  const state={a,term,screen:frame(lines),keys:[],reads:0,terms:[term],worktree}
  async function run(cmd,op,...args){
    if(cmd==='status')return {runtime:{appVersion:'1.4.319',reachable:true}}
    if(cmd==='worktree' && op==='ps')return {worktrees:[state.worktree]}
    if(cmd==='terminal' && op==='list')return {terminals:state.terms}
    assert.deepEqual(args.slice(0,2),['--terminal','private'])
    if(op==='read'){
      state.reads++
      state.onRead?.()
      assert.deepEqual(args.slice(2),['--screen'])
      return {terminal:state.screen}
    }
    assert.equal(op,'send')
    state.keys.push(args.slice(2))
    state.onKey?.()
    return {send:{}}
  }
  state.get=(data={})=>dispatch({source:'orca',terminalQuestions:true,summaries:true,...data},undefined,{run})
  state.prompt=async()=> {
    const {seats:[row]}=await state.get()
    const {seats:[shown]}=await state.get({hover:row.id})
    return {id:row.id,token:shown.prompt.token,indices:[1]}
  }
  return state
}
const desktop={skip:!['darwin','win32','linux'].includes(process.platform)}

test('no scan when off, wrong hover, old MCP opt-in or missing native wait hook',desktop,async()=>{
  const f=fixture()
  const {seats:[s]}=await f.get()
  for(const flags of [{terminalQuestions:false,questions:true},{summaries:false},{hover:'0'.repeat(64)}])
    assert.equal((await f.get({hover:s.id,...flags})).seats[0].prompt,undefined)
  f.a.agentWait={source:'prompt-text',reason:'agent-startup-menu-prompt'}
  assert.equal((await f.get({hover:s.id})).seats[0].prompt,undefined)
  assert.equal(f.reads,0)
})

test('stale, disabled, ambiguous, changed identity or manual answer never writes',desktop,async()=>{
  for(const change of [
    f=>f.term.incarnationId='two',f=>f.term.agentIdentity='claude',f=>f.term.orphaned=true,
    f=>f.a.state='done',f=>f.a.stateStartedAt++,f=>f.a.agentWait.since++,
    f=>f.screen.latestCursor++,f=>f.screen.tail=['$'],f=>f.screen.draft='draft',
    f=>f.terms.push({...f.term,leafId:'other'}),f=>f.screen.tail=['changed',...codex]
  ]){
    const f=fixture(), answer=await f.prompt()
    change(f)
    assert.ok(!(await f.get({answer}).catch(()=>({ok:false}))).ok)
    assert.deepEqual(f.keys,[])
  }
  const f=fixture(),answer=await f.prompt()
  for(const indices of [[0,1],[-1],[2],[],[0,0],['0']])
    assert.equal((await f.get({answer:{...answer,indices}})).ok,false)
  assert.equal((await f.get({answer,terminalQuestions:false})).ok,false)
  assert.deepEqual(f.keys,[])
})

test('never press Enter after a mismatched cursor move or retry a lost receipt',desktop,async()=>{
  for(const update of [()=>{},f=>f.screen.tail=['$'],f=>f.a.state='done',()=>{throw Error('lost')}]) {
    const f=fixture(),answer=await f.prompt()
    f.onKey=()=>update(f)
    assert.equal((await f.get({answer})).ok,false)
    assert.deepEqual(f.keys,[['--text','\x1b[B']])
  }
})

test('OpenCode shortcut sends exactly one digit with no trailing enter',desktop,async()=>{
  const f=fixture('opencode',opencode),answer=await f.prompt()
  f.onKey=()=>{f.a.state='working'; f.screen.tail=['received JPG']}
  assert.equal((await f.get({answer})).ok,true)
  assert.equal((await f.get({answer})).ok,false)
  assert.deepEqual(f.keys,[['--text','2']])
})

test('only contiguous description lines in the same column are folded',()=>{
  for (const [name,lines,index,prefix] of [
    ['codex',codex,2,' '.repeat(codex[2].indexOf('透明'))],
    ['claude',claude,3,'     '],['opencode',opencode,5,'┃     ']
  ]) {
    const tail=lines.slice()
    tail.splice(index,1,(name==='codex'?'› 1. PNG       ':prefix)+'保留原始',prefix+'文件')
    assert.equal(parse(name,frame(tail)).options[0],'PNG · 保留原始文件')
    for (const part of ['文件',' '+prefix+' 文件',prefix+'2. other',prefix+'\u202eother',prefix+'x'.repeat(510)]) {
      const bad=tail.slice()
      bad[index+1]=part
      assert.equal(parse(name,frame(bad)),null)
    }
  }
})

const moved=codex.map(s=>s.replace('› 1.','1.').replace('2. JPG','› 2. JPG'))
test('a delayed repaint or receipt causes only reads, never duplicate input',desktop,async()=>{
  const f=fixture(),answer=await f.prompt()
  f.onKey=()=>{
    let reads=0
    f.onRead=()=>{
      if (++reads!==2) return
      if (f.keys.length===1) f.screen=frame(moved)
      else { f.a.state='working'; f.screen=frame(['received JPG']) }
    }
  }
  assert.equal((await f.get({answer})).ok,true)
  assert.deepEqual(f.keys,[['--text','\x1b[B'],['--enter']])
})

test('a new question or waiting event after navigation blocks Enter',desktop,async()=>{
  for (const change of [f=>f.screen.tail[1]='另一个问题',f=>f.a.agentWait.since++,f=>f.term.incarnationId='two']) {
    const f=fixture(),answer=await f.prompt()
    f.onKey=()=>{f.screen=frame(moved.slice());change(f)}
    assert.equal((await f.get({answer})).ok,false)
    assert.deepEqual(f.keys,[['--text','\x1b[B']])
  }
})

test('Claude multi-select wraps at a different indent from single choice',()=>{
  const lines=['←  ☐ Format  ✔ Submit  →','选择格式','❯ 1. [ ] PNG','  保留原始','  文件',
    '  2. [ ] JPG','  快速预览','  3. [ ] Type something','     Submit',...claude.slice(-3)]
  assert.deepEqual(parse('claude',frame(lines)).options,['PNG · 保留原始文件','JPG · 快速预览'])
})

test('missing Confirm on OpenCode review blocks the final Enter',desktop,async()=>{
  const lines=['▣  Build · mock','┃   Format   Confirm','┃  Choose format (select all that apply)',
    '┃  1. [ ] PNG','┃     Image','┃  2. [ ] JPG','┃     Photo','┃  3. [ ] Type your own answer',
    '┃  ⇆ tab  ↑↓ select  enter toggle  esc dismiss','┃']
  const f=fixture('opencode',lines),answer=await f.prompt()
  f.onKey=()=>{
    f.screen=frame(f.keys.length===1?lines.map(s=>s.replace('[ ] JPG','[✓] JPG')):
      ['┃   Format','┃  Review','┃  Format: JPG','┃  ⇆ tab  enter submit  esc dismiss','┃'])
  }
  assert.equal((await f.get({answer})).ok,false)
  assert.deepEqual(f.keys,[['--text','2'],['--text','\t']])
})

test('missing hook shows a local explanation with no terminal read',desktop,async()=>{
  const f=fixture()
  delete f.a.agentWait
  const {seats:[s]}=await f.get()
  assert.equal((await f.get({hover:s.id})).seats[0].hint,'hook')
  assert.equal(f.reads,0)
})

const working=['• Working (2s • esc to interrupt)','› Ask Codex to do anything','  gpt-5.4 high · demo','  ← for agents · ? for shortcuts']
const busyTyped=['• Working (2s • esc to interrupt)','›','  gpt-5.4 high · demo','  ← for agents · tab to queue message']
const queuedTail=['• Working (4s • esc to interrupt)','• Queued follow-up inputs','↳ 继续','shift + ← edit last queued message',
  '› Ask Codex to do anything','  gpt-5.4 high · demo','  ← for agents · ? for shortcuts']
function workingFixture(lines=working) {
  const f=fixture('codex',lines)
  Object.assign(f.a,{state:'working',orcaSessionId:'session'})
  delete f.a.agentWait
  return f
}

test('working Codex follow-up is opt-in, bound to the turn and queues with Tab',desktop,async()=>{
  const f=workingFixture()
  const [row]=(await f.get()).seats
  assert.match(row.followKey,/^[a-f0-9]{64}$/)
  assert.equal((await f.get({terminalQuestions:false})).seats[0].followKey,undefined)
  assert.equal((await f.get({summaries:false})).seats[0].followKey,undefined)
  const shown=(await f.get({hover:row.id})).seats[0]
  assert.equal(shown.prompt.kind,'queue')
  assert.equal(shown.prompt.multiline,false)
  assert.equal(shown.prompt.custom,false)
  assert.deepEqual(shown.prompt.options,[])
  assert.deepEqual(f.keys,[])
  const answer={id:row.id,token:shown.prompt.token,text:'继续',indices:[]}
  f.screen.tail=working.map(s=>s.replace('2s','9s'))
  assert.equal((await f.get({hover:row.id})).seats[0].prompt.token,shown.prompt.token)
  f.screen.tail=working
  for(const invalid of [{text:'',indices:[]},{text:'继续\n第二行',indices:[]},{text:'/exit',indices:[]},{text:'继续',indices:[0]}])
    assert.equal((await f.get({answer:{...answer,...invalid}})).ok,false)
  assert.deepEqual(f.keys,[])
  f.a.stateStartedAt++
  assert.equal((await f.get({answer})).ok,false)
  assert.deepEqual(f.keys,[])
  f.a.stateStartedAt--
  f.onKey=()=>{
    if(f.keys.length===1) {
      f.screen.draft=answer.text
      f.screen.tail=busyTyped
    } else {
      delete f.screen.draft
      f.screen.tail=queuedTail
    }
  }
  assert.equal((await f.get({answer})).ok,true)
  assert.deepEqual(f.keys,[['--text','继续'],['--text','\t']])
  assert.notEqual((await f.get({hover:row.id})).seats[0].prompt.token,shown.prompt.token)
  assert.equal((await f.get({answer})).ok,false)
  assert.equal(f.keys.length,2)
  f.a.state='done'
  f.a.stateStartedAt++
  assert.equal((await f.get()).seats[0].followKey,row.followKey)
  f.a.orcaSessionId='other'
  assert.notEqual((await f.get()).seats[0].followKey,row.followKey)
  f.term.writable=false
  assert.equal((await f.get()).seats[0].followKey,undefined)
})

test('working Codex queue stops on drafts, menus, wrong echoes and missing receipts',desktop,async()=>{
  const f=workingFixture()
  f.screen.draft='mine'
  const [row]=(await f.get()).seats
  assert.equal((await f.get({hover:row.id})).seats[0].prompt,undefined)
  assert.deepEqual(f.keys,[])
  delete f.screen.draft
  f.screen.tail=collapsed
  assert.equal((await f.get({hover:row.id})).seats[0].prompt,undefined)
  for (const client of ['claude','opencode']) {
    const g=fixture(client,['──','❯','──','● high · /effort'])
    Object.assign(g.a,{state:'working',orcaSessionId:'session'})
    delete g.a.agentWait
    const [seat]=(await g.get()).seats
    assert.equal((await g.get({hover:seat.id})).seats[0].prompt,undefined)
    assert.deepEqual(g.keys,[])
  }
  for (const situation of ['wrong echo','menu','lost receipt']) {
    const g=workingFixture()
    const {seats:[seat]}=await g.get()
    const {seats:[hover]}=await g.get({hover:seat.id})
    const answer={id:seat.id,token:hover.prompt.token,text:'继续',indices:[]}
    g.onKey=()=>{
      if(g.keys.length===1) {
        if(situation==='wrong echo') g.screen.draft='original'
        else if(situation==='menu') { delete g.screen.draft; g.screen.tail=codex }
        else { g.screen.draft=answer.text; g.screen.tail=busyTyped }
      } else {
        delete g.screen.draft
        g.screen.tail=working
      }
    }
    assert.equal((await g.get({answer})).ok,false)
    // A changed echo or a question menu appearing mid-gesture blocks Tab.
    assert.deepEqual(g.keys,situation==='lost receipt'?[['--text','继续'],['--text','\t']]:[['--text','继续']])
  }
  for (const change of [g=>{g.a.state='done';g.a.stateStartedAt++},g=>g.a.stateStartedAt++]) {
    const g=workingFixture()
    const {seats:[seat]}=await g.get()
    const {seats:[hover]}=await g.get({hover:seat.id})
    const answer={id:seat.id,token:hover.prompt.token,text:'继续',indices:[]}
    change(g)
    assert.equal((await g.get({answer})).ok,false)
    assert.deepEqual(g.keys,[])
  }
})

test('working Codex queue accepts a truncated queue preview as receipt',desktop,async()=>{
  const f=workingFixture()
  const {seats:[seat]}=await f.get()
  const {seats:[hover]}=await f.get({hover:seat.id})
  const text='把封面的标题改成深绿色并保留插画'
  const answer={id:seat.id,token:hover.prompt.token,text,indices:[]}
  f.onKey=()=>{
    if(f.keys.length===1) { f.screen.draft=text; f.screen.tail=busyTyped }
    else {
      delete f.screen.draft
      f.screen.tail=['• Working (4s • esc to interrupt)','• Queued follow-up inputs','↳ 把封面的标题改成…',
        'shift + ← edit last queued message','› Ask Codex to do anything','  gpt-5.4 high · demo',
        '  ← for agents · ? for shortcuts']
    }
  }
  assert.equal((await f.get({answer})).ok,true)
  assert.deepEqual(f.keys,[['--text',text],['--text','\t']])
})

const dshTop='╭'+'─'.repeat(126)+'╮'
const dshBottom='╰'+'─'.repeat(126)+'╯'
const dshComposerRow='⌸ ❯'+' '.repeat(124)+'⛶'
const dshStatus='deepseek-flash · ● 1 · max · cache 98.3%/98.0% · ai_1st_pri · ctx 22% (231k/1.0m)'
const dshWorking=['  ⏵ 检查当前状态',dshTop,dshComposerRow,dshBottom,'231k/1.0M 22.0%',dshStatus,'esc to interrupt']
const dshTyped=[dshTop,'❯',dshBottom,'231k/1.0M 22.0%',dshStatus,'esc to interrupt']
const dshQueued=['⏳ Queued · delivered after the turn','↳ 继续','Alt+↑ Retract · Esc interrupts and holds the queue',
  dshTop,dshComposerRow,dshBottom,'231k/1.0M 22.0%',dshStatus,'esc to interrupt']
function dshFixture(lines=dshWorking) {
  const f=fixture('dsh',lines)
  Object.assign(f.a,{state:'working',orcaSessionId:'session'})
  delete f.a.agentWait
  return f
}

test('working DSH follow-up is bound to the turn and queues with Tab',desktop,async()=>{
  const f=dshFixture()
  const [row]=(await f.get()).seats
  assert.match(row.followKey,/^[a-f0-9]{64}$/)
  const shown=(await f.get({hover:row.id})).seats[0]
  assert.equal(shown.prompt.kind,'queue')
  assert.equal(shown.prompt.multiline,false)
  assert.deepEqual(f.keys,[])
  const answer={id:row.id,token:shown.prompt.token,text:'继续',indices:[]}
  f.screen.tail=dshWorking.map(s=>s.replace('当前状态','别的事'))
  assert.equal((await f.get({hover:row.id})).seats[0].prompt.token,shown.prompt.token)
  f.screen.tail=dshWorking
  f.a.stateStartedAt++
  assert.equal((await f.get({answer})).ok,false)
  assert.deepEqual(f.keys,[])
  f.a.stateStartedAt--
  f.screen.draft='mine'
  assert.equal((await f.get({hover:row.id})).seats[0].prompt,undefined)
  delete f.screen.draft
  let tabbed=false
  f.onKey=()=>{
    if(!tabbed){ tabbed=true; f.screen.draft=answer.text; f.screen.tail=dshTyped }
    else { delete f.screen.draft; f.screen.tail=dshQueued }
  }
  assert.equal((await f.get({answer})).ok,true)
  assert.deepEqual(f.keys,[['--text','继续'],['--text','\t']])
  assert.notEqual((await f.get({hover:row.id})).seats[0].prompt.token,shown.prompt.token)
  assert.equal((await f.get({answer})).ok,false)
  assert.equal(f.keys.length,2)
})

test('DSH approval and question panels block queue and follow-up keys',desktop,async()=>{
  for (const extra of [
    ['──────────────── Awaiting approval · pwsh ────────────────'],
    ['▸ 📋 Question 1/1 · 选择格式','⏸ Waiting for your answer — ctrl+o to expand'],
    ['↑/↓ select · Enter confirm · Esc reject'],
    ['↑/↓ select · Enter submit · Esc cancel']
  ]) {
    const f=dshFixture([...extra,...dshWorking])
    const [row]=(await f.get()).seats
    assert.equal((await f.get({hover:row.id})).seats[0].prompt,undefined)
    assert.deepEqual(f.keys,[])
    const done=fixture('dsh',[...extra,dshTop,dshComposerRow,dshBottom,dshStatus])
    Object.assign(done.a,{state:'done',orcaSessionId:'session'})
    delete done.a.agentWait
    const [seat]=(await done.get()).seats
    assert.equal((await done.get({hover:seat.id})).seats[0].prompt,undefined)
    assert.deepEqual(done.keys,[])
  }
  const f=dshFixture()
  const {seats:[seat]}=await f.get()
  const {seats:[shown]}=await f.get({hover:seat.id})
  const answer={id:seat.id,token:shown.prompt.token,text:'继续',indices:[]}
  f.onKey=()=>{ f.screen.draft=answer.text; f.screen.tail=['──── Awaiting approval · pwsh ────',...dshTyped] }
  assert.equal((await f.get({answer})).ok,false)
  assert.deepEqual(f.keys,[['--text','继续']])
})

test('DSH queue never repeats input or confirms a missing or wrong receipt',desktop,async()=>{
  for (const situation of ['wrong echo','lost','truncated']) {
    const f=dshFixture()
    const {seats:[seat]}=await f.get()
    const {seats:[hover]}=await f.get({hover:seat.id})
    const text='把封面的标题改成深绿色并保留插画'
    const answer={id:seat.id,token:hover.prompt.token,text:situation==='truncated'?text:'继续',indices:[]}
    f.onKey=()=>{
      if(f.keys.length===1) {
        if(situation==='wrong echo') f.screen.draft='original'
        else { f.screen.draft=answer.text; f.screen.tail=dshTyped }
      } else {
        delete f.screen.draft
        f.screen.tail=situation==='truncated'
          ? ['⏳ Queued · delivered after the turn','↳ 把封面的标题改成…',
              'Alt+↑ Retract · Esc interrupts and holds the queue',
              dshTop,dshComposerRow,dshBottom,'231k/1.0M 22.0%',dshStatus,'esc to interrupt']
          : dshWorking
      }
    }
    const reply=await f.get({answer})
    assert.equal(reply.ok,situation==='truncated')
    assert.deepEqual(f.keys,situation==='wrong echo'?[['--text',answer.text]]:[['--text',answer.text],['--text','\t']])
    if(situation!=='truncated') assert.equal(reply.changed,undefined)
  }
})

test('completed DSH follow-up sends a new turn after verifying the idle composer',desktop,async()=>{
  const idle=[dshTop,dshComposerRow,dshBottom,dshStatus]
  const f=fixture('dsh',idle)
  Object.assign(f.a,{state:'done',orcaSessionId:'session'})
  delete f.a.agentWait
  const {seats:[seat]}=await f.get()
  const {seats:[hover]}=await f.get({hover:seat.id})
  assert.equal(hover.prompt.kind,'follow')
  assert.equal(hover.prompt.multiline,true)
  const answer={id:seat.id,token:hover.prompt.token,text:'继续',indices:[]}
  f.onKey=()=>{
    if(f.keys.length===1){ f.screen.draft=answer.text; f.screen.tail=[dshTop,'❯',dshBottom,dshStatus] }
    else { delete f.screen.draft; f.a.state='working'; f.screen.tail=dshWorking }
  }
  assert.equal((await f.get({answer})).ok,true)
  assert.deepEqual(f.keys,[['--text','继续'],['--enter']])
  const stale=fixture('dsh',dshWorking)
  Object.assign(stale.a,{state:'done',orcaSessionId:'session'})
  delete stale.a.agentWait
  const [pending]=(await stale.get()).seats
  assert.equal((await stale.get({hover:pending.id})).seats[0].prompt,undefined)
})

test('DSH bubble shows current activity while working and the final reply when done',desktop,async()=>{
  const tmp=fs.mkdtempSync(path.join(os.tmpdir(),'dsh-test-'))
  const home=path.join(tmp,'dsh-home'),project=path.join(tmp,'project')
  const session=path.join(home,'sessions','--ws--','sess-1')
  fs.mkdirSync(session,{recursive:true})
  fs.mkdirSync(path.join(home,'storages','session_projcache','sessions'),{recursive:true})
  fs.mkdirSync(project,{recursive:true})
  const log=[
    {type:'session',version:4,id:'sess-1',cwd:project},
    {type:'user/message',data:{source:{kind:'user'},content:[{type:'text',text:'旧问题'}]}},
    {type:'assistant/message',data:{message:{role:'assistant',content:[{type:'text',text:'旧回复'}]}}},
    {type:'turn/end'},
    {type:'user/message',data:{source:{kind:'user'},content:[{type:'text',text:'写点东西'}]}},
    {type:'assistant/message',data:{message:{role:'assistant',content:[
      {type:'text',text:'最终回复'},{type:'tool-call',name:'pwsh'}]}}},
    {type:'tool/call',data:{callId:'call-1',name:'pwsh'}}
  ].map(value=>JSON.stringify(value)).join('\n')
  fs.writeFileSync(path.join(session,'session.v4.jsonl.zstd'),zlib.zstdCompressSync(Buffer.from(log)))
  const trackerFile=path.join(home,'storages','session_projcache','sessions','sess-1.json')
  const writeTracker=tracker=>fs.writeFileSync(trackerFile,JSON.stringify({record:{rows:{workingActivity:{val:{tracker}}}}}))
  const oldHome=process.env.DSH_HOME
  process.env.DSH_HOME=home
  try {
    const f=fixture('dsh',dshWorking)
    f.worktree.path=project
    Object.assign(f.a,{state:'working',orcaSessionId:'session',prompt:'写点东西',
      lastAssistantMessage:'工具输出不应显示',toolName:'pwsh'})
    delete f.a.agentWait
    writeTracker({phase:'tool',activeTools:[{name:'pwsh'}],doneQueue:[]})
    let seat=(await f.get()).seats[0]
    assert.equal(seat.activity,'正在执行命令')
    assert.equal(seat.reply,undefined)
    writeTracker({phase:'thinking',activeTools:[],doneQueue:[]})
    seat=(await f.get()).seats[0]
    assert.equal(seat.activity,'正在思考…')
    assert.equal(seat.reply,undefined)
    fs.rmSync(trackerFile)
    seat=(await f.get()).seats[0]
    assert.equal(seat.activity,'正在执行命令')
    f.a.state='done'
    seat=(await f.get()).seats[0]
    assert.equal(seat.reply,'最终回复')
    assert.equal(seat.activity,undefined)
    f.a.state='working'
    f.worktree.path=path.join(tmp,'other')
    seat=(await f.get()).seats[0]
    assert.equal(seat.activity,undefined)
    assert.equal(seat.reply,undefined)
  } finally {
    if(oldHome===undefined) delete process.env.DSH_HOME
    else process.env.DSH_HOME=oldHome
    fs.rmSync(tmp,{recursive:true,force:true})
  }
})

test('completed follow-up never confirms a different draft or repeats after a lost receipt',desktop,async()=>{
  const lines=['──','❯','──','● high · /effort']
  for (const situation of ['draft','wrong echo','changed turn','lost','success']) {
    const f=fixture('claude',lines)
    f.a.state='done'
    delete f.a.agentWait
    const answer={...await f.prompt(),text:'继续',indices:[]}
    if (situation==='draft') f.screen.draft='mine'
    f.onKey=()=>{
      if(f.keys.length===1) {
        f.screen.draft=situation==='wrong echo'?'original':answer.text
        if(situation==='changed turn')f.a.stateStartedAt++
      } else {
        if (situation==='lost') throw Error('No receipt')
        f.a.state='working'
        delete f.screen.draft
      }
    }
    const reply=await f.get({answer}).catch(()=>({ok:false}))
    assert.equal(reply.ok,situation==='success')
    assert.deepEqual(f.keys,situation==='draft'?[]:
      ['success','lost'].includes(situation)?[['--text','继续'],['--enter']]:[['--text','继续']])
  }
})

test('a competing answer and invalid custom inputs never reach the terminal',desktop,async()=>{
  const f=fixture(),answer=await f.prompt()
  for (const data of [{text:'answer'},{text:'/exit',indices:[]},{text:'one\n/exit',indices:[]}]){
    assert.equal((await f.get({answer:{...answer,...data}})).ok,false)
  }
  f.a.state='working'
  assert.equal((await f.get({answer})).ok,false)
  assert.deepEqual(f.keys,[])
})

test('multiline follow-up uses a single Orca paste-and-submit gesture',desktop,async()=>{
  const f=fixture('claude',['──','❯','──','● high · /effort'])
  f.a.state='done'
  delete f.a.agentWait
  const answer={...await f.prompt(),text:'继续\n保留透明背景',indices:[]}
  f.onKey=()=>{f.a.state='working'}
  assert.equal((await f.get({answer})).ok,true)
  assert.deepEqual(f.keys,[['--text',answer.text,'--enter']])
})

test('Claude question editor rejects multiple lines before moving the cursor',desktop,async()=>{
  const f=fixture('claude',claude)
  const answer={...await f.prompt(),text:'one\ntwo',indices:[]}
  assert.equal((await f.get({answer})).ok,false)
  assert.deepEqual(f.keys,[])
})

test('scrolled Codex answers allow follow-up without moving history or replacing drafts',desktop,async()=>{
  for(const prefix of ['', 'New activity · ']){
    const footer=prefix+'enter/esc latest · ? shortcuts     ⚠ 2 warnings · f2 to view'
    const lines=['older output','› Ask Codex to do anything','GPT-5 medium · demo',footer]
    const f=fixture('codex',lines)
    f.a.state='done'
    delete f.a.agentWait
    const answer={...await f.prompt(),indices:[],text:'继续'}
    assert.deepEqual(f.keys,[])
    f.screen.draft='existing draft'
    await assert.rejects(f.get({answer}),/Screen unavailable/)
    assert.deepEqual(f.keys,[])
    delete f.screen.draft
    f.onKey=()=>{
      if(f.keys.length===1) {
        f.screen.draft=answer.text
        f.screen.tail=['latest','›','GPT-5 medium · demo','? for shortcuts']
      } else f.a.state='working'
    }
    assert.equal((await f.get({answer})).ok,true)
    assert.deepEqual(f.keys,[['--text',answer.text],['--enter']])
  }
})

test('Codex folds a wrapped title and aligns descriptions by Han display width',()=>{
  const lines=[codex[0],'  导出时请考虑文件大小，','  选择格式',
    '  › 1. 图片  保留透明',' '.repeat(13)+'背景','    2. JPG   照片',...codex.slice(-2)]
  const menu=parse('codex',frame(lines))
  assert.equal(menu.question,'导出时请考虑文件大小，选择格式')
  assert.deepEqual(menu.options,['图片 · 保留透明背景','JPG · 照片'])
})

const queue='• Queued follow-up inputs'
const collapsed=['? 请选择格式','  • 图片 PNG','  • 文档 PDF','• Working (2s • esc to interrupt)',queue,
  '  ? 1 question','    ⇧← to answer','› Ask Codex to do anything','  model · project','  ← for agents · ? for shortcuts']
const expanded=[queue,'  请选择格式','  › 1. 图片 PNG','    2. 文档 PDF','    3. Other','  enter submit   ⌃] skip   ⇧→ main prompt']
function queuedFixture(lines=collapsed) {
  const f=fixture('codex',lines)
  Object.assign(f.a,{toolName:'request_user_input_async',toolInput:'请选择格式',agentWait:{source:'title'}})
  return f
}

test('Codex queue is read-only on hover and reconciles the expanded choices before Enter',desktop,async()=>{
  const f=queuedFixture()
  const answer=await f.prompt()
  assert.deepEqual(f.keys,[])
  f.a.agentWait={source:'hook',since:47}
  f.screen.latestCursor++
  f.screen.tail=collapsed.map(s=>s.replace('2s','8s'))
  f.onKey=()=>{
    if(f.keys.length===1)f.screen.tail=expanded
    if(f.keys.length===2)f.screen.tail=expanded.map(s=>s.replace('› 1.','  1.').replace('  2.','› 2.'))
    if(f.keys.length===3)f.screen.tail=['↪ Re: 请选择格式','  文档 PDF']
  }
  assert.equal((await f.get({answer})).ok,true)
  assert.deepEqual(f.keys,[['--text','\x1b[1;2D'],['--text','\x1b[B'],['--enter']])
  assert.equal((await f.get({answer})).ok,false)
  assert.equal(f.keys.length,3)
})

test('Codex offers all choices during the live countdown and keeps the selection when it expires',desktop,async()=>{
  const timed=seconds=>collapsed.flatMap(line=>line.includes('Working (')?
    ['  • 稍后决定','    ▸ Running a command',line+' · 1 background terminal running']:
    [line.replace('1 question','1 question · '+seconds+'s')])
  const f=queuedFixture(timed(14))
  const answer=await f.prompt()
  for(const seconds of [5,1,0,null]){
    f.screen.latestCursor++
    f.screen.tail=timed(seconds).map(line=>line.replace(' · nulls',''))
    const {seats:[seat]}=await f.get({hover:answer.id})
    assert.equal(seat.prompt.token,answer.token)
    assert.deepEqual(seat.prompt.options,['图片 PNG','文档 PDF','稍后决定'])
  }
  assert.deepEqual(f.keys,[])
  for(const invalid of ['2 questions · 5s','1 question · unknown','1 question · 14s extra']){
    f.screen.tail=timed(14).map(line=>line.replace('1 question · 14s',invalid))
    assert.equal((await f.get({hover:answer.id})).seats[0].prompt,undefined)
  }
  f.screen.tail=timed(2)
  const menu=[...expanded.slice(0,4),'    3. 稍后决定','    4. Other',expanded.at(-1)]
  f.onKey=()=>{
    if(f.keys.length===1)f.screen.tail=menu
    if(f.keys.length===2)f.screen.tail=menu.map(s=>s.replace('› 1.','  1.').replace('  2.','› 2.'))
    if(f.keys.length===3)f.screen.tail=['↪ Re: 请选择格式','  文档 PDF']
  }
  assert.equal((await f.get({answer})).ok,true)
  assert.deepEqual(f.keys,[['--text','\x1b[1;2D'],['--text','\x1b[B'],['--enter']])
})

test('Codex never submits a stale transcript preview or opens a different queue',desktop,async()=>{
  for(const lines of [expanded.slice(0,-1),expanded.map(s=>s.replace('图片','其他')),expanded.map(s=>s.replace('格式','文件'))]){
    const f=queuedFixture(),answer=await f.prompt()
    f.onKey=()=>f.screen.tail=lines
    assert.equal((await f.get({answer})).ok,false)
    assert.deepEqual(f.keys,[['--text','\x1b[1;2D']])
  }
  for(const change of [f=>f.a.toolName='other',f=>f.a.toolInput='其他',f=>f.screen.draft='unsent',
    f=>f.screen.tail=collapsed.map(s=>s.replace('1 question','2 questions')),f=>f.a.stateStartedAt++]){
    const f=queuedFixture(),answer=await f.prompt()
    change(f)
    assert.equal((await f.get({answer}).catch(()=>({ok:false}))).ok,false)
    assert.deepEqual(f.keys,[])
  }
})

test('Codex hidden choices need an explicit expand click, with no answer sent',desktop,async()=>{
  const f=queuedFixture(collapsed.slice(3))
  const answer=await f.prompt()
  assert.equal((await f.get({answer})).ok,false)
  f.onKey=()=>f.screen.tail=expanded
  assert.equal((await f.get({answer:{...answer,indices:[],expand:true}})).ok,true)
  const next=await f.prompt()
  assert.notEqual(next.token,answer.token)
  assert.deepEqual(f.keys,[['--text','\x1b[1;2D']])
})
