const test = require('node:test')
const assert = require('node:assert/strict')
const {plugin,dispatch,versionWarning} = require('../sources/host.cjs')
const t3 = require('../sources/t3code/index.cjs')
const rail = require('../sources/thinkrail/index.cjs')

function context(id,folders=[]) {
  const {spec} = plugin(id)
  return {spec,options:{folders},signal:new AbortController().signal,
    checkVersion:version=>versionWarning(version,spec.version)}
}

test('catalog only, version gates, no implicit folder or fallback',async()=>{
  for (const {id} of require('../sources/catalog.json')) {
    const {create,spec} = plugin(id)
    assert.ok(Array.isArray(spec.actions))
    assert.deepEqual([...new Set(spec.actions)],spec.actions)
    assert.ok(spec.actions.every(kind=>['question','expand','queued','queue','follow','input','create'].includes(kind)))
    const adapter = create(context(id))
    assert.equal(typeof adapter.snapshot,'function')
    assert.equal(typeof adapter.focus,'function')
    assert.equal(typeof adapter.answer==='function',spec.actions.length>0)
  }
  assert.throws(()=>plugin('../orca'),/unknownSource/)
  assert.equal(versionWarning('v1.4.314','1.4.232'),'')
  assert.equal(versionWarning('1.5.0','1.4.232'),'1.5.0')
  for (const version of ['2.0.0',null,'other']) assert.throws(()=>versionWarning(version,'1.4.232'),/version/)
  await assert.rejects(dispatch({source:'t3code'}),/folders/)
})

test('T3 exposes a local completion key only for identified finished runs, even with excerpts disabled',async()=>{
  const row={projectId:'p',threadId:'s',status:'completed',latestRunId:'first'}
  const adapter=t3.create(context('t3code',['folder']),async args=>args[0]==='--version'?'0.1.17':JSON.stringify([row]))
  const snapshot=async()=> (await adapter.snapshot(false))[0]
  const first=await snapshot()
  assert.match(first.completionKey,/^[0-9a-f]{64}$/)
  assert.equal(first.mode,'idle')
  row.latestRunId='second'
  assert.notEqual((await snapshot()).completionKey,first.completionKey)
  row.waitingForInput=true
  assert.equal((await snapshot()).completionKey,undefined)
  row.waitingForInput=false
  row.latestRunId=null
  assert.equal((await snapshot()).completionKey,undefined)
})

test('T3 lists unique folders, excludes children, revalidates changed links and fails atomically',async()=>{
  const row = {projectId:'p',threadId:'s',title:'private',status:'running',link:'t3-thread://v2/env/s'}
  const calls = []
  const adapter = t3.create(context('t3code',['a & b','a & b','c']),async args=>{
    calls.push(args)
    if (args[0]==='--version') return 't3 0.1.16\n'
    return JSON.stringify([row,{settled:true},{relationshipToParent:'subagent'},
      ...['completed','waiting','failed','idle'].map((status,i)=>({...row,status,threadId:'id'+i,waitingForInput:i===3}))])
  })
  const seats = await adapter.snapshot(false)
  assert.deepEqual(calls,[['--version'],...['a & b','c'].map(dir=>['thread','list','--project',dir,'--json'])])
  assert.deepEqual(seats.map(s=>s.mode),['write','idle','write','error','wait'])
  assert.equal(seats[0].summary,undefined)
  assert.equal(seats[1].canFocus,false)
  assert.equal((await adapter.snapshot(true))[0].summary,'private')
  const {id,revision} = seats[0]
  assert.deepEqual(await adapter.focus(id,revision),{ok:true,url:'t3code://threads/env/s'})
  row.link = 't3-thread://v2/other/s'
  assert.equal((await adapter.focus(id,revision)).ok,false)
  row.status = 'unexpected'
  await assert.rejects(adapter.snapshot(false))
  const partial = t3.create(context('t3code',['a','b']),async args=>{
    if (args[0]==='--version') return '0.1.16'
    if (args[3]==='b') throw Error('unavailable')
    return '[]'
  })
  await assert.rejects(partial.snapshot(false),/unavailable/)
})

test('T3 permits exact thread routes and opens the desktop without consulting a browser server',()=>{
  const base = 'https://app.t3.codes/threads/'
  for (const link of ['file:///s','t3-thread://v2/e/other',base+'e/s?',base+'e/s#',
    base+'%2E%2E/s',base+'e%2ff/s',base+'%5c/s',base+'%00/s',base+'e/%',base.replace('codes','codes:443')+'e/s'])
    assert.equal(t3.threadLink(link,'s'),undefined)
  assert.equal(t3.desktopLink(t3.threadLink(base+'env/s','s')),'t3code://threads/env/s')
  const actual = t3.threadLink(base+'env/thread%3Aproject%3Aid','thread:project:id')
  assert.equal(t3.desktopLink(actual),'t3code://threads/env/thread%3Aproject%3Aid')
})

