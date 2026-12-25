const test=require('node:test')
const assert=require('node:assert/strict')
const fs=require('node:fs')
const path=require('node:path')
const {tmpdir}=require('node:os')
const {dispatch}=require('../sources/host.cjs')
const {artifacts}=require('../sources/artifacts.cjs')
const {sentence}=require('../sources/shared.cjs')
const {creation,composer,editor}=require('../sources/orca/interaction.cjs')
const {parse}=require('../sources/orca/menu.cjs')
const rail=require('../sources/thinkrail/index.cjs')
const t3=require('../sources/t3code/index.cjs')
const ctx=()=>({options:{folders:['project']},signal:new AbortController().signal,checkVersion(){}})
const screen=tail=>({source:'screen',status:'running',tail})
function directory(t){
  const dir=fs.realpathSync(fs.mkdtempSync(path.join(tmpdir(),'classroom-actions-')))
  t.after(()=>fs.rmSync(dir,{recursive:true,force:true}))
  return dir
}

test('short input is text, never a command, newline or terminal escape',()=>{
  for(const line of ['继续推进。','PNG','Use WEBP instead','enter']) assert.ok(sentence(line))
  for(const line of ['',' hello','--enter','!echo','/exit','a\nb','hi\x1b[B','keep; rm','@file','a'.repeat(97),'b\u202e']) assert.ok(!sentence(line))
})

test('custom response requires exact echo and the same numbered menu',()=>{
  const frame=screen(['☐ Format','Choose format','❯ 1. PNG','Image','2. JPG','Photo','3. Type something.',
    '────','4. Chat about this','Enter to select · ↑/↓ to navigate · Esc to cancel'])
  const menu=parse('claude',frame)
  const echo=screen(frame.tail.map(s=>s.replace('❯ 1.', '  1.').replace('3. Type something.','❯ 3. 透明背景')
    .replace('· Esc','· ctrl+g to edit in Vim · Esc')))
  assert.ok(editor('claude',echo,menu,'透明背景'))
  assert.ok(!editor('claude',echo,menu,'透明'))
  echo.tail[1]='Changed'
  assert.ok(!editor('claude',echo,menu,'透明背景'))
  const input=screen(['──','❯','──','● high · /effort'])
  assert.ok(composer('claude',input))
  input.draft='draft'
  assert.ok(!composer('claude',input))
})

test('creation only accepts a new, local, short plain-text file with an exact Write target',t=>{
  const root=directory(t)
  const row={root,toolName:'Write',toolInput:path.join(root,'report.txt'),view:{agent:'claude'}}
  const frame=screen(['⏺ Write(report.txt)','──','Create file','report.txt','╌╌',' 1 hello',' 2 there','╌╌',
    'Do you want to create report.txt?','❯ 1. Yes','2. Yes, allow all edits during this session (shift+tab)',
    '3. No','Esc to cancel · Tab to amend'])
  assert.equal(creation(row,frame).question,row.toolInput+'\n\nhello\nthere')
  for(const change of [{toolName:'Bash'},{toolInput:path.join(root,'other.txt')},{view:{agent:'opencode'}}])
    assert.equal(creation({...row,...change},frame),null)
  for(const tail of [frame.tail.slice(1),frame.tail.map(s=>s.replace('❯ 1.','1.')),
    frame.tail.map(s=>s.replace('2 there','3 there')),frame.tail.map(s=>s.replace('hello','…'))])
    assert.equal(creation(row,screen(tail)),null)
  fs.writeFileSync(row.toolInput,'existing')
  assert.equal(creation(row,frame),null)
})

