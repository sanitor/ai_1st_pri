// Local, transient request/reply only. No terminal input, files containing prompts,
// HTTP port, or conversation history. The local OS user is the trust boundary.
const fs = require('node:fs')
const os = require('node:os')
const path = require('node:path')
const net = require('node:net')
const {randomUUID} = require('node:crypto')
const {key} = require('../../../apps/desktop/sources/shared.cjs')

function directory(create=false) {
  if (process.platform !== 'darwin') throw Error('unsupported')
  const dir = path.join(os.homedir(),'.pri-asks')
  if (create) fs.mkdirSync(dir,{recursive:true,mode:0o700})
  const stat = fs.lstatSync(dir)
  if (!stat.isDirectory() || stat.uid !== process.getuid() || (stat.mode & 0o077)) throw Error('private directory required')
  return dir
}

function question(input) {
  const valid = (s,n)=>typeof s==='string' && s.trim() && s.length<=n &&
    !/[\x00-\x1f\x7f-\x9f\u202a-\u202e\u2066-\u2069]/u.test(s)
  if (!valid(input?.question,600) || !Array.isArray(input.options) ||
      input.options.length<2 || input.options.length>8 || !input.options.every(s=>valid(s,200)) ||
      new Set(input.options.map(s=>s.trim())).size!==input.options.length ||
      (input.multiple!==undefined && typeof input.multiple!=='boolean')) throw Error('invalid question')
  return {question:input.question,options:input.options,multiple:input.multiple===true}
}

function validSelection(q,indices) {
  return Array.isArray(indices) && indices.length>0 && (q.multiple || indices.length===1) &&
    new Set(indices).size===indices.length &&
    indices.every(i=>Number.isInteger(i) && i>=0 && i<q.options.length)
}

function prefix(handle) { return key(handle).slice(0,24)+'-' }
function line(socket,receive) {
  let buffer=''
  socket.setEncoding('utf8')
  socket.setTimeout(1200,()=>socket.destroy())
  socket.on('error',()=>socket.destroy())
  socket.on('data',chunk=>{
    buffer+=chunk
    if (buffer.length>24576) return socket.destroy()
    if (!buffer.includes('\n')) return
    socket.pause()
    try { receive(JSON.parse(buffer)) } catch { socket.destroy() }
  })
}

function ask(handle,input,signal) {
  const q = {...question(input),request:randomUUID()}
  if (!handle || signal.aborted) throw Error('unavailable')
  const file = path.join(directory(true),prefix(handle)+process.pid)
  if (Buffer.byteLength(file)>102) throw Error('socket path too long')
  return new Promise((resolve,reject)=>{
    let pending=true,binding=null
    const server=net.createServer(socket=>{
      line(socket,msg=>{
        if (!pending) return socket.destroy()
        if (!/^[a-f0-9]{64}$/.test(msg?.binding) || (binding && binding!==msg.binding))
          return socket.destroy()
        if (msg.read===true) {
          binding=msg.binding
          return socket.end(JSON.stringify(q)+'\n')
        }
        if (msg?.request!==q.request || !validSelection(q,msg.indices)) return socket.destroy()
        finish(msg.indices.map(i=>q.options[i]))
        socket.end('{"accepted":true}\n')
      })
    })
    const cancel=()=>finish(null)
    const timer=setTimeout(cancel,120000)
    function finish(answer) {
      if (!pending) return
      pending=false
      clearTimeout(timer)
      signal.removeEventListener('abort',cancel)
      server.close()
      if (answer) resolve(answer)
      else reject(Error('expired or cancelled'))
    }
    signal.addEventListener('abort',cancel,{once:true})
    server.on('error',cancel)
    server.listen(file)
  })
}

function exchange(file,data,signal) {
  return new Promise(resolve=>{
    if (signal.aborted) return resolve(null)
    const socket=net.createConnection({path:file,signal})
    socket.once('connect',()=>socket.write(JSON.stringify(data)+'\n'))
    socket.once('close',()=>resolve(null))
    line(socket,result=>{ resolve(result); socket.destroy() })
  })
}

// Require exactly one live request per linked terminal. Bind its token to the
// current Orca process incarnation, even when Orca reuses a pane.
async function lookup(row,signal,answer) {
  if (!row?.handle || !row.incarnationId || !row.view.linked || row.view.state==='failed') return null
  let dir,files
  try {
    dir=directory()
    files=fs.readdirSync(dir).filter(f=>f.startsWith(prefix(row.handle)) && /^[a-f0-9]{24}-\d+$/.test(f))
  } catch { return null }
  if (!files.length || files.length>8) return null
  const binding=key(row.view.id,row.incarnationId,row.handle)
  const live=(await Promise.all(files.map(async f=>{
    const file=path.join(dir,f)
    const data=await exchange(file,{read:true,binding},signal)
    if (!data || typeof data.request!=='string') return null
    try { return {file,request:data.request,q:question(data)} } catch { return null }
  }))).filter(Boolean)
  if (live.length!==1) return null
  const {file,request,q}=live[0]
  const token=key(row.view.id,row.incarnationId,row.handle,request,q)
  if (!answer) return {...q,token}
  if (answer.id!==row.view.id || answer.token!==token || !validSelection(q,answer.indices)) return null
  const result=await exchange(file,{request,binding,indices:answer.indices},signal)
  return result?.accepted===true
}

module.exports={ask,lookup}
