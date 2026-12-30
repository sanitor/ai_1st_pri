// Extra terminal states supported by the opt-in local adapter. Never infer a
// text box, permission or answer from the agent's reply or a generic prompt.
const fs=require('node:fs')
const path=require('node:path')
const {isDeepStrictEqual:same}=require('node:util')
const {parse}=require('./menu.cjs')

// Normalize only the one known native editor back into a complete menu.
// Every question, label, description and the selected row still have to match.
function editor(client,frame,menu,text='') {
  const tail=frame.tail.slice()
  const n=menu.options.length+1
  if (menu.multiple || (client!=='codex' && frame.draft)) return false
  if (client==='codex') {
    const footer=tail.pop()?.trim()
    if (footer==='tab or esc to clear notes | enter to submit answer') {
      if (text===null || frame.draft!==(text||'Add notes') || tail.pop()?.trim()!=='›') return false
    } else if (text!==null || frame.draft || footer!=='tab to add notes | enter to submit answer | esc to interrupt') return false
    if (!tail.at(-1)?.trim().startsWith('› '+n+'. None of the above ')) return false
    tail[tail.length-1]=tail.at(-1).replace('› ','  ')
    tail.push('tab to add notes | enter to submit answer | esc to interrupt')
  } else if (client==='claude') {
    if (!/^Enter to select · ↑\/↓ to navigate · ctrl\+g to edit in (?:Vim|Nano|Emacs|VS Code) · Esc to cancel$/.test(tail.at(-1)?.trim()) ||
        tail.at(-4)?.trim()!=='❯ '+n+'. '+(text||'Type something.')) return false
    tail[tail.length-4]=n+'. Type something.'
    tail[tail.length-1]='Enter to select · ↑/↓ to navigate · Esc to cancel'
  } else if (client==='opencode') {
    if (tail.at(-4)?.trim()!=='┃     '+(text||'Type your own answer') ||
        tail.at(-5)?.trim()!=='┃  '+n+'. Type your own answer') return false
    tail.splice(-4,1)
  } else return false
  if (client!=='opencode') {
    const i=tail.findLastIndex(s=>s.trim().startsWith('1. '))
    if (i<0) return false
    tail[i]=tail[i].replace(/  1\. /,'› 1. ')
    if (client==='claude') tail[i]='❯ '+tail[i].trim().replace(/^› /,'')
  }
  return same(parse(client,{...frame,tail,draft:''}),{...menu,cursor:client==='opencode'?-1:0})
}

// A scrolled Codex transcript still accepts typing. Never issue a navigation key.
function inHistory(frame) {
  return /^(?:New activity · )?enter\/esc latest · \? shortcuts(?:\s|$)/.test(frame.tail.at(-1)?.trim())
}

function composer(client,frame,text='') {
  const a=frame.tail.map(s=>s.trim())
  if (client==='opencode') {
    return !frame.draft && a.at(-1)==='tab agents  ctrl+p commands' &&
      /^╹▀+$/.test(a.at(-2)) && /^┃  (Build|Plan) · .+/.test(a.at(-3)) &&
      a.at(-4)==='┃' && a.at(-5)===(text?'┃  '+text:'┃') && a.at(-6)==='┃' &&
      /^▣  (Build|Plan) · .+/.test(a.at(-7))
  }
  if ((frame.draft||'')!==text) return false
  if (client==='claude' && text && /^─+$/.test(a.at(-1)))
    return /^─+$/.test(a.at(-3)) && a.at(-2)==='❯'
  if (client==='claude') return /^─+$/.test(a.at(-4)) && a.at(-3)==='❯' &&
    /^─+$/.test(a.at(-2)) && /(?:\/effort|\? for shortcuts)$/.test(a.at(-1))
  return client==='codex' && a.at(-3)===(text?'›':'› Ask Codex to do anything') &&
    /^\S+ .+ · .+/.test(a.at(-2)) && (text ? !inHistory(frame) : inHistory(frame) || a.at(-1)?.includes('? for shortcuts'))
}

// Codex keeps its busy status and composer visible while a turn runs. Tab queues
// the typed message for after that turn; any question, permission or unknown
// layout must block the keys. Never infer this box from a reply.
function queueComposer(frame, text='') {
  if (!composer('codex', frame, text)) return false
  const rows=frame.tail.map(s=>s.trim())
  if (!rows.some(s=>/^• Working \(.+ • esc to interrupt\)$/.test(s))) return false
  if (rows.some(s=>/^\? \d+ questions?\b/.test(s) || /^(?:⇧←|shift\s*\+\s*←)\s+to answer$/i.test(s))) return false
  if (rows.some(s=>/^enter submit\s+⌃\] skip\s+⇧→ main prompt$/.test(s))) return false
  return !parse('codex',{...frame,draft:''})
}

