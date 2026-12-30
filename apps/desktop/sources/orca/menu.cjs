// Parse only complete, known native preference menus anchored at the screen bottom.
// A numbered transcript or permission dialog is never a keyboard instruction.
// The TUIs wrap descriptions themselves (even when tailRows.wrapped is false).
// Fold only adjacent lines in the same description column, before trimming.
function joinLine(line,part) {
  return line+(/[\p{Script=Han}，。！？、]$/u.test(line) && /^[\p{Script=Han}，。！？、]/u.test(part)?'':' ')+part
}

function foldDetails(client,tail) {
  const result=[]
  for (let i=0;i<tail.length;i++) {
    let line=tail[i]
    let prefix
    if (client==='codex') {
      // Codex aligns descriptions by terminal cells, not JS string length.
      const match=/^( *(?:› )?[1-8]\. [!-~\p{Script=Han}]+(?: [!-~\p{Script=Han}]+)* {2,})\S/u.exec(line)
      if (match) prefix=' '.repeat(match[1].replace(/\p{Script=Han}/gu,'  ').length)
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
      line=joinLine(line,part)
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
  let question=rows.shift()
  if (client==='codex') {
    while (rows.length>count) {
      if (/^(?:\d+[.)] |[›❯┃☐☒])/.test(rows[0]) || /^(?:\d+[.)] |[›❯┃☐☒])/.test(question)) return null
      question=joinLine(question,rows.shift())
    }
  }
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
      unsafe(s))) return null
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
function unsafe(s) {
  return /[\x00-\x1f\x7f-\x9f\u202a-\u202e\u2066-\u2069]/u.test(s)
}

// Codex can ask a question while it keeps working. The collapsed queue has
// no numbered choices. Its transcript is a preview only, never a submit target.
function queued(frame,question) {
  const rows=lines(frame)
  const start=rows.lastIndexOf('• Queued follow-up inputs')
  if (start<0 || !question || question.length>500 || unsafe(question)) return null
  const body=rows.slice(start+1)
  let cursor=-1,options=[]
  // Managed Codex shows a countdown while work continues. It disappears
  // without changing the question, so keep it out of the menu and token.
  const collapsed=body.length===5 && /^\? 1 question(?: · \d{1,3}s)?$/.test(body[0]) &&
    body[1]==='⇧← to answer' &&
    body[2]==='› Ask Codex to do anything' && /^← for agents · \? for shortcuts(?:\s|$)/.test(body[4])
  if (collapsed) {
    const at=rows.lastIndexOf('? '+question,start-1)
    if (at>=0) {
      for (const line of rows.slice(at+1,start)) {
        if (!line.startsWith('• ') || /^• Working \(/.test(line)) break
        options.push(line.slice(2))
      }
    }
    if (options.length<2) return {kind:'expand',question,options:[],multiple:false}
  } else {
    if (!/^enter submit +⌃\] skip +⇧→ main prompt$/.test(body.pop())) return null
    const count=Number(/^([3-9])\. Other$/.exec(body.pop())?.[1])-1
    if (!count || body.length<=count) return null
    const title=body.splice(0,body.length-count)
    if (title.reduce(joinLine)!==question) return null
    for (let i=0;i<count;i++) {
      let line=body[i]
      if (line.startsWith('› ')) {
        if (cursor!==-1) return null
        cursor=i
        line=line.slice(2)
      }
      if (!line.startsWith((i+1)+'. ')) return null
      options.push(line.slice(3))
    }
    if (cursor<0) return null
  }
  if (options.length>8 || new Set(options).size!==options.length ||
      options.some(s=>!s || s.length>500 || s.trim()!==s || unsafe(s))) return null
  return {kind:'queued',question,options,multiple:false,cursor}
}
module.exports={parse,review,queued}
