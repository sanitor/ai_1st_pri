const http=require('node:http')
const {readFile}=require('node:fs/promises')
const {join}=require('node:path')
const {combine,focus,snapshot}=require('../../apps/desktop/sources/orca/client.cjs')
const port=8766
const host='127.0.0.1:'+port
const origin='http://'+host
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
