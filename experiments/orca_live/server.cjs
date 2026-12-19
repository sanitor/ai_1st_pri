const http=require('node:http')
const {readFile}=require('node:fs/promises')
const {join}=require('node:path')
const {execFile}=require('node:child_process')
const {createHash}=require('node:crypto')
const exec=require('node:util').promisify(execFile)
const port=8766
const host='127.0.0.1:'+port
const origin='http://'+host
async function orca(...args){
  const {stdout}=await exec('orca',[...args,'--json'],{windowsHide:true,timeout:10000,maxBuffer:16*1024*1024})
  const data=JSON.parse(stdout)
  if(!data.ok||!data.result)throw Error('Orca unavailable')
  return data.result
}
function state(a){
  if(a.interrupted)return 'failed'
  switch(a.state){
    case 'blocked':case 'waiting':return 'waiting_user'
    case 'working':return 'working'
    case 'done':return 'completed'
    default:return 'idle'
  }
}
function combine(worktrees,terminals,describe){
  const rows=new Map()
  for(const w of worktrees){
    if(w.isArchived)continue
    for(const a of w.agents){
      if(!w.worktreeId||!a.paneKey)continue
      const id=createHash('sha256').update(JSON.stringify([w.worktreeId,a.paneKey])).digest('hex')
      const matches=terminals.filter(t=>t.connected===true&&t.orphaned!==true&&t.tabId&&t.leafId&&t.worktreeId===w.worktreeId&&
        t.tabId+':'+t.leafId===a.paneKey)
      const handle=!rows.has(id)&&matches.length===1&&typeof matches[0].handle==='string'?matches[0].handle:null
      const status=state(a)
      const repo=typeof w.repo==='string'?w.repo.split(/[\\/]/).pop():''
      const view={id,agent:a.agentType||'agent',workspace:[repo,w.displayName].filter(Boolean).join(' · ')||'未命名工作区',
        state:status,linked:!!handle,attention:status==='waiting_user'||status==='failed'||
        (status==='completed'&&!!w.unread)}
      const key=w.repoId?['repoId',w.repoId]:w.repo?['repo',w.repo]:['worktree',w.worktreeId]
      const projectId=createHash('sha256').update(JSON.stringify(key)).digest('hex')
      const row={view,handle,worktreeId:w.worktreeId,projectId,projectName:repo||w.displayName||'未命名项目'}
      // Excerpts stay outside the HTTP view and are opt-in for the desktop bridge.
      if(describe&&handle)row.summary=describe(a)
      rows.set(id,row)
    }
  }
  return rows
}
async function snapshot(run=orca,describe){
  const [w,t]=await Promise.all([run('worktree','ps'),run('terminal','list')])
  return combine(w.worktrees,t.terminals,describe)
}
async function focus(id,load=snapshot,run=orca){
  for(let attempt=0;attempt<2;attempt++){
    const row=(await load()).get(id)
    if(!row?.handle)return false
    try{
      const receipt=await run('terminal','switch','--terminal',row.handle)
      const target=Object.hasOwn(receipt,'focus')?receipt.focus:receipt
      if(target?.navigated===true&&
        (!Object.hasOwn(target,'handle')||target.handle===row.handle)&&
        (!Object.hasOwn(target,'worktreeId')||target.worktreeId===row.worktreeId))return true
    }catch{ /* Resolve the pane again after a stale handle. */ }
  }
  return false
}
const assets=new Map(['doll/render.js','doll/rig.js','doll/parts.png','doll/hands.png',
  'heads/head.js','heads/views.png','heads/daydream.png','heads/reading.png'].map(file=>['/'+file,'../m0/'+file]))
assets.set('/','index.html')
assets.set('/live.js','live.js')
assets.set('/live.css','live.css')
const mime={js:'text/javascript',html:'text/html',css:'text/css',png:'image/png'}
let pending
const server=http.createServer(async(req,res)=>{
  const send=(code,body='',type='application/json')=>{
    res.writeHead(code,{'Content-Type':type+'; charset=utf-8','Cache-Control':'no-store',
      'Content-Security-Policy':"default-src 'self'; frame-ancestors 'none'; base-uri 'none'",
      'Cross-Origin-Resource-Policy':'same-origin','X-Content-Type-Options':'nosniff'})
    res.end(body)
  }
  if(req.headers.host!==host||(req.headers.origin&&req.headers.origin!==origin))return send(403)
  try{
    if(req.method==='GET'&&assets.has(req.url)){
      const file=assets.get(req.url)
      return send(200,await readFile(join(__dirname,file)),mime[file.split('.').pop()])
    }
    if(req.headers['x-classroom']!=='1')return send(403)
    if(req.method==='GET'&&req.url==='/sessions'){
      pending??=snapshot().finally(()=>{pending=null})
      const rows=await pending
      return send(200,JSON.stringify(Array.from(rows.values(),row=>row.view)))
    }
    const match=req.url.match(/^\/focus\/([a-f0-9]{64})$/)
    if(req.method==='POST'&&req.headers.origin===origin&&match){
      const ok=await focus(match[1])
      return send(ok?200:409,JSON.stringify({ok}))
    }
    send(404)
  }catch{send(503,'{"error":"unavailable"}')}
})
if(require.main===module)server.listen(port,'127.0.0.1',()=>console.log(origin))
module.exports={combine,focus,snapshot,server}