test('ThinkRail RPC, filters, unread, target verification, cleanup and cancellation',async()=>{
  const states = [{needsInput:{},execution:'running'},{backgroundWork:true},{completion:{outcome:'failed'}},
    {completion:{outcome:'success'},completionUnread:true},{completion:{outcome:'success'}}]
  const rows = states.map((state,i)=>({projectId:'p',workspaceId:'w',sessionId:'s'+i,state,firstPrompt:'private'}))
  rows.push({...rows[0],projectId:'closed'},{...rows[0],workspaceId:'deleted'})
  let closed = 0
  class Socket extends EventTarget {
    emit(data) { queueMicrotask(()=>this.dispatchEvent(new MessageEvent('message',{data:JSON.stringify(data)}))) }
    send(json) {
      const {id,method,params} = JSON.parse(json)
      const ws = method==='workspace.list'
      assert.deepEqual(params,ws?{projectId:'p',includeDiffStats:false}:{})
      this.emit({id:'unrelated'})
      this.emit({id,ok:true,result:ws?[{projectId:'p',id:'w',name:'work'},
        {projectId:'p',id:'deleted',deletionPending:true}]:rows})
    }
    close(){ closed++ }
  }
  const locate = async()=>({pid:15,port:49676})
  const adapter = rail.create(context('thinkrail'),url=>{
    assert.equal(url,'ws://127.0.0.1:49676/ws?protocol=147')
    const socket = new Socket()
    socket.emit({channel:'server.welcome',data:{appVersion:'0.5.0',projects:[{id:'p',name:'Project'},{closed:true}]}})
    return socket
  },locate,async (endpoint,row)=>{
    assert.equal(endpoint.pid,15)
    return {ok:true,target:row.target.path}
  })
  const seats = await adapter.snapshot(false)
  assert.deepEqual(seats.map(s=>s.mode),['wait','write','error','done','idle'])
  assert.equal(seats[0].summary,undefined)
  assert.equal((await adapter.snapshot(true))[0].summary,'private')
  const {id,revision} = seats[0]
  assert.equal((await adapter.focus(id,revision)).target,'#/v1/projects/p/workspaces/w/chats/s0')
  rows.shift()
  assert.equal((await adapter.focus(id,revision)).ok,false)
  const controller = new AbortController()
  const pending = rail.create({...context('thinkrail'),signal:controller.signal},()=>new Socket(),locate).snapshot(false)
  await Promise.resolve()
  controller.abort()
  await assert.rejects(pending)
  assert.equal(closed,5)
})