// Only the block between the queue header and the composer, excluding timers
// and streaming output. It changes exactly when the queue itself changes.
function queueRows(frame) {
  const rows=frame.tail.map(s=>s.trim())
  const start=rows.lastIndexOf('• Queued follow-up inputs')
  if (start<0) return null
  const end=rows.findIndex((s,i)=>i>start && /^›(?:\s|$)/.test(s))
  if (end<0) return null
  return rows.slice(start,end)
}
function queueBlock(frame) {
  return queueRows(frame)?.join('\n') ?? ''
}
function queuedFollow(frame, text) {
  if (typeof text!=='string' || !text) return false
  const rows=queueRows(frame)
  if (!rows) return false
  const body=rows.slice(1)
  if (body.some(s=>/^\? \d+ questions?\b/.test(s) || /^(?:⇧←|shift\s*\+\s*←)\s+to answer$/i.test(s))) return false
  const entries=body.filter(s=>s.startsWith('↳ ') || s.startsWith('• ')).map(s=>s.slice(2).trim())
  return entries.some(entry=>{
    if (entry===text) return true
    if (!/[\s,，]*(?:\.\.\.|…)$/.test(entry)) return false
    const prefix=entry.replace(/[\s,，]*(?:\.\.\.|…)$/,'')
    return prefix.length>=Math.min(8,text.length) && text.startsWith(prefix)
  })
}

// DSH keeps a three-row box around its composer and, while a turn runs, a hint
// row ending in "esc to interrupt". Tab queues the typed message for after the
// turn; Enter would steer the running turn. Approval and question panels render
// above the same composer, so their rules and hints must block the keys.
function dshBox(frame) {
  if (frame?.source!=='screen' || frame.status!=='running' || !Array.isArray(frame.tail) ||
      frame.tail.some(s=>typeof s!=='string')) return null
  const rows=frame.tail.map(s=>s.trim())
  const bottom=rows.findLastIndex(s=>/^╰─{8,}╯$/.test(s))
  if(bottom<2) return null
  const top=rows.findLastIndex((s,i)=>i<bottom && /^╭─{8,}╮$/.test(s))
  if(top<0) return null
  const inner=rows.slice(top+1,bottom)
  if(inner.length!==1) return null
  const below=rows.slice(bottom+1)
  if(below.length>6) return null
  return {rows,top,bottom,inner,below}
}
function dshPanel(box) {
  const {rows,top}=box
  const above=rows.slice(Math.max(0,top-45),top)
  if(above.some(s=>/^─+ .* ─+$/.test(s) && /(?:Awaiting approval · |等待审批 · |📋 Question |📋 提问 · 第)/.test(s))) return true
  if(above.some(s=>/^▸ .*📋 (?:Question |提问)/.test(s) || /^⏸ (?:Waiting for your answer|正在等你回答)/.test(s))) return true
  const near=rows.slice(Math.max(0,top-4),top)
  if(near.some(s=>/^↑\/↓(?:\/Tab)? (?:select|选择) · /.test(s))) return true
  if(near.some(s=>/(?:Enter submit|Enter 提交)/.test(s) && /(?:Esc cancel|Esc 取消|Esc previous|Esc 上一题|Type answer|输入回答|↑\/↓ select|↑\/↓ 选择)/.test(s))) return true
  return false
}
function dshComposer(frame, text='') {
  const box=dshBox(frame)
  if(!box) return false
  const draft=frame.draft||''
  if(text==='') {
    if(draft!=='' || !/^⌸ ❯.*⛶$/.test(box.inner[0])) return false
  } else if(draft!==text || box.inner[0]!=='❯') return false
  return !dshPanel(box)
}
function dshBusyComposer(frame, text='') {
  if(!dshComposer(frame,text)) return false
  const {below}=dshBox(frame)
  return below.length>0 && below.at(-1)==='esc to interrupt' &&
    !below.some(s=>/esc to return to input|esc 返回输入|interrupting…|中断中…/.test(s))
}
function dshIdleComposer(frame, text='') {
  if(!dshComposer(frame,text)) return false
  const {below}=dshBox(frame)
  return !below.some(s=>/^(?:esc\b|interrupting…|中断中…)/.test(s))
}
const DSH_QUEUE_LABEL='⏳ Queued · delivered after the turn'
function dshQueueRows(frame) {
  const rows=frame.tail.map(s=>s.trim())
  const start=rows.lastIndexOf(DSH_QUEUE_LABEL)
  if(start<0) return null
  let end=rows.findIndex((s,i)=>i>start && /^Alt\+↑ /.test(s))
  if(end<0) end=rows.findIndex((s,i)=>i>start && /^╭─{8,}╮$/.test(s))
  if(end<0) return null
  return rows.slice(start,end)
}
function dshQueueBlock(frame) {
  return dshQueueRows(frame)?.join('\n') ?? ''
}
function dshQueuedFollow(frame, text) {
  if (typeof text!=='string' || !text) return false
  const rows=dshQueueRows(frame)
  if (!rows) return false
  const entries=rows.slice(1).filter(s=>s.startsWith('↳ ')).map(s=>s.slice(2).trim())
  return entries.some(entry=>{
    if (entry===text) return true
    if (!/[\s,，]*(?:\.\.\.|…)$/.test(entry)) return false
    const prefix=entry.replace(/[\s,，]*(?:\.\.\.|…)$/,'')
    return prefix.length>=Math.min(8,text.length) && text.startsWith(prefix)
  })
}

