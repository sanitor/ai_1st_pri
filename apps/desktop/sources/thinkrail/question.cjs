const {key,sentence}=require('../shared.cjs')

function clean(value) {
  return typeof value==='string' && !!value.trim() && value.length<=500 && !/\p{C}/u.test(value)
}
function preview(item) {
  return item.preview || item.previewFile || item.previewBefore
}

// The state list identifies the tool call but doesn't contain its question.
// Only consume that exact call from the assistant. Never infer choices from prose.
function question(messages,wait,instance,id) {
  const callId=wait.toolCallId
  if (!clean(callId) || wait.interactionId!=='tool:'+callId || !Array.isArray(messages)) return null
  let call
  for (const message of messages) {
    if (call && (message.role==='user' || message.role==='assistant' ||
        message.details?.toolCallId===callId ||
        (message.role==='toolResult' && message.toolCallId===callId && message.details?.kind!=='ack'))) return null
    if (message.role!=='assistant' || !Array.isArray(message.content)) continue
    for(const part of message.content) {
      if (part.type!=='toolCall' || part.id!==callId) continue
      if (call || part.name!=='ask_user_question' || ['error','aborted'].includes(message.stopReason)) return null
      call=part
    }
  }
  const items=call?.arguments?.questions
  if (!Array.isArray(items) || items.length!==1) return null
  const item=items[0]
  if (!item || preview(item) || !clean(item.question) ||
      ![true,false,undefined].includes(item.multiSelect) || !Array.isArray(item.options) ||
      item.options.length<1 || item.options.length>4) return null
  const labels=[],options=[]
  for (const option of item.options) {
    if (!option || preview(option) || !clean(option.label) || labels.includes(option.label)) return null
    const parts=[option.label,option.description,option.recommendedReason].filter(x=>x!==undefined && x!=='')
    if (!parts.every(clean) || parts.join(' · ').length>500) return null
    labels.push(option.label)
    options.push(parts.join(' · '))
  }
  const multiple=item.multiSelect===true
  const prompt={kind:'question',question:item.question,options,multiple,custom:!multiple,
    token:key(instance,id,wait,item)}
  function response({indices,text}) {
    if (!Array.isArray(indices) || !indices.every((i,n)=>Number.isInteger(i) &&
      i>=0 && i<labels.length && (!n || i>indices[n-1]))) return null
    const answer={questionIndex:0,question:item.question}
    if (text!==undefined) {
      if (multiple || indices.length || !sentence(text,true)) return null
      Object.assign(answer,{kind:'custom',answer:text})
    } else if (multiple && indices.length) {
      Object.assign(answer,{kind:'multi',selected:indices.map(i=>labels[i]),answer:null})
    } else if (!multiple && indices.length===1) {
      Object.assign(answer,{kind:'option',answer:labels[indices[0]]})
    } else return null
    return {answers:[answer],cancelled:false}
  }
  return {prompt,response}
}
module.exports={question,clean}