test('local Codex reads only user threads, tracks turns and rejects stale clicks',async t=>{
  const {DatabaseSync} = require('node:sqlite')
  const {mkdtempSync,rmSync} = require('node:fs')
  const {join} = require('node:path')
  const home = mkdtempSync(join(require('node:os').tmpdir(),'classroom-codex-'))
  const adapter = require('../sources/codex/index.cjs')
  const source = adapter.create(context('codex'),home,async()=>false)
  await assert.rejects(source.snapshot(false),/noIndex/)
  const state = new DatabaseSync(join(home,'state_5.sqlite'))
  const history = new DatabaseSync(join(home,'thread_history_1.sqlite'))
  t.after(()=>{state.close();history.close();rmSync(home,{recursive:true,force:true})})
  state.exec(`CREATE TABLE threads(id TEXT PRIMARY KEY, cwd TEXT, title TEXT, source TEXT, archived INTEGER, updated_at INTEGER, thread_source TEXT, attached_thread_parent_id TEXT, agent_role TEXT);
    CREATE TABLE thread_read_receipts(thread_id TEXT PRIMARY KEY, first_unread_turn TEXT)`)
  history.exec('CREATE TABLE thread_turns(thread_id TEXT, rollout_ordinal INTEGER, status TEXT)')
  const id = i=>'12345678-1234-4567-89ab-00000000000'+i
  const insert = state.prepare("INSERT INTO threads VALUES (?,?,?,'vscode',?,?,?,NULL,NULL)")
  for (let i=0; i<9; i++) insert.run(id(i),i===2?'other':'project',i===8?'':'private',i===6?1:0,9-i,i===7?'subagent':'user')
  const turn = history.prepare('INSERT INTO thread_turns VALUES (?,?,?)')
  for (const [i,status] of ['inProgress','completed','completed','failed','interrupted'].entries()) turn.run(id(i),1,status)
  state.prepare('INSERT INTO thread_read_receipts VALUES (?,?)').run(id(1),'turn')
  const seats = await source.snapshot(false)
  assert.deepEqual(seats.map(s=>s.mode),['write','done','idle','error','error','idle'])
  assert.equal(seats[0].projectId,seats[1].projectId)
  assert.notEqual(seats[0].projectId,seats[2].projectId)
  assert.ok(seats.every(s=>!s.summary))
  assert.match(seats[1].eventId,/^[a-f0-9]{64}$/)
  turn.run(id(1),2,'completed')
  assert.notEqual((await source.snapshot(false))[1].eventId,seats[1].eventId)
  assert.equal((await source.snapshot(true))[0].summary,'private')
  history.exec(`ALTER TABLE thread_turns ADD COLUMN turn_id TEXT;
    ALTER TABLE thread_turns ADD COLUMN final_agent_item_id TEXT;
    CREATE TABLE thread_items(thread_id TEXT, turn_id TEXT, item_id TEXT, item_type TEXT, item_json TEXT)`)
  history.prepare("UPDATE thread_turns SET turn_id='one',final_agent_item_id='end' WHERE thread_id=?").run(id(0))
  const item=history.prepare("INSERT INTO thread_items VALUES (?,'one',?,?,?)")
  item.run(id(0),'end','agentMessage','{"text":"Latest **answer**"}')
  item.run(id(1),'end','agentMessage','{"text":"Different thread"}')
  item.run(id(0),'other','tool','{"text":"Tool data"}')
  assert.ok((await source.snapshot(true)).every(s=>!s.reply && !s.lastAssistantMessage))
  const detail=await source.snapshot(true,null,seats[0].id)
  assert.equal(detail[0].reply,'Latest answer')
  assert.equal(detail[0].summary,undefined)
  assert.equal(detail[0].lastAssistantMessage,'Latest **answer**')
  assert.equal(detail[1].reply,undefined)
  assert.equal((await source.snapshot(true,null,seats[1].id))[0].reply,undefined)
  assert.equal((await source.snapshot(false,null,seats[0].id))[0].reply,undefined)
  const row = seats[0]
  const focus = plugin=>plugin.focus(row.id,row.revision)
  assert.deepEqual(await focus(source),{ok:true,clipboardText:'codex resume '+id(0)})
  assert.equal((await focus(adapter.create(context('codex'),home,async()=>true))).url,'codex://threads/'+id(0))
  assert.equal((await source.focus(row.id,'stale')).ok,false)
  history.prepare('INSERT INTO thread_turns(thread_id,rollout_ordinal,status) VALUES (?,?,?)').run(id(0),2,'completed')
  assert.equal((await source.snapshot(false))[0].mode,'idle')
  state.prepare('UPDATE threads SET archived=1 WHERE id=?').run(id(0))
  assert.equal((await focus(source)).ok,false)
})

test('ThinkRail uses only a verified desktop listener and rediscovers it after restart',async t=>{
  const {discover,parseStarts} = require('../sources/thinkrail/desktop.cjs')
  const {mkdtempSync,rmSync,writeFileSync} = require('node:fs')
  const {join} = require('node:path')
  const dir = mkdtempSync(join(require('node:os').tmpdir(),'rail-desktop-'))
  t.after(()=>rmSync(dir,{recursive:true,force:true}))
  const log = (pid,port)=>[
    {scope:'log',msg:'logging initialized (thinkrail 0.5.0, pid '+pid+', level info)'},
    {scope:'host',msg:'listening on port '+port}
  ].map(x=>JSON.stringify(x)).join('\n')
  assert.deepEqual(parseStarts('bad\n'+log(1,65536)),[])
  const {signal} = context('thinkrail')
  const verify = async(action,{pid})=>{
    assert.equal(action,'verify')
    if (pid!==15) throw Error('not desktop')
  }
  const file = join(dir,'thinkrail.2026-12-20.1.jsonl')
  writeFileSync(file,log(10,24242))
  await assert.rejects(discover(signal,dir,verify),/desktopMissing/)
  writeFileSync(file,log(15,49313)+'\n'+log(10,24242))
  assert.deepEqual(await discover(signal,dir,verify),{pid:15,port:49313})
  writeFileSync(file,log(15,49676))
  assert.deepEqual(await discover(signal,dir,verify),{pid:15,port:49676})
})

