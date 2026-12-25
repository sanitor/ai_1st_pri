// Archived stdio-bridge experiment, never loaded by the desktop app.
const {snapshot}=require('../../../apps/desktop/sources/orca/client.cjs')
const {seat}=require('../../../apps/desktop/sources/orca/index.cjs')
const {lookup}=require('./questions.cjs')
async function dispatch(input, signal=new AbortController().signal, {run}) {
  const rows=await snapshot(run)
  const enabled=input.questions && input.summaries && input.source==='orca'
  if(input.answer)return {ok:enabled && await lookup(rows.get(input.answer.id),signal,input.answer)===true}
  const seats=[]
  for(const row of rows.values()){
    const prompt=enabled && await lookup(row,signal)
    const item=seat(row)
    if(prompt)Object.assign(item,{prompt,mode:'wait',attention:true})
    seats.push(item)
  }
  return {ok:true,seats}
}
module.exports={dispatch}
