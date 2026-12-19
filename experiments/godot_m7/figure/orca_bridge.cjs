// One request per child process. No HTTP listener, terminal handles or prompt text on stdout.
const {snapshot,focus}=require('../../orca_live/server.cjs')

function seat({projectId,projectName,view:{id,workspace,agent,state,attention,linked}}){
  const mode=!linked?'wait':state==='failed'?'error':state==='working'?'write':
    state==='waiting_user'?'wait':state==='completed'&&attention?'done':'idle'
  return {id,workspace,agent,mode,linked,projectId,projectName,attention:linked&&attention}
}

async function request(id,run){
  if(id!==undefined){
    if(!/^[a-f0-9]{64}$/.test(id))return {ok:false}
    return {ok:await focus(id,()=>snapshot(run),run)}
  }
  return {ok:true,seats:Array.from((await snapshot(run)).values(),seat)}
}
if(require.main===module){
  request(process.argv[2]).then(data=>console.log(JSON.stringify(data)))
    .catch(()=>console.log('{"ok":false}'))
}
module.exports={seat,request}