test('ThinkRail confirms the full desktop route and refuses ambiguous destinations',async()=>{
  const {navigate} = require('../sources/thinkrail/desktop.cjs')
  const {signal} = context('thinkrail')
  const target = {path:'#/v1/projects/p/workspaces/w/chats/id',title:'test',projects:['demo','demo'],branch:'main'}
  const row = {projectName:'demo',workspace:'Default',target}
  let current = '#/v1'
  const actions = []
  const run = async action=>{
    actions.push(action)
    if (action==='workspace') current = '#/v1/projects/p/workspaces/w/chats/other'
    if (action==='tab') current = target.path
  }
  const focus = ()=>navigate({},row,signal,run,()=>current)
  assert.equal((await focus()).windowOnly,true)
  assert.deepEqual(actions,['show'])
  target.projects.pop()
  assert.equal((await focus()).windowOnly,false)
  assert.deepEqual(actions,['show','show','workspace','tab'])
  await focus()
  assert.equal(actions.at(-1),'show')
})

test('Finder resolves app bundles with spaces and ignores relative CLI paths',{skip:process.platform!=='darwin'},()=>{
  const mac = require('../sources/macos.cjs')
  const home = '/Users/Example User'
  const env = {PATH:'.:relative:/usr/bin'}
  const cli = home+'/Applications/Orca.app/Contents/Resources/bin/orca'
  assert.equal(mac.orcaCli(env,home,file=>file===cli),cli)
  assert.throws(()=>mac.orcaCli(env,home,file=>!file.startsWith('/')),{code:'ORCA_CLI_MISSING'})
  const bundle = home+'/Applications/T3 Code (Beta).app/Contents'
  const resolved = mac.t3Bundle(env,home,file=>file.startsWith(bundle+'/'))
  assert.equal(resolved.file,bundle+'/MacOS/T3 Code (Beta)')
  assert.deepEqual(resolved.args,[bundle+'/Resources/app.asar/apps/server/dist/bin.mjs'])
  assert.equal(resolved.env.ELECTRON_RUN_AS_NODE,'1')
  assert.equal(env.ELECTRON_RUN_AS_NODE,undefined)
  assert.equal(mac.t3Bundle(env,home,file=>file===resolved.file),undefined)
})

test('macOS verifies the exact IPv4 loopback listener and PID',{skip:process.platform!=='darwin'},async t=>{
  const {verifyPort} = require('../sources/macos.cjs')
  const server = require('node:net').createServer()
  t.after(()=>server.close())
  server.listen(0,'127.0.0.1')
  await require('node:events').once(server,'listening')
  const {port} = server.address()
  await verifyPort(process.pid,port)
  await assert.rejects(verifyPort(process.ppid,port))
})

test('installation hints require real files and resolve custom Windows paths',()=>{
  const {locate} = require('../sources/install.cjs')
  const win = require('node:path').win32
  const root = 'D:\\测试 Apps'
  const app = win.join(root,'Orca.exe')
  const cli = win.join(root,'resources/bin/orca.exe')
  const t3exe = win.join(root,'T3 Code (Beta).exe')
  const bun = win.join(root,'stable/app/bin/bun.exe')
  const files = new Set([app,cli,t3exe,bun,win.join(root,'resources/server.asar')])
  const find = (id,...paths)=>locate(id,{paths},'win32',{},root,p=>files.has(p))
  assert.deepEqual(find('orca','C:\\gone\\Orca.exe',app),{desktop:app,runtime:cli})
  assert.deepEqual(find('t3code',t3exe),{desktop:t3exe,runtime:t3exe})
  assert.deepEqual(find('thinkrail',bun),{desktop:win.join(root,'stable'),runtime:bun})
  assert.deepEqual(find('codex',app,'Codex.exe'),{desktop:'',runtime:''})
  files.delete(cli)
  assert.deepEqual(find('orca',app),{desktop:app,runtime:''})
  files.delete(app)
  assert.deepEqual(find('orca',app),{desktop:'',runtime:''})
})

test('macOS finds moved bundles, user apps, and missing bundled runtimes',()=>{
  const {locate} = require('../sources/install.cjs')
  const app = '/Other Apps/T3 Code.app'
  const server = app+'/Contents/MacOS/T3 Code'
  const rail = '/Applications/ThinkRail.app'
  const chat = '/Users/test/Applications/ChatGPT.app'
  const files = new Set([server,app+'/Contents/Resources/app.asar',rail+'/Contents/Info.plist',chat+'/Contents/MacOS/ChatGPT'])
  const find = (id,...paths)=>locate(id,{paths},'darwin',{},'/Users/test',p=>files.has(p))
  assert.deepEqual(find('t3code',app),{desktop:app,runtime:server})
  assert.equal(find('codex').desktop,chat)
  assert.deepEqual(find('thinkrail'),{desktop:rail,runtime:''})
  files.add(rail+'/Contents/MacOS/bun')
  assert.equal(find('thinkrail').runtime,rail+'/Contents/MacOS/bun')
})

