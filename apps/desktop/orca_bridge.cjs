// One request per child process. No HTTP listener or handles. Excerpts require explicit opt-in.
const {snapshot,focus}=require('./orca_client.cjs')

function seat({projectId,projectName,view:{id,workspace,agent,state,attention,linked}}){
  const mode=!linked?'wait':state==='failed'?'error':state==='working'?'write':
    state==='waiting_user'?'wait':state==='completed'&&attention?'done':'idle'
  return {id,workspace,agent,mode,linked,projectId,projectName,attention:linked&&attention}
}

async function revealOrca(){
  const helper=require('node:path').join(__dirname,'.godot','RevealOrca.exe')
  const exec=require('node:util').promisify(require('node:child_process').execFile)
  await exec(helper,[],{windowsHide:true,timeout:3000})
}

async function request(id,run,summaries=false,reveal=run?null:revealOrca){
  if(id!==undefined){
    if(!/^[a-f0-9]{64}$/.test(id))return {ok:false}
    const ok=await focus(id,()=>snapshot(run),run)
    if(ok&&reveal){
      try { await reveal() }
      catch { return {ok:true,revealed:false} }
    }
    return {ok}
  }
  const describe=summaries?require('./seat_summary.cjs').excerpt:undefined
  const rows=await snapshot(run,describe)
  return {ok:true,seats:Array.from(rows.values(),row=>{
    const result=seat(row)
    if(summaries&&row.summary)result.summary=row.summary
    return result
  })}
}
if(require.main===module){
  const summaries=process.argv[2]==='--summaries'
  request(summaries?undefined:process.argv[2],undefined,summaries).then(data=>console.log(JSON.stringify(data)))
    .catch(()=>console.log('{"ok":false}'))
}
module.exports={seat,request}
