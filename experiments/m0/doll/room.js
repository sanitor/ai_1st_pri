const labels={idle:'空闲',working:'工作中',waiting_user:'等待确认',completed:'已完成',failed:'失败'}
const sessions=[
  {id:'blue',name:'Codex',task:'修复登录页布局',skin:{hair:1,shirt:1,face:0,pants:1,shoes:1},
    notes:{working:'正在调整窄屏布局。',waiting_user:'手机上也显示侧栏吗？',completed:'窄屏布局已修复。',failed:'截图对比没有通过。'}},
  {id:'olive',name:'Claude Code',task:'补充搜索测试',skin:{hair:0,shirt:0,face:0,pants:0,shoes:0},
    notes:{working:'正在跑搜索用例。',waiting_user:'要包含空关键词吗？',completed:'搜索测试全部通过。',failed:'有两条用例失败了。'}}
]
const desktop=document.querySelector('#desktop')
const auto=document.querySelector('#auto')
const seats=new Map()
let timer
function makeSeat(session){
  const info=document.createElement('div')
  info.className='info'
  info.style.setProperty('--tone',session.id==='blue'?'#8caac0':'#aca044')
  info.innerHTML='<div class="line"><h2></h2><output></output></div><p></p><nav></nav>'
  info.querySelector('h2').textContent=session.name
  info.querySelector('p').textContent=session.task
  document.querySelector('#controls').append(info)
  const seat=document.createElement('div')
  seat.className='seat'
  seat.innerHTML='<div class="note"><b></b><span></span></div><button class="person" aria-pressed="false"><canvas width="440" height="660"></canvas></button>'
  desktop.append(seat)
  const person=seat.querySelector('button')
  person.onclick=()=>person.setAttribute('aria-pressed',seat.classList.toggle('pinned'))
  const ctx=seat.querySelector('canvas').getContext('2d')
  const player=new Player((key,blink)=>paint(ctx,session.skin,key,blink))
  const choices=new Map()
  for(const [key,label] of Object.entries(labels)){
    const button=document.createElement('button')
    button.textContent=label
    button.onclick=()=>{demo(false);receive(session.id,key)}
    choices.set(key,button)
    info.querySelector('nav').append(button)
  }
  seats.set(session.id,{player,update(state){
    player.receive(state)
    seat.dataset.state=state
    seat.classList.toggle('attention',['waiting_user','completed','failed'].includes(state))
    seat.querySelector('b').textContent=session.name+' · '+labels[state]
    seat.querySelector('span').textContent=session.notes[state]??'等下一份任务。'
    person.setAttribute('aria-label',session.name+' '+session.task+' '+labels[state])
    info.querySelector('output').textContent=labels[state]
    for(const [key,button] of choices)button.setAttribute('aria-pressed',key===state)
  }})
}
function receive(id,state){
  if(!seats.has(id)||!Object.hasOwn(labels,state))return false
  seats.get(id).update(state)
  return true
}
// Alternate individual events to demonstrate independent, interruptible sessions.
const events=[['blue','working'],['olive','failed'],['blue','completed'],['olive','working'],
  ['blue','idle'],['olive','waiting_user'],['blue','working'],['olive','completed'],
  ['blue','waiting_user'],['olive','idle'],['olive','working']]
const successors={
  idle:['working'],working:['waiting_user','completed','failed'],
  waiting_user:['working','completed'],completed:['idle','working'],failed:['working','idle']
}
function pick(items){return items[Math.floor(Math.random()*items.length)]}
let cursor=0
function demo(run){
  clearInterval(timer)
  auto.setAttribute('aria-pressed',run)
  auto.textContent=run?'暂停演示':'自动演示'
  if(run)timer=setInterval(()=>{
    if(document.querySelector('#mode').value==='random'){
      const {id}=pick(sessions)
      return receive(id,pick(successors[seats.get(id).player.state]))
    }
    receive(...events[cursor])
    cursor=(cursor+1)%events.length
  },3600)
}
document.querySelector('#size').onchange=e=>desktop.style.setProperty('--height',e.target.value)
document.querySelector('#space').onclick=e=>{
  const on=e.target.getAttribute('aria-pressed')!=='true'
  desktop.style.setProperty('--overlap',on ? .16 : -.06)
  e.target.setAttribute('aria-pressed',on)
}
document.querySelector('#dark').onclick=e=>e.target.setAttribute('aria-pressed',desktop.classList.toggle('dark'))
loadArt().then(()=>{
  desktop.replaceChildren()
  sessions.forEach(makeSeat)
  receive('blue','waiting_user')
  receive('olive','working')
  document.querySelector('#mode').onchange=()=>demo(true)
  auto.onclick=()=>demo(auto.getAttribute('aria-pressed')!=='true')
  demo(!matchMedia('(prefers-reduced-motion: reduce)').matches)
}).catch(e=>desktop.textContent=e.message)