test('Linux locates apps, ignores the GNOME screen reader, and resolves bundles',()=>{
  const linux = require('../sources/linux.cjs')
  const {locate} = require('../sources/install.cjs')
  const home = '/home/tester'
  const shim = home+'/.config/orca/linux-orca-cli-shim/orca'
  const optCli = '/opt/Orca/resources/bin/orca-ide'
  const optApp = '/opt/Orca/orca-ide'
  const t3App = '/opt/t3code/t3code'
  const t3Asar = '/opt/t3code/resources/server.asar'
  const railBun = home+'/.local/share/ai.thinkrail.app/stable/app/bin/bun'
  const screenReader = '#!/usr/bin/python3\n# Orca\n# Copyright 2010-2012 The Orca Team\n'
  assert.equal(linux.isScreenReader('/usr/bin/orca',()=>''),true)
  assert.equal(linux.isScreenReader('/custom/orca',()=>screenReader),true)
  assert.equal(linux.isScreenReader(shim,()=>'#!/usr/bin/env bash\nexec /opt/Orca/resources/bin/orca-ide "$@"\n'),false)
  const files = new Set(['/usr/bin/orca',optApp,optCli,t3App,t3Asar,railBun])
  assert.equal(linux.orcaCli({PATH:'/usr/bin'},home,p=>files.has(p),()=>''),optCli)
  files.add(shim)
  assert.equal(linux.orcaCli({PATH:'/usr/bin'},home,p=>files.has(p),()=>''),shim)
  files.delete(shim); files.delete(optCli)
  assert.throws(()=>linux.orcaCli({PATH:'/usr/bin'},home,p=>files.has(p),()=>screenReader),{code:'ORCA_CLI_MISSING'})
  const bundle = linux.t3Bundle({},home,p=>files.has(p))
  assert.equal(bundle.file,t3App)
  assert.deepEqual(bundle.args,[t3Asar+'/apps/server/dist/bin.mjs'])
  assert.equal(bundle.env.ELECTRON_RUN_AS_NODE,'1')
  const find = (id,...paths)=>locate(id,{paths},'linux',{},home,p=>files.has(p))
  files.add(optCli)
  assert.deepEqual(find('orca','/usr/bin/orca',optApp),{desktop:optApp,runtime:optCli})
  assert.deepEqual(find('t3code',t3App),{desktop:t3App,runtime:t3App})
  assert.deepEqual(find('thinkrail'),{desktop:home+'/.local/share/ai.thinkrail.app/stable',runtime:railBun})
  const parsed = linux.parseDesktopFile('[Desktop Entry]\nName=Orca\nExec=env FOO=1 "/opt/Orca/orca-ide" %U\nStartupWMClass=orca-ide\nMimeType=x-scheme-handler/orca;\n')
  assert.equal(parsed.execPath,'/opt/Orca/orca-ide')
  assert.equal(parsed.wmClass,'orca-ide')
  assert.deepEqual(parsed.mimeTypes,['x-scheme-handler/orca'])
  assert.deepEqual([...linux.parseClientList('_NET_CLIENT_LIST(WINDOW): window id # 0x3200004, 0x3400001')],['52428804','54525953'])
})

test('Linux verifies the exact IPv4 loopback listener and PID via /proc',{skip:process.platform!=='linux'},async t=>{
  const {verifyPort} = require('../sources/linux.cjs')
  const server = require('node:net').createServer()
  t.after(()=>server.close())
  server.listen(0,'127.0.0.1')
  await require('node:events').once(server,'listening')
  const {port} = server.address()
  verifyPort(process.pid,port)
  assert.throws(()=>verifyPort(process.ppid,port),/Invalid desktop listener/)
})

test('host preserves install details when a source needs configuration',async()=>{
  const {handle} = require('../sources/host.cjs')
  const result = await handle({source:'t3code',folders:[],lookup:{paths:[]}})
  assert.equal(result.reason,'folders')
  assert.deepEqual(result.installation.lookup,{paths:[]})
  assert.ok(!Object.hasOwn(result,'options'))
  for(const spec of require('../sources/catalog.json')) assert.equal(new URL(spec.download).protocol,'https:')
})
