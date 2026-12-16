// Head view, chin x/y, elbow and wrist on viewer's left, then right.
const resting=[330,374,292,385]
const poses={
  down:[1,220,301,[107,366,138,382],resting],
  left:[1,220,301,[107,366,125,379],resting],
  right:[1,220,301,[107,366,149,386],resting],
  look:[0,220,286,[107,366,138,382],resting],
  lowerPen:[0,220,286,[108,374,156,395],resting],
  release:[0,215,287,[113,375,140,329],resting],
  put:[0,220,286,[106,368,143,393],resting],
  free:[0,220,286,[104,372,139,342],resting],
  raise:[0,220,286,[91,349,65,288],resting],
  up:[0,220,286,[101,238,60,174],resting],
  idle:[3,191,297,[122,365,162,296],resting],
  book:[0,220,286,[96,377,112,366],[344,377,328,366]],
  done:[0,220,285,[96,367,109,329],[344,367,331,329]],
  tired:[2,208,366,[114,382,202,390],[327,379,206,384]],
  failed:[2,208,383,[114,382,202,390],[327,379,206,384]]
}
const actions={
  idle:[['idle',2000],['idle',145,true],['idle',1080]],
  working:[['left',210],['down',180],['right',250],['down',170],['right',200],['down',430]],
  waiting_user:[['up',1560],['up',120,true],['up',980]],
  completed:[['book',450],['done',2900]],
  failed:[['tired',720],['failed',3200]]
}
// Each branch starts at the shared resting pose. Retrace only as far as
// the common ancestor when an event interrupts an unfinished gesture.
const branches=[
  ['put','release','idle'],
  ['put','lowerPen','look','down'],
  ['put','free','raise','up'],
  ['put','book','done'],
  ['put','tired','failed']
]
function route(from,to){
  const path=key=>{
    if(key==='left'||key==='right')key='down'
    const branch=branches.find(b=>b.includes(key))
    return branch.slice(0,branch.indexOf(key)+1)
  }
  const a=path(from),b=path(to)
  while(a.length>1&&b.length>1&&a[1]===b[1]){
    a.shift()
    b.shift()
  }
  return [...a.reverse(),...b.slice(1)].slice(1,-1)
}
class Player {
  constructor(draw){this.draw=draw}
  // Snapshots may arrive more often than the animation advances.
  receive(state){
    if(this.state!==state)this.set(state)
  }
  set(state,auto=false){
    if(!Object.hasOwn(actions,state)) throw Error(state)
    clearTimeout(this.timer)
    const path=this.key && state!==this.state ?
      route(this.key,actions[state][0][0]) : []
    this.state=state
    this.auto=auto
    this.intro=path.length
    this.frames=[...path.map(key=>[key,130]),...actions[state]]
    this.index=0
    this.play(true)
  }
  play(run){
    clearTimeout(this.timer)
    const [key,ms,blink]=this.frames[this.index]
    this.key=key
    this.running=run
    this.draw(key,blink)
    if(run)this.timer=setTimeout(()=>this.next(true),ms)
  }
  next(run=false){
    if(++this.index===this.frames.length){
      if(this.auto && run){
        const order=Object.keys(actions)
        return this.set(order[(order.indexOf(this.state)+1)%order.length],true)
      }
      this.index=["completed","failed"].includes(this.state)?this.frames.length-1:this.intro
    }
    this.play(run)
  }
}
