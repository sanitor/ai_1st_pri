// Optional stdio MCP server for explicit, non-approval questions in Orca.
const {ask}=require('./questions.cjs')
const input=require('node:readline').createInterface({input:process.stdin})
const tool={
  name:'ask_student',
  description:'Ask the user a short preference question in AI 一小. Never request secrets, permissions, approvals or authorization. On timeout use the original chat.',
  inputSchema:{type:'object',additionalProperties:false,required:['question','options'],properties:{
    question:{type:'string',minLength:1,maxLength:600},
    options:{type:'array',minItems:2,maxItems:8,uniqueItems:true,items:{type:'string',minLength:1,maxLength:200}},
    multiple:{type:'boolean',default:false}
  }}
}
let active
input.on('close',()=>active?.controller.abort())
for (const signal of ['SIGINT','SIGTERM','SIGHUP']) process.once(signal,()=>{
  active?.controller.abort()
  input.close()
  process.stdin.destroy()
})
input.on('line',async line=>{
  let msg
  try { msg=JSON.parse(line) } catch { return }
  if (msg?.method==='notifications/cancelled' && active && msg.params?.requestId===active.id)
    return active.controller.abort()
  if (!msg || !Object.hasOwn(msg,'id')) return
  const send=data=>process.stdout.write(JSON.stringify({jsonrpc:'2.0',id:msg.id,...data})+'\n')
  const result=value=>send({result:value})
  if (msg.method==='initialize') return result({protocolVersion:msg.params?.protocolVersion,
    capabilities:{tools:{}},serverInfo:{name:'ai-1st-pri',version:'1.0.0'}})
  if (msg.method==='ping') return result({})
  if (msg.method==='tools/list') return result({tools:[tool]})
  if (msg.method!=='tools/call' || msg.params?.name!==tool.name)
    return send({error:{code:-32601,message:'Unknown method'}})
  const fail=()=>result({isError:true,content:[{type:'text',text:'Unavailable or cancelled. Ask in the original chat.'}]})
  if (active) return fail()
  const controller=new AbortController()
  active={id:msg.id,controller}
  try {
    const answers=await ask(process.env.ORCA_TERMINAL_HANDLE,msg.params.arguments,controller.signal)
    result({content:[{type:'text',text:JSON.stringify({answers})}]})
  } catch {
    if (!controller.signal.aborted) fail()
  } finally { active=null }
})
