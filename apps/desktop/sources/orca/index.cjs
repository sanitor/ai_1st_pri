// One request per child process. No HTTP listener or handles. Excerpts require explicit opt-in.
const {snapshot,focus,verifySelection,execute,executeWith}=require('./client.cjs')

function seat({projectId,projectName,view:{id,workspace,agent,state,attention,linked}}){
  const mode=!linked?'wait':state==='failed'?'error':state==='working'?'write':
    state==='waiting_user'?'wait':state==='completed'&&attention?'done':'idle'
  return {id,workspace,agent,mode,linked,projectId,projectName,attention:linked&&attention}
}

async function revealOrca(){
  const helper=require('node:path').join(__dirname,'../../.godot','RevealOrca.exe')
  const exec=require('node:util').promisify(require('node:child_process').execFile)
  if(process.platform==='darwin')return exec(require('../macos.cjs').helper,['orca'],{timeout:3000})
  await exec(helper,[],{windowsHide:true,timeout:3000})
}

async function request(id,run,summaries=false,reveal=run?null:revealOrca){
  if(id!==undefined){
    if(!/^[a-f0-9]{64}$/.test(id))return {ok:false}
    let revealed
    const ok=await focus(id,()=>snapshot(run),run,async row=>{
      if(reveal&&revealed===undefined){
        try { await reveal(); revealed=true }
        catch { revealed=false }
      }
      return verifySelection(row,run)
    })
    return ok&&revealed===false?{ok,revealed:false}:{ok}
  }
  const describe=summaries?require('../seat_summary.cjs').hoverDetails:undefined
  const rows=await snapshot(run,describe)
  return {ok:true,seats:Array.from(rows.values(),row=>{
    const result=seat(row)
    if(summaries&&row.reply)result.reply=row.reply
    if(summaries&&row.summary)result.summary=row.summary
    return result
  })}
}

function create({signal,checkVersion,options}){
  const run=options?.cli?executeWith.bind(null,options.cli,signal):execute.bind(null,signal)
  async function ready(){
    const {runtime}=await run('status')
    if(!runtime?.reachable)throw Error('offline')
    checkVersion(runtime.appVersion)
  }
  return {
    async snapshot(summaries){
      await ready()
      return (await request(undefined,run,summaries)).seats
    },
    async focus(id){
      await ready()
      return request(id,run,false,revealOrca)
    }
  }
}
module.exports={create,seat,request}
