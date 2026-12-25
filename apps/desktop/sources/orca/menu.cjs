// Parse only complete, known native preference menus anchored at the screen bottom.
// A numbered transcript or permission dialog is never a keyboard instruction.
// The TUIs wrap descriptions themselves (even when tailRows.wrapped is false).
// Fold only adjacent lines in the same description column, before trimming.
function foldDetails(client,tail) {
  const result=[]
  for (let i=0;i<tail.length;i++) {
    let line=tail[i]
    let prefix
    if (client==='codex') {
      // Only infer terminal columns for ASCII labels and the one-cell cursor.
      const match=/^( *(?:› )?[1-8]\. [!-~]+(?: [!-~]+)* {2,})\S/.exec(line)
      if (match) prefix=' '.repeat(match[1].length)
    } else if (client==='claude' && /^ *(?:❯ )?[1-8]\. \S/.test(line)) {
      const indent=line.includes('. [')?'  ':'     '
      if (tail[i+1]?.startsWith(indent) && /^\S/.test(tail[i+1].slice(indent.length))) prefix=indent
    } else if (client==='opencode' && /^ *┃  [1-8]\. \S/.test(line)) {
      prefix=/^( *┃ {5})\S/.exec(tail[i+1]??'')?.[1]
    }
    if (prefix && client!=='codex') {
      result.push(line)
      line=tail[++i]
    }
    while (prefix && tail[i+1]?.startsWith(prefix)) {
      const part=tail[i+1].slice(prefix.length)
      if (!part || /^(?:\s|\d+[.)] |[›❯┃☐☒])/.test(part)) break
      line+=(/[\p{Script=Han}，。！？、]$/u.test(line) && /^\p{Script=Han}/u.test(part)?'':' ')+part
      i++
      if (line.length>500) break
    }
    result.push(line)
  }
  return result
}

function lines(frame,client) {
  if (frame?.source!=='screen' || frame.status!=='running' || frame.draft ||
      !Array.isArray(frame.tail) || frame.tail.some(s=>typeof s!=='string')) return []
  return (client?foldDetails(client,frame.tail):frame.tail).map(s=>s.trim()).filter(Boolean)
}

function parse(client,frame) {
  let rows=lines(frame,client)
  if (rows.length<6) return null
  let multiple=false, header='', marker='', start, other
  if (client==='codex') {
    if (rows.pop()!=='tab to add notes | enter to submit answer | esc to interrupt') return null
    other=/^([3-9])\. None of the above +Optionally, add details in notes \(tab\)$/.exec(rows.pop())
    marker='› '
    start=rows.lastIndexOf('Question 1/1 (1 unanswered)')
  } else if (client==='claude') {
    if (rows.pop()!=='Enter to select · ↑/↓ to navigate · Esc to cancel') return null
    const chat=rows.pop()
    if (!/^─+$/.test(rows.pop())) return null
    multiple=rows.at(-1)==='Submit'
    if (multiple) rows.pop()
    other=(multiple?/^([3-9])\. \[ \] Type something$/:/^([3-9])\. Type something\.$/).exec(rows.pop())
    if (!other || chat!==Number(other[1])+1+'. Chat about this') return null
    marker='❯ '
    start=rows.findLastIndex(s=>multiple?/^← +[☐☒] .+ +✔ Submit +→$/.test(s):/^☐ .+$/.test(s))
    header=rows[start]?.replace('☒','☐')
  } else if (client==='opencode') {
    if (rows.pop()!=='┃') return null
    const footer=rows.pop()
    multiple=footer==='┃  ⇆ tab  ↑↓ select  enter toggle  esc dismiss'
    if (!multiple && footer!=='┃  ↑↓ select  enter submit  esc dismiss') return null
    start=rows.findLastIndex(s=>s.startsWith('▣ '))
    if (start<0 || !rows.slice(start+1).every(s=>s.startsWith('┃'))) return null
    rows=rows.slice(start+1).filter(s=>s!=='┃').map(s=>s.slice(1).trim())
    if (multiple) {
      const match=/^(.+?) +Confirm$/.exec(rows.shift())
      if (!match || !rows[0]?.endsWith(' (select all that apply)')) return null
      header=match[1]
    }
    other=(multiple?/^([3-9])\. \[ \] Type your own answer$/:/^([3-9])\. Type your own answer$/).exec(rows.pop())
    start=0
    rows.unshift(header)
  } else return null
  if (!other || start<0) return null
  const count=Number(other[1])-1
  rows=rows.slice(start+1)
  const question=rows.shift()
  if (!question || rows.length!==count*(client==='codex'?1:2)) return null
  const labels=[],options=[],checked=[]
  let cursor=-1
  for (let i=0;i<count;i++) {
    let row=rows.shift()
    if (marker && row.startsWith(marker)) {
      if (cursor!==-1) return null
      cursor=i
      row=row.slice(marker.length)
    }
    if (!row.startsWith((i+1)+'. ')) return null
    let label=row.slice(3), detail
    if (multiple) {
      const tick=client==='claude'?'✔':'✓'
      if (label.startsWith('['+tick+'] ')) checked.push(i)
      else if (!label.startsWith('[ ] ')) return null
      label=label.slice(4)
    }
    if (client==='codex') {
      const pair=/^(.+?) {2,}(.+)$/.exec(label)
      if (!pair) return null
      ;[,label,detail]=pair
    } else detail=rows.shift()
    if (!label || !detail || /^(?:\d+[.)] |[›❯┃☐☒])/.test(detail) || label.startsWith('[') || label.includes('✓') || labels.includes(label)) return null
    labels.push(label)
    options.push(label+' · '+detail)
  }
  if ((marker && cursor<0) || [question,header,...options].some(s=>s.length>500 ||
      /[\x00-\x1f\x7f-\x9f\u202a-\u202e\u2066-\u2069]/u.test(s))) return null
  return {question,options,multiple,labels,header,cursor,checked}
}

function review(client,frame,menu) {
  const selected=menu.checked.map(i=>menu.labels[i]).join(', ')
  const rows=lines(frame)
  if (!selected || !menu.multiple) return false
  if (client==='claude') {
    const expected=[menu.header.replace('☐','☒'),'Review your answers','● '+menu.question,
      '→ '+selected,'Ready to submit your answers?','❯ 1. Submit answers','2. Cancel']
    return JSON.stringify(rows.slice(-7))===JSON.stringify(expected)
  }
  const tail=rows.filter(s=>s!=='┃').slice(-4)
  return client==='opencode' && rows.at(-1)==='┃' && tail.length===4 &&
    /^┃ +(.+?) +Confirm$/.exec(tail[0])?.[1]===menu.header &&
    tail[1]==='┃  Review' && tail[2]==='┃  '+menu.header+': '+selected &&
    tail[3]==='┃  ⇆ tab  enter submit  esc dismiss'
}
module.exports={parse,review}
