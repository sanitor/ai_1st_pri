// Revalidate each input against the same terminal and the expected TUI state.
const {editor,composer,queueComposer,queueBlock,queuedFollow,
  dshBusyComposer,dshIdleComposer,dshQueueBlock,dshQueuedFollow,creation,created,rejected}=require('./interaction.cjs')
const {setTimeout:delay}=require('node:timers/promises')
const {isDeepStrictEqual:same}=require('node:util')
const {key,sentence}=require('../shared.cjs')
const {snapshot}=require('./client.cjs')
const {parse,review,queued}=require('./menu.cjs')

const queueInput=(client,frame,text='')=>client==='dsh'?dshBusyComposer(frame,text):queueComposer(frame,text)
const followInput=(client,frame,text='')=>client==='dsh'?dshIdleComposer(frame,text):composer(client,frame,text)
const queuePrint=(client,frame)=>client==='dsh'?dshQueueBlock(frame):queueBlock(frame)
const queueReceipt=(client,frame,text)=>client==='dsh'?dshQueuedFollow(frame,text):queuedFollow(frame,text)

function envArgs(row) {
  return row?.environment ? ['--environment', row.environment] : []
}

function identity(row) {
  if (row?.completion && ['codex','claude','opencode','dsh'].includes(row.view.agent))
    return key(row.view.id,row.environment||'',row.view.agent,row.handle,row.incarnationId,row.completion)
  if (row?.queue && ['codex','dsh'].includes(row.view.agent) && row.handle && row.incarnationId)
    return key(row.view.id,row.environment||'',row.view.agent,row.handle,row.incarnationId,row.queue,'queue')
  if (!row?.handle || !row.eventId || !row.incarnationId || !row.waitSince ||
      row.view.state!=='waiting_user' || !['codex','claude','opencode'].includes(row.view.agent)) return null
  return key(row.view.id,row.environment||'',row.view.agent,row.handle,row.incarnationId,row.waitSince,row.eventId,row.toolName,row.toolInput,row.toolName==='Write'?row.root:null)
}

async function read(row,run,editing=false) {
  const {terminal}=await run('terminal','read','--terminal',row.handle,'--screen',...envArgs(row))
  if (terminal?.handle!==row.handle || terminal.source!=='screen' || terminal.status!=='running' ||
      (!editing && terminal.draft) || !Array.isArray(terminal.tail) ||
      terminal.tail.some(s=>typeof s!=='string')) throw Error('Screen unavailable')
  return terminal
}

function initial(row,frame) {
  const client=row.view.agent
  const menu=row.completion ? (followInput(client,frame)?{kind:'follow',options:[],question:'',multiple:false}:null)
    : row.queue ? ((client==='codex'||client==='dsh')&&queueInput(client,frame)?{kind:'queue',options:[],question:'',multiple:false}:null)
    : row.toolName==='request_user_input_async'?queued(frame,row.toolInput)
    : row.toolName==='Write'?creation(row,frame):parse(client,frame)
  if (!menu || menu.cursor>0 || menu.checked?.length) return null
  // Busy screens change constantly, so bind the queue token to the turn and
  // the queue block instead of the timer, cursor or streaming output.
  if (menu.kind==='queue') return {menu,token:key(identity(row),'queue',queuePrint(client,frame))}
  if (menu.kind==='follow' && client==='dsh') return {menu,token:key(identity(row),'follow')}
  // The timer and unrelated tool output change on every refresh.
  if (menu.kind==='queued' || menu.kind==='expand') return {menu,token:key(identity(row),menu)}
  const token=key(identity(row),frame.latestCursor,frame.tail,menu.kind,menu.question)
  return {menu,token}
}

// Claude Code and OpenCode block bracketed prompts in an active question editor.
function multiline(client,kind) {
  return kind==='follow' || (!kind && client==='codex')
}

async function preview(row,run) {
  if (!identity(row)) return null
  const candidate=initial(row,await read(row,run))
  if (!candidate) return null
  const {question,options,multiple,kind}=candidate.menu
  return {question,options,multiple,kind:kind||'question',custom:!kind&&!multiple,multiline:multiline(row.view.agent,kind),token:candidate.token}
}

