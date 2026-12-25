// Run a verified ThinkRail 0.5.0 desktop host with its bundled Bun, a new
// data directory and a scripted loopback model. No discovery or daily profile.
const fs=require('node:fs'),path=require('node:path'),http=require('node:http')
const {once}=require('node:events'),assert=require('node:assert/strict')
const {spawn,execFileSync}=require('node:child_process')
const {setTimeout:delay}=require('node:timers/promises')
const {create}=require(__dirname+'/../../apps/desktop/sources/thinkrail/index.cjs')
const app=path.resolve(process.argv[2]||'/Applications/ThinkRail.app','Contents')
assert.equal(JSON.parse(fs.readFileSync(app+'/Resources/version.json')).version,'0.5.0')
const multiple=process.argv.includes('--multi')
const base=app+'/Resources/app'
const root=fs.realpathSync(fs.mkdtempSync('/tmp/pri-rail-'))
const cwd=root+'/sample'
fs.mkdirSync(cwd)
const env={HOME:root,USER:'fixture',SHELL:'/bin/sh',PATH:'/usr/bin:/bin:/opt/homebrew/bin',
 THINKRAIL_DATA_DIR:root+'/data',TMPDIR:root,PI_CODING_AGENT_DIR:root+'/pi',XDG_CONFIG_HOME:root+'/.config'}
for (const args of [['init','-q'],['-c','user.name=Fixture','-c','user.email=test@example.invalid','commit','-qm','demo','--allow-empty']])
 execFileSync('git',args,{env,cwd})
const script=root+'/start.mjs'
fs.writeFileSync(script,`
import {startDesktopHost} from ${JSON.stringify(base+'/runtime/server-runtime.ts')}
const host=await startDesktopHost(${JSON.stringify({runtimeDir:base+'/runtime',staticDir:base+'/views/web',appVersion:'0.5.0',channel:'stable',posthogProjectKey:''})})
await Bun.write(${JSON.stringify(root+'/port')},String(host.port))
process.on('SIGTERM',async()=>{await host.server.shutdown();process.exit(0)})
`)
let received=0,answered=false,followed=false
const provider=http.createServer(async(req,res)=>{
 const chunks=[]
 for await(const c of req)chunks.push(c)
 if(!chunks.length)return res.end('{}')
 const data=JSON.parse(Buffer.concat(chunks))
 const tools=data.tools?.map(t=>t.function.name)??[]
 const ask=tools.includes('ask_user_question') && received++===0
 const transcript=JSON.stringify(data.messages)
 if (received===2) answered=transcript.includes('JPG') && (!multiple || transcript.includes('PNG'))
 if (received===3) followed=transcript.includes('More')
 res.writeHead(200,{'Content-Type':'text/event-stream'})
 const chunk=(delta,finish_reason=null)=>res.write('data: '+JSON.stringify({id:'chatcmpl-test',object:'chat.completion.chunk',created:1,model:'mock',choices:[{index:0,delta,finish_reason}]})+'\n\n')
 chunk({role:'assistant'})
 const question={multiSelect:multiple,header:'Format',question:'Choose format',options:[{label:'PNG',description:'Transparent'},{label:'JPG',description:'Photo'}]}
 if(ask)chunk({tool_calls:[{index:0,id:'call_fixture',type:'function',function:{name:'ask_user_question',arguments:JSON.stringify({questions:[question]})}}]})
 else chunk({content:'Test complete'})
 chunk({},ask?'tool_calls':'stop')
 res.end('data: [DONE]\n\n')
})
async function run(){
 provider.listen(0,'127.0.0.1')
 await once(provider,'listening')
 const child=spawn(app+'/MacOS/bun',[script],{env,cwd,stdio:'ignore',detached:true})
 let ws
 try{
  for(let i=0;i<80 && !fs.existsSync(root+'/port');i++){assert.equal(child.exitCode,null);await delay(250)}
  const port=Number(fs.readFileSync(root+'/port','utf8'))
  ws=new WebSocket('ws://127.0.0.1:'+port+'/ws?protocol=147')
  let seq=0
  function next(predicate){
   return new Promise((resolve,reject)=>{
    const stop=setTimeout(()=>reject(Error('timeout')),8000)
    function receive(e){const row=JSON.parse(e.data);if(predicate(row)){ws.removeEventListener('message',receive);clearTimeout(stop);resolve(row)}}
    ws.addEventListener('message',receive)
   })
  }
  const welcome=(await next(x=>x.channel==='server.welcome')).data
  assert.ok(welcome.projects.every(p=>p.path?.startsWith(root)))
  assert.equal(welcome.appVersion,'0.5.0')
  async function rpc(method,params={}){
   const id='test-'+(++seq)
   const reply=next(x=>x.id===id)
   ws.send(JSON.stringify({method,id,params}))
   const msg=await reply
   if(!msg.ok)throw Error(method+': '+JSON.stringify(msg.error).slice(0,175))
   return msg.result
  }
  const models=[{id:'mock',contextWindow:128000,maxTokens:4096,reasoning:false,vision:false,tools:true,chatTemplateThinking:false}]
  const [endpoint]=await rpc('customEndpoints.save',{name:'Lab',models,baseUrl:'http://127.0.0.1:'+provider.address().port+'/v1',apiKey:'local-only'})
  const model=(await rpc('model.list')).find(m=>m.provider===endpoint.id && m.id==='mock')
  assert.ok(model,'no model')
  const project=await rpc('project.open',{path:cwd})
  const [space]=await rpc('workspace.list',{projectId:project.id,includeDiffStats:false})
  assert.equal(space.worktreePath,cwd)
  const session=await rpc('session.create',{workspaceId:space.id,model})
  assert.equal(session.model.provider,model.provider)
  const pending=rpc('session.prompt',{sessionId:session.sessionId,text:'Hello'}).catch(()=>null)
  const source=create({signal:AbortSignal.timeout(30000),checkVersion:v=>assert.equal(v,'0.5.0')},undefined,async()=>({port,pid:child.pid}))
  for(let i=0;i<14;i++){
   await delay(600)
   const [row]=await source.snapshot(false)
   if(!row)continue
   const [hover]=await source.snapshot(true,row.id,row.id)

   if(hover.prompt?.kind==='question'){
    assert.equal(hover.prompt.multiple,multiple)
    const answer={id:row.id,token:hover.prompt.token,indices:multiple?[0,1]:[1]}
    assert.ok((await source.answer(answer)).ok)
    assert.ok(!(await source.answer(answer)).ok)
   }else if(hover.prompt?.kind==='follow'){
    assert.equal(hover.reply,'Test complete')
    const follow={id:row.id,token:hover.prompt.token,text:'More',indices:[]}
    assert.ok((await source.answer(follow)).ok)
    for(let n=0;n<10 && !followed;n++)await delay(250)
    assert.ok(!(await source.answer(follow)).ok)
    break
   }
  }
  await pending
  assert.ok(answered && followed && received===3)
  console.log('PASS ThinkRail',multiple?'multi':'single','reply, follow-up and stale clicks')
 } finally {
  ws?.close()
  if(child.exitCode===null){
   child.kill('SIGTERM')
   await Promise.race([once(child,'exit'),delay(2000)])
   if(child.exitCode===null && !child.signalCode)process.kill(-child.pid,'SIGKILL')
  }
  provider.closeAllConnections();provider.close()
  fs.rmSync(root,{recursive:true,force:true})
 }
}
run().catch(e=>{console.error(e);process.exitCode=1})