test('only explicit local files from a finished reply can be opened, after revalidation',async t=>{
  const root=directory(t)
  const file=path.join(root,'封面 one.png')
  fs.writeFileSync(file,'image')
  fs.writeFileSync(path.join(root,'other.exe'),'app')
  fs.writeFileSync(path.join(root,'.private.txt'),'private')
  if (process.platform!=='win32') fs.symlinkSync(file,path.join(root,'link.png'))
  const a={agentType:'codex',paneKey:'t:l',state:'done',stateStartedAt:2,
    lastAssistantMessage:'[预览](封面%20one.png) `../secret.txt` `other.exe` `.private.txt` link.png https://site/a.png'}
  const input={source:'orca',summaries:true}
  const run=async cmd=>cmd==='status'?{runtime:{reachable:true,appVersion:'1.4.319'}}:
    cmd==='worktree'?{worktrees:[{worktreeId:'w',path:root,agents:[a]}]}:
      {terminals:[{worktreeId:'w',connected:true,handle:'h',tabId:'t',leafId:'l'}]}
  const get=extra=>dispatch({...input,...extra},undefined,{run})
  const {seats:[row]}=await get({})
  assert.equal(row.artifacts,undefined)
  const {seats:[hover]}=await get({hover:row.id})
  assert.deepEqual(hover.artifacts.map(x=>x.name),['封面 one.png'])
  assert.ok(!JSON.stringify(hover).includes(root))
  const artifact={id:row.id,token:hover.artifacts[0].token}
  assert.equal((await get({artifact,summaries:false})).ok,false)
  assert.deepEqual(await get({artifact}),{ok:true,file})
  fs.writeFileSync(file,'changed')
  assert.equal((await get({artifact})).ok,false)
  assert.deepEqual(artifacts({...hover,root,lastAssistantMessage:'`../secret.txt` [bad](%2e%2e/secret.txt)'}),[])
  a.state='working'
  assert.equal((await get({hover:row.id})).seats[0].artifacts,undefined)
})

test('ThinkRail binds a dialog to one session, rechecks before sending and verifies retirement',async()=>{
  const req={kind:'select',id:'one',sessionId:'s',title:'Which?',options:['PNG','JPG']}
  const state={needsInput:{kind:'dialog',interactionId:'dialog:one',request:req}}
  const writes=[]
  class Socket extends EventTarget{
    emit(data){queueMicrotask(()=>this.dispatchEvent(new MessageEvent('message',{data:JSON.stringify(data)})))}
    close(){}
    send(raw){
      const {method,id,params}=JSON.parse(raw)
      let result
      if(method==='session.stateList')result=[{workspaceId:'w',projectId:'p',sessionId:'s',state}]
      else if(method==='workspace.list')result=[{projectId:'p',id:'w',name:'work'}]
      else if(method==='session.extUiReply'){writes.push(params);state.needsInput=null;result={ok:true}}
      else if(method==='session.prompt'){writes.push(params);result={ok:true}}
      else throw Error(method)
      this.emit({id,ok:true,result})
    }
  }
  const source=rail.create(ctx(),()=>{
    const socket=new Socket()
    socket.emit({channel:'server.welcome',data:{appVersion:'0.5.0',projects:[{id:'p',name:'project'}]}})
    return socket
  },async()=>({pid:1,port:2}))
  const [{id}]=await source.snapshot(false)
  const [{prompt}]=await source.snapshot(true,id)
  const answer={id,token:prompt.token,indices:[1]}
  req.title='Changed'
  assert.equal((await source.answer(answer)).ok,false)
  req.title='Which?'
  assert.ok((await source.answer(answer)).ok)
  assert.equal((await source.answer(answer)).ok,false)
  assert.deepEqual(writes,[{response:{id:'one',value:'JPG'}}])
  Object.assign(state,{execution:'idle',completion:{completionId:'done',outcome:'succeeded'},queuedCount:0,backgroundWork:false})
  const [follow]=await source.snapshot(true,id)
  assert.ok((await source.answer({id,token:follow.prompt.token,text:'继续\n第二行',indices:[]})).ok)
  assert.deepEqual(writes[1],{sessionId:'s',text:'继续\n第二行'})
})

test('T3 binds follow-ups to the last completed run, writes via stdin and refuses pending questions',async()=>{
  const thread={status:'completed',threadId:'s',projectId:'p',link:'t3-thread://v2/env/s',pendingRequestCount:0,latestRunId:'r'}
  const sends=[]
  const source=t3.create(ctx(),async (args,text)=>{
    if(args[0]==='--version')return '0.1.17'
    if(args[1]==='list')return JSON.stringify([thread])
    if(args[1]==='show')return JSON.stringify({thread,messages:[{role:'assistant',runId:thread.latestRunId,text:'done'}]})
    sends.push([args,text])
    return JSON.stringify({delivery:'queued',threadId:'s'})
  })
  const [{id}]=await source.snapshot(false)
  const [{prompt}]=await source.snapshot(true,id)
  const answer={id,token:prompt.token,text:'请继续\n是的',indices:[]}
  thread.pendingRequestCount=1
  assert.equal((await source.answer(answer)).ok,false)
  thread.pendingRequestCount=0
  thread.latestRunId='other'
  assert.equal((await source.answer(answer)).ok,false)
  thread.latestRunId='r'
  assert.ok((await source.answer(answer)).ok)
  assert.deepEqual(sends,[[['thread','send','s','-','--json'],'请继续\n是的']])
})

