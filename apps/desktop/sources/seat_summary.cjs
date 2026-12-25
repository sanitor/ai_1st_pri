// Local excerpts only. Never inspect terminal buffers or tool arguments.
const segments = new Intl.Segmenter('zh', {granularity:'grapheme'})

function plain(value,lines=false){
  if(typeof value !== 'string')return ''
  return value.slice(0,16384)
    .replace(/\x1b\[[0-?]*[ -/]*[@-~]/g,'')
    .replace(/```[\s\S]*?(?:```|$)/g,' ')
    .replace(/!\[([^\]\n]*)\]\([^\n)]*\)/g,(_,alt)=>alt||'▧')
    .replace(/\[([^\]\n]+)\]\([^\n)]*\)/g,'$1')
    .replace(/^[ \t]*(?:#{1,6}|[-*>•]|\d+[.)])[ \t]+/gm,'')
    .replace(/[*`]+/g,'')
    .split(/\r?\n/).map(line=>line.replace(/[\s\p{Cc}\u202a-\u202e\u2066-\u2069]+/gu,' ').trim())
    .join(lines?'\n':' ').replace(lines?/\n{3,}/g:/ +/g,lines?'\n\n':' ').trim()
}

function short(text,limit){
  const chars=[]
  for(const {segment} of segments.segment(text)){
    if(chars.length===limit)return chars.slice(0,-1).join('')+'…'
    chars.push(segment)
  }
  return text
}

// A title or prompt is useful context, but must never be presented as a reply.
function hoverDetails({lastAssistantMessage,taskTitle,prompt,displayName}){
  const reply=plain(lastAssistantMessage,true)
  // The bubble fits text to the screen. Bound only the bridge payload here.
  if(reply)return {reply:short(reply,4096)}
  const title=plain(taskTitle)
  const user=plain(prompt,true)
  if (!title && user)return {summary:short(user,1024),summaryRole:'user'}
  const task=title||plain(displayName)
  return task?{summary:short(task,1024)}:{}
}
// A caption never participates in session identity or routing.
function caption(...names){
  const name=names.map(value=>plain(value)).find(value=>value && !/^(codex( cli)?|claude( code)?|opencode|agent)$/i.test(value))
  return name?short(name,26):''
}
module.exports={hoverDetails,caption}
