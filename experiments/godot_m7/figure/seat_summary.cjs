// Local excerpts only. Never inspect terminal buffers or tool arguments.
const segments = new Intl.Segmenter('zh', {granularity:'grapheme'})

function plain(value){
  if(typeof value !== 'string')return ''
  return value.slice(0,16384)
    .replace(/\x1b\[[0-?]*[ -/]*[@-~]/g,'')
    .replace(/```[\s\S]*?(?:```|$)/g,' ')
    .replace(/\[([^\]\n]+)\]\([^\n)]*\)/g,'$1')
    .replace(/^[ \t]*(?:#{1,6}|[-*>•]+|\d+[.)])[ \t]+/gm,'')
    .replace(/[*`]+/g,'')
    .replace(/[\s\p{Cc}\u202a-\u202e\u2066-\u2069]+/gu,' ').trim()
}

function short(text,limit){
  const chars=[]
  for(const {segment} of segments.segment(text)){
    if(chars.length===limit)return chars.slice(0,-1).join('')+'…'
    chars.push(segment)
  }
  return text
}

function excerpt(agent){
  const task=[agent.taskTitle,agent.prompt,agent.displayName].map(plain).find(Boolean)||''
  const reply=plain(agent.lastAssistantMessage)
  if(agent.interrupted||['waiting','blocked'].includes(agent.state))
    return short(reply||task,100)
  if(agent.state!=='done')return short(task||reply,90)
  if(!reply)return short(task,75)
  const [first,...rest]=reply.split(/(?<=[。！？])|(?<=[.!?])\s+/).map(s=>s.trim()).filter(Boolean)
  const result=rest.find(s=>/未完成|未验证|未通过|失败|受阻|尚未|failed|blocked|not tested/i.test(s))||
    rest.find(s=>/测试|验证|通过|passed|verified/i.test(s))
  return result?short(first,50)+' '+short(result,44):short(reply,100)
}
module.exports={excerpt}