async function submit(answer,run,signal,poll={}) {
  const {id,indices,token}=answer
  const changed={ok:false,changed:true}
  const start=Date.now()
  const current=async()=>(await snapshot(run,undefined,true,poll)).get(id)
  const row=await current()
  const binding=identity(row)
  if (!binding) return changed
  const client=row.view.agent
  const first=initial(row,await read(row,run))
  if (!first || first.token!==token || !Array.isArray(indices)) return changed
  const expected=first.menu
  const typed=Object.hasOwn(answer,'text')
  if (expected.kind==='expand') {
    if (typed || indices.length || answer.expand!==true) return changed
  } else if (typed) {
    if (!sentence(answer.text,multiline(client,expected.kind)) || indices.length || expected.multiple || expected.kind==='create' || expected.kind==='queued' ||
        ['Add notes','Type your own answer','Type something.'].includes(answer.text)) return changed
  } else if (!indices.length || (!expected.multiple && indices.length!==1) || !indices.every((i,n)=>
    Number.isInteger(i) && i>=0 && i<expected.options.length && (!n || i>indices[n-1]))) return changed
  let previous=null
  // Re-resolve before EVERY key. A repaint may lag a gesture. Only reread,
  // never repeat input. Any unexpected menu, draft or target stops the sequence.
  const matches=frame=>same(expected.kind==='queued'?queued(frame,row.toolInput):parse(client,frame),expected)
  async function gesture(code,match=matches,editing=false) {
    for (let attempt=0;;attempt++) {
      if (identity(await current())!==binding) throw Error('Changed')
      const frame=await read(row,run,editing)
      if (signal.aborted || Date.now()-start>20000) throw Error('Timeout')
      if (!previous && initial(row,frame)?.token!==token) throw Error('Changed')
      if (match(frame)) {
        previous=key(frame.latestCursor,frame.tail)
        break
      }
      if (attempt>=2 || key(frame.latestCursor,frame.tail)!==previous) throw Error('Changed')
      await delay(120,undefined,{signal})
    }
    const args=code===null?['--enter']:['--text',code]
    // Orca bracket-pastes multiline prompts only with --enter. A raw LF
    // written to the PTY could submit each line as a separate turn.
    if (code?.includes('\n')) args.push('--enter')
    await run('terminal','send','--terminal',row.handle,...args,...envArgs(row))
    await delay(130,undefined,{signal})
  }
  async function move(target) {
    while (expected.cursor<target) {
      await gesture('\x1b[B')
      expected.cursor++
    }
  }
  try {
    if (expected.kind==='expand' || expected.kind==='queued') {
      if (expected.cursor===-1 || expected.kind==='expand') {
        await gesture('\x1b[1;2D',frame=>initial(row,frame)?.token===token)
        if (expected.kind==='expand') {
          const opened=queued(await read(row,run),row.toolInput)
          return {ok:opened?.cursor===0,expanded:true}
        }
        expected.cursor=0
      }
      // Require every numbered option to match before moving or pressing Enter.
      await move(indices[0])
      await gesture(null)
      for (let i=0;i<4;i++) {
        const frame=await read(row,run)
        const at=frame.tail.findLastIndex(s=>s.trim()==='↪ Re: '+expected.question)
        if (at>=0 && frame.tail[at+1]?.trim()===expected.options[indices[0]] &&
            !frame.tail.some(s=>s.trim()==='• Queued follow-up inputs')) return {ok:true}
        await delay(150,undefined,{signal})
      }
      return {ok:false}
    } else if (expected.kind==='create') {
      await gesture(indices[0]===0?null:'\x1b',frame=>same(creation(row,frame),expected))
    } else if (expected.kind==='queue') {
      await gesture(answer.text,frame=>queueInput(client,frame))
      await gesture('\t',frame=>queueInput(client,frame,answer.text),true)
    } else if (expected.kind==='follow') {
      await gesture(answer.text,frame=>followInput(client,frame))
      if (!answer.text.includes('\n')) await gesture(null,frame=>followInput(client,frame,answer.text),true)
    } else if (typed) {
      if (client==='opencode') await gesture(String(expected.options.length+1))
      else {
        await move(expected.options.length-1)
        await gesture('\x1b[B')
        if (client==='codex') await gesture('\t',frame=>editor(client,frame,expected,null))
      }
      await gesture(answer.text,frame=>editor(client,frame,expected),true)
      if (!answer.text.includes('\n')) await gesture(null,frame=>editor(client,frame,expected,answer.text),true)
    } else if (expected.multiple) {
      for (const i of indices) {
        if (client==='claude') {
          await move(i)
          await gesture(null)
        } else await gesture(String(i+1))
        expected.checked.push(i)
      }
      await gesture('\t')
      await gesture(null,frame=>review(client,frame,expected))
    } else if (client==='opencode') {
      // Its numeric shortcut submits immediately. Appending Enter could start a new turn.
      await gesture(String(indices[0]+1))
    } else {
      await move(indices[0])
      await gesture(null)
    }
    if (expected.kind==='queue') {
      for (let attempt=0;attempt<4 && Date.now()-start<20000;attempt++) {
        const after=await current()
        if (after?.handle!==row.handle || after.incarnationId!==row.incarnationId ||
            after.view.agent!==client || identity(after)!==binding) break
        try {
          const frame=await read(row,run,true)
          if (queueInput(client,frame) && queueReceipt(client,frame,answer.text)) return {ok:true}
        } catch { break }
        if (attempt<3) await delay(150,undefined,{signal})
      }
      return {ok:false}
    }
    for (let attempt=0;attempt<3 && Date.now()-start<20000;attempt++) {
      const after=await current()
      if (after?.handle!==row.handle || after.incarnationId!==row.incarnationId ||
          after.view.agent!==client) break
      if (expected.kind==='follow') {
        if (after.view.state==='working' || (after.completion && after.completion!==row.completion)) return {ok:true}
        if (identity(after)!==binding) break
        await delay(250,undefined,{signal})
        continue
      }
      const left=['working','completed','idle'].includes(after.view.state)
      if (!left && identity(after)!==binding) break
      const frame=await read(row,run)
      const unchanged=key(frame.latestCursor,frame.tail)===previous
      if (expected.kind==='create' && indices[0]===1) {
        if (rejected(row,frame)) return {ok:true}
      } else if (!unchanged) {
        if (parse(client,frame) || (!expected.kind && review(client,frame,expected)) || creation(row,frame)) break
        if (left && (expected.kind!=='create' || created(row,expected))) return {ok:true}
      }
      if (attempt<2) await delay(120,undefined,{signal})
    }
    return {ok:false}
  } catch {
    return previous?{ok:false}:changed
  }
}
module.exports={preview,submit}
