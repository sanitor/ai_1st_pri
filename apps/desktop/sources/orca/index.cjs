// One request per child process. No HTTP listener or handles. Excerpts require explicit opt-in.
const {snapshot,focus,verifySelection,execute,executeWith}=require('./client.cjs')

function seat({projectId,projectName,agentName,view:{id,workspace,agent,state,attention,linked}}){
  const mode=!linked?'wait':state==='failed'?'error':state==='working'?'write':
    state==='waiting_user'?'wait':state==='completed'&&attention?'done':'idle'
  return {id,workspace,agent:agentName||agent,mode,linked,projectId,projectName,attention:linked&&attention}
}

async function revealOrca(pid=0,signal){
  if(process.platform==='linux')return require('../linux.cjs').revealOrca(pid,signal)
  const exec=require('node:util').promisify(require('node:child_process').execFile)
  if(process.platform==='darwin')return exec(require('../macos.cjs').helper,['orca'],{timeout:3000,signal})
  const helper=require('node:path').join(__dirname,'../../.godot','RevealOrca.exe')
  await exec(helper,[],{windowsHide:true,timeout:3000,signal})
}

async function request(id,run,summaries=false,reveal=run?null:revealOrca,questions=null,poll={}){
  if(id!==undefined){
    if(!/^[a-f0-9]{64}$/.test(id))return {ok:false}
    let revealed
    const ok=await focus(id,()=>snapshot(run,undefined,false,poll),run,async row=>{
      if(reveal&&revealed===undefined){
        try { await reveal(); revealed=true }
        catch { revealed=false }
      }
      return verifySelection(row,run)
    })
    return ok&&revealed===false?{ok,revealed:false}:{ok}
  }
  const describe=summaries?require('../seat_summary.cjs').hoverDetails:undefined
  const rows=await snapshot(run,describe,!!questions,poll)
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
  const poll=options?.orcaPoll || {}
  async function ready(){
    const status=await run('status')
    if(!status?.runtime?.reachable)throw Error('offline')
    checkVersion(status.runtime.appVersion)
    return status.app?.pid || 0
  }
  return {
    async snapshot(summaries,hover){
      await ready()
      if(summaries && /^[a-f0-9]{64}$/.test(hover)){
        const menu=require('./questions.cjs')
        try {
          return (await request(undefined,run,true,null,row=>
            row.view.id===hover?menu.preview(row,run):undefined,poll)).seats
        } catch { /* Older Orca hosts may lack --agent-wait. Keep status and focus. */ }
      }
      const {seats}=await request(undefined,run,summaries,null,null,poll)
      const pending=seats.find(s=>s.id===hover && s.mode==='wait')
      if (pending) pending.hint='hook'
      return seats
    },
    async answer(answer){
      await ready()
      return require('./questions.cjs').submit(answer,run,signal,poll)
    },
    async focus(id){
      const pid=await ready()
      return request(id,run,false,()=>revealOrca(pid,signal),null,poll)
    }
  }
}
module.exports={create,seat,request}
