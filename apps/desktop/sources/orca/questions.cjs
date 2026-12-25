// Revalidate each input against the same terminal and the expected TUI state.
const {editor,composer,creation,created,rejected}=require('./interaction.cjs')
const {setTimeout:delay}=require('node:timers/promises')
const {isDeepStrictEqual:same}=require('node:util')
const {key,sentence}=require('../shared.cjs')
const {snapshot}=require('./client.cjs')
const {parse,review}=require('./menu.cjs')

function identity(row) {
  if (row?.completion && ['codex','claude','opencode'].includes(row.view.agent))
    return key(row.view.id,row.view.agent,row.handle,row.incarnationId,row.completion)
  if (!row?.handle || !row.eventId || !row.incarnationId || !row.waitSince ||
      row.view.state!=='waiting_user' || !['codex','claude','opencode'].includes(row.view.agent)) return null
  return key(row.view.id,row.view.agent,row.handle,row.incarnationId,row.waitSince,row.eventId,row.toolName,row.toolInput,row.toolName?row.root:null)
}

async function read(row,run,editing=false) {
  const {terminal}=await run('terminal','read','--terminal',row.handle,'--screen')
  if (terminal?.handle!==row.handle || terminal.source!=='screen' || terminal.status!=='running' ||
      (!editing && terminal.draft) || !Array.isArray(terminal.tail) ||
      terminal.tail.some(s=>typeof s!=='string')) throw Error('Screen unavailable')
  return terminal
}

function initial(row,frame) {
  const client=row.view.agent
  const menu=row.completion ? (composer(client,frame)?{kind:'follow',options:[],question:'',multiple:false}:null)
    : row.toolName==='Write'?creation(row,frame):parse(client,frame)
  if (!menu || menu.cursor>0 || menu.checked?.length) return null
  const token=key(identity(row),frame.latestCursor,frame.tail,menu.kind,menu.question)
  return {menu,token}
}

async function preview(row,run) {
  if (!identity(row)) return null
  const candidate=initial(row,await read(row,run))
  if (!candidate) return null
  const {question,options,multiple,kind}=candidate.menu
  return {question,options,multiple,kind:kind||'question',custom:!kind&&!multiple,token:candidate.token}
}

async function submit(answer,run,signal) {
  const {id,indices,token}=answer
  const changed={ok:false,changed:true}
  const start=Date.now()
  const current=async()=>(await snapshot(run,undefined,true)).get(id)
  const row=await current()
  const binding=identity(row)
  if (!binding) return changed
  const client=row.view.agent
  const first=initial(row,await read(row,run))
  if (!first || first.token!==token || !Array.isArray(indices)) return changed
  const expected=first.menu
  const typed=Object.hasOwn(answer,'text')
  if (typed) {
    if (!sentence(answer.text) || indices.length || expected.multiple || expected.kind==='create' ||
        ['Add notes','Type your own answer','Type something.'].includes(answer.text)) return changed
  } else if (!indices.length || (!expected.multiple && indices.length!==1) || !indices.every((i,n)=>
    Number.isInteger(i) && i>=0 && i<expected.options.length && (!n || i>indices[n-1]))) return changed
  let previous=null
  // Re-resolve before EVERY key. A repaint may lag a gesture. Only reread,
  // never repeat input. Any unexpected menu, draft or target stops the sequence.
  async function gesture(code,match=frame=>same(parse(client,frame),expected),editing=false) {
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
    await run('terminal','send','--terminal',row.handle,...args)
    await delay(130,undefined,{signal})
  }
  async function move(target) {
    while (expected.cursor<target) {
      await gesture('\x1b[B')
      expected.cursor++
    }
  }
  try {
    if (expected.kind==='create') {
      await gesture(indices[0]===0?null:'\x1b',frame=>same(creation(row,frame),expected))
    } else if (expected.kind==='follow') {
      await gesture(answer.text,frame=>composer(client,frame))
      await gesture(null,frame=>composer(client,frame,answer.text),true)
    } else if (typed) {
      if (client==='opencode') await gesture(String(expected.options.length+1))
      else {
        await move(expected.options.length-1)
        await gesture('\x1b[B')
        if (client==='codex') await gesture('\t',frame=>editor(client,frame,expected,null))
      }
      await gesture(answer.text,frame=>editor(client,frame,expected),true)
      await gesture(null,frame=>editor(client,frame,expected,answer.text),true)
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
