const {createHash} = require('node:crypto')
const {hoverDetails,caption} = require('./seat_summary.cjs')

class SourceError extends Error {
  constructor(code) { super(code); this.code = code }
}
function required(value) {
  if (typeof value !== 'string' || !value.trim()) throw Error('Missing identity')
  return value
}
function key(...values) {
  return createHash('sha256').update(JSON.stringify(values)).digest('hex')
}

function sentence(value, multiline=false) {
  if (multiline && typeof value==='string' && value.includes('\n')) {
    return value.length<=96 && value===value.trim() &&
      value.split('\n').every(line=>/^ *$/.test(line) || sentence(line.replace(/^ +| +$/g,'')))
  }
  // One short line. Avoid command modes, shell operators, paste escapes,
  // option prefixes, bidirectional overrides and agent mention shortcuts.
  return typeof value==='string' && value.length<=96 && value===value.trim() &&
    /^[\p{L}\p{N}][\p{L}\p{M}\p{N} .,!?，。？！、；：“”‘’（）()《》_+…-]*$/u.test(value)
}

// Links are private to the plugin until a click. A missing link does not make
// the agent offline, and a completion without unread information is idle.
function linkedSession({source,instance='local',project,name,space,workspace,session,agent,
                        mode,title,prompt,lastAssistantMessage,url}, summaries) {
  const projectId = key(source,instance,required(project))
  const id = key(projectId,required(space),required(session))
  const row = {id,projectId,projectName:required(name),agent,workspace,mode,linked:true,
    attention:['wait','done','error'].includes(mode),canFocus:!!url,revision:url?key(url):'',url}
  if (summaries) {
    Object.assign(row,hoverDetails({taskTitle:title,prompt,lastAssistantMessage}))
    if (lastAssistantMessage) Object.defineProperty(row,'lastAssistantMessage',{value:lastAssistantMessage,writable:true})
    const conversation=caption(title,prompt)
    if (conversation) row.conversation=conversation
  }
  return row
}

function browserPlugin(snapshot, resolve = async url=>url) {
  return {
    snapshot,
    async focus(id,revision) {
      if (!revision) return {ok:false}
      const matches = (await snapshot(false)).filter(row=>row.id===id)
      if (matches.length!==1 || !matches[0].url || matches[0].revision!==revision) return {ok:false}
      return {ok:true,url:await resolve(matches[0].url)}
    }
  }
}
module.exports = {sentence,SourceError,required,key,linkedSession,browserPlugin}