// Only a complete, one-page Claude Write prompt for a new plain-text file.
// Never allow overwrite, hidden files, nested paths or persistent permission.
function creation(row,frame) {
  const {root,toolName,toolInput,view}=row
  if (view.agent!=='claude'||toolName!=='Write'||typeof root!=='string'||!path.isAbsolute(root)||
      path.parse(root).root===root || /^[\\/]{2}/.test(root) ||
      typeof toolInput!=='string'||frame.draft) return null
  const name=path.basename(toolInput)
  if (/^(?:agents?|claude|gemini|instructions|opencode|prompts?|rules|security|copilot-instructions|requirements|cmakelists|con|aux|prn|nul|com\d|lpt\d)\./i.test(name) ||
      !/^[\p{L}\p{N}][\p{L}\p{N}_ -]{0,55}\.(txt|md)$/iu.test(name) ||
      toolInput!==path.join(root,name) || /[\x00-\x1f\u202a-\u202e\u2066-\u2069]/.test(root)) return null
  const a=frame.tail.map(s=>s.trim())
  const i=a.lastIndexOf('Create file')
  if (i<2 || a[i-2]!=='⏺ Write('+name+')'|| !/^─+$/.test(a[i-1]) || a[i+1]!==name ||
      !/^╌+$/.test(a[i+2]) || a.at(-6)!==a[i+2] ||
      !same(a.slice(-5),['Do you want to create '+name+'?','❯ 1. Yes',
        '2. Yes, allow all edits during this session (shift+tab)','3. No','Esc to cancel · Tab to amend'])) return null
  const lines=frame.tail.slice(i+3,-6).map(s=>s.trimStart())
  if (!lines.length || lines.length>8 || lines.some((s,j)=>!s.startsWith(j+1+' ') ||
      /[\p{C}…]|\.\.\./u.test(s) || s.length>90)) return null
  try {
    if (!fs.statSync(root).isDirectory() || fs.realpathSync(root)!==root ||
        fs.lstatSync(toolInput,{throwIfNoEntry:false})) return null
  } catch { return null }
  return {kind:'create',question:toolInput+'\n\n'+lines.map(s=>s.slice(s.indexOf(' ')+1)).join('\n'),
    options:['Allow once','Reject'],multiple:false}
}
function created(row,menu) {
  const stat=fs.lstatSync(row.toolInput,{throwIfNoEntry:false})
  if (!stat?.isFile() || stat.nlink!==1 || stat.size>4096) return false
  const actual=fs.readFileSync(row.toolInput,'utf8').replaceAll('\r\n','\n')
  const expected=menu.question.slice(row.toolInput.length+2)
  return actual===expected || actual===expected+'\n'
}

function rejected(row,frame) {
  const name=path.basename(row.toolInput)
  const tail=frame.tail.map(s=>s.trim().replace(/\s+/g,' '))
  const i=tail.lastIndexOf('⏺ Write('+name+')')
  return i>=0 && tail[i+1]==='⎿ User rejected write to '+name && composer('claude',frame) &&
    !fs.lstatSync(row.toolInput,{throwIfNoEntry:false})
}
module.exports={editor,composer,queueComposer,queueBlock,queuedFollow,
  dshComposer,dshBusyComposer,dshIdleComposer,dshQueueBlock,dshQueuedFollow,creation,created,rejected}