test('ThinkRail structured question uses the exact tool ID, original labels and one live call',()=>{
  const {question}=require('../sources/thinkrail/question.cjs')
  const item={question:'Choose',options:[{label:'PNG',description:'Transparent'},{label:'JPG'}]}
  const part={type:'toolCall',id:'abc',name:'ask_user_question',arguments:{questions:[item]}}
  const messages=[{role:'assistant',content:[part]},{role:'toolResult',toolCallId:'abc',details:{kind:'ack'}}]
  const wait={kind:'tool-response',interactionId:'tool:abc',toolCallId:'abc'}
  const load=()=>question(messages,wait,[1,2],'seat')
  const single=load()
  assert.equal(single.prompt.options[0],'PNG · Transparent')
  assert.equal(single.response({indices:[0]}).answers[0].answer,'PNG')
  assert.equal(single.response({indices:[],text:'WEBP'}).answers[0].kind,'custom')
  assert.equal(single.response({indices:[0,1]}),null)
  item.multiSelect=true
  const multi=load()
  assert.notEqual(single.prompt.token,multi.prompt.token)
  assert.deepEqual(multi.response({indices:[0,1]}).answers[0].selected,['PNG','JPG'])
  assert.equal(multi.response({indices:[0,0]}),null)
  item.previewFile='content.txt'
  assert.equal(load(),null)
  delete item.previewFile
  assert.equal(question([...messages,{role:'user'}],wait,[],'seat'),null)
  assert.equal(question(messages,{...wait,toolCallId:'other'},[],'seat'),null)
  part.name='permission_request'
  assert.equal(load(),null)
})

test('Windows-style worktree names cannot redirect an artifact to another volume',()=>{
  for(const root of ['\\\\host\\share','//host/share','relative','/']){
    assert.deepEqual(artifacts({mode:'idle',linked:true,root,lastAssistantMessage:'report.txt'}),[])
  }
})

test('Markdown images expose a host, revalidate before opening, and never auto-fetch',async t=>{
  const root=directory(t)
  fs.writeFileSync(path.join(root,'封面.png'),'image')
  const url='https://images.example.org/export?id=123'
  const a={paneKey:'t:l',agentType:'codex',state:'working',
    lastAssistantMessage:'![封面](封面.png) ![效果]('+url+') ![拒绝](file:///tmp/a.png) ![凭据](https://u:p@example.org/x.png)'}
  const run=async cmd=>cmd==='status'?{runtime:{reachable:true,appVersion:'1.4.319'}}:
    cmd==='worktree'?{worktrees:[{worktreeId:'w',path:root,agents:[a]}]}:
      {terminals:[{worktreeId:'w',connected:true,handle:'h',tabId:'t',leafId:'l'}]}
  const get=extra=>dispatch({source:'orca',summaries:true,...extra},undefined,{run})
  const {seats:[{id}]}=await get({})
  const {seats:[row]}=await get({hover:id})
  assert.equal(row.artifacts.length,2)
  assert.equal(row.artifacts[0].name,'封面.png')
  assert.equal(row.artifacts[1].external,true)
  assert.equal(row.artifacts[1].name,'images.example.org · export')
  assert(!JSON.stringify(row).includes('?id=123'))
  const artifact={id,token:row.artifacts[1].token}
  assert.deepEqual(await get({artifact}),{ok:true,imageUrl:url})
  a.lastAssistantMessage='changed'
  assert.equal((await get({artifact})).ok,false)
})

test('multiline replies validate every line and the total length',()=>{
  assert.ok(sentence('继续\n\n  保留透明背景',true))
  for(const text of ['one\r\ntwo','one\n /exit','one\n!run','one\n\tmore','one\n\x1b[B','one\n'+'a'.repeat(93)])
    assert.ok(!sentence(text,true))
})
