const titles={idle:'空闲',working:'工作中',waiting_user:'等待确认',completed:'已完成',failed:'已中断'}
const providers={codex:'Codex',claude:'Claude Code','claude-code':'Claude Code',omp:'OMP',pi:'Pi'}
const grid=document.querySelector('section'),notice=document.querySelector('#notice')
const statusLine=document.querySelector('output'),empty=document.querySelector('#empty')
const filters=[...document.querySelectorAll('nav button')]
const names=filters.map(button=>button.textContent)
const seats=new Map()
let selected=0,busy=false,offline=false,opening=false,timer
const headers={'X-Classroom':'1'}
function show(){
  const counts=[0,0,0,0]
  for(const {el,row} of seats.values()){
    const matches=[true,row.linked&&row.attention,row.linked&&row.state==='working',!row.linked]
    matches.forEach((match,i)=>{if(match)counts[i]++})
    el.hidden=!matches[selected]
    el.disabled=!row.linked||offline
  }
  filters.forEach((button,i)=>{
    button.textContent=names[i]+' '+counts[i]
    button.setAttribute('aria-pressed',i===selected)
  })
  empty.hidden=counts[selected]>0
  empty.textContent=offline?'暂时无法连接 Orca':selected?'此分类下暂无会话':'Orca 暂无 Agent 会话'
}
filters.forEach((button,i)=>button.onclick=()=>{selected=i;show()})
async function openPane(id){
  if(opening||offline)return
  opening=true
  notice.textContent='正在定位终端…'
  try{
    const response=await fetch('/focus/'+id,{method:'POST',headers})
    notice.textContent=response.ok?'已切换到对应终端。':'无法定位该终端，正在重新读取会话。'
    if(!response.ok)refresh()
  }catch{notice.textContent='本地服务不可用。'}
  finally{opening=false}
}
function create(row){
  const el=document.querySelector('template').content.firstElementChild.cloneNode(true)
  const ctx=el.querySelector('canvas').getContext('2d')
  const variant=row.agent==='codex'?1:row.agent==='omp'?0:2
  const skin={hair:variant,shirt:variant,face:0,pants:variant%2,shoes:variant%2}
  const player=new Player((key,blink)=>paint(ctx,skin,key,blink))
  el.onclick=()=>openPane(row.id)
  grid.append(el)
  return {player,el}
}
function reconcile(rows){
  const seen=new Set()
  for(const row of rows){
    seen.add(row.id)
    if(!seats.has(row.id))seats.set(row.id,create(row))
    const seat=seats.get(row.id)
    seat.row=row
    const {player,el}=seat
    const label=(providers[row.agent]||row.agent)+' · '+row.id.slice(0,4)
    el.querySelector('strong').textContent=label
    el.querySelector('span').textContent=row.workspace
    el.title=row.workspace
    el.querySelector('small').textContent=row.linked?titles[row.state]:'未连接'
    el.dataset.state=row.linked?row.state:'offline'
    el.dataset.attention=row.linked&&row.attention
    player.receive(row.linked?row.state:'idle')
  }
  for(const [id,seat] of seats)if(!seen.has(id)){
    clearTimeout(seat.player.timer)
    seat.el.remove()
    seats.delete(id)
  }
  show()
}
async function refresh(){
  if(busy)return
  clearTimeout(timer)
  busy=true
  try{
    const response=await fetch('/sessions',{headers})
    if(!response.ok)throw Error()
    const rows=await response.json()
    offline=false
    reconcile(rows)
    statusLine.textContent='Orca · '+new Date().toLocaleTimeString('zh-CN',{hour12:false})+' 更新'
  }catch{
    offline=true
    statusLine.textContent='连接中断 · 保留上次画面，稍后重试'
    show()
  }finally{
    busy=false
    if(!document.hidden)timer=setTimeout(refresh,offline?5000:2500)
  }
}
document.addEventListener('visibilitychange',()=>{if(document.hidden)clearTimeout(timer);else if(ready)refresh()})
let ready=false
loadArt(new URL('/doll/',location.href)).then(()=>{
  ready=true
  document.querySelector('#refresh').onclick=refresh
  refresh()
}).catch(()=>{empty.textContent='角色素材加载失败，请刷新页面。'})
