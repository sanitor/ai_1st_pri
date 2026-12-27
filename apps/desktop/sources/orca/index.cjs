// One request per child process. No HTTP listener or handles. Excerpts require explicit opt-in.
const {snapshot,focus,verifySelection,execute,executeWith}=require('./client.cjs')

function seat({projectId,projectName,agentName,view:{id,workspace,agent,state,attention,linked}}){
  const mode=!linked?'wait':state==='failed'?'error':state==='working'?'write':
    state==='waiting_user'?'wait':state==='completed'&&attention?'done':'idle'
  return {id,workspace,agent:agentName||agent,mode,linked,projectId,projectName,attention:linked&&attention}
}

async function revealOrca(){
  const helper=require('node:path').join(__dirname,'../../.godot','RevealOrca.exe')
  const exec=require('node:util').promisify(require('node:child_process').execFile)
  if(process.platform==='darwin')return exec(require('../macos.cjs').helper,['orca'],{timeout:3000})
  await exec(helper,[],{windowsHide:true,timeout:3000})
}

async function request(id,run,summaries=false,reveal=run?null:revealOrca,questions=null){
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
  const rows=await snapshot(run,describe,!!questions)
  return {ok:true,seats:await Promise.all(Array.from(rows.values(),async row=>{
    const result=seat(row)
    if(summaries && row.followKey)result.followKey=row.followKey
    if(summaries && row.activity)result.activity=row.activity
    if(row.eventId)result.eventId=row.eventId
    if (summaries && row.lastAssistantMessage) {
      Object.defineProperties(result,{root:{value:row.root},lastAssistantMessage:{value:row.lastAssistantMessage}})
    }
    if(summaries&&row.conversation)result.conversation=row.conversation
    if(summaries&&row.summaryRole)result.summaryRole=row.summaryRole
    if(summaries&&row.reply)result.reply=row.reply
    if(summaries&&row.summary)result.summary=row.summary
    if(questions && summaries){
      try {
        const prompt=await questions(row)
        if(prompt)result.prompt=prompt
        else if(prompt===null && result.mode==='wait')result.hint=row.waitSince?'unsupported':'hook'
      } catch { result.hint='unavailable' }
    }
    return result
  }))}
}

function create({signal,checkVersion,options}){
  const run=options?.run || (options?.cli?executeWith.bind(null,options.cli,signal):execute.bind(null,signal))
  async function ready(){
    const {runtime}=await run('status')
    if(!runtime?.reachable)throw Error('offline')
    checkVersion(runtime.appVersion)
  }
  return {
    async snapshot(summaries,hover){
      await ready()
      if(summaries && /^[a-f0-9]{64}$/.test(hover)){
        const menu=require('./questions.cjs')
        try {
          return (await request(undefined,run,true,null,row=>
            row.view.id===hover?menu.preview(row,run):undefined)).seats
        } catch { /* Older Orca hosts may lack --agent-wait. Keep status and focus. */ }
      }
      const {seats}=await request(undefined,run,summaries)
      const pending=seats.find(s=>s.id===hover && s.mode==='wait')
      if (pending) pending.hint='hook'
      return seats
    },
    async answer(answer){
      await ready()
      return require('./questions.cjs').submit(answer,run,signal)
    },
    async focus(id){
      await ready()
      return request(id,run,false,revealOrca)
    }
  }
}
module.exports={create,seat,request}
