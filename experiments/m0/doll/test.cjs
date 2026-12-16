const assert = require('node:assert/strict')
const fs = require('node:fs')
const vm = require('node:vm')
const {Player, actions, poses} = vm.runInNewContext(
  fs.readFileSync(__dirname+'/rig.js','utf8')+'\n;({Player,actions,poses})',
  {setTimeout:()=>1,clearTimeout:()=>{}})
const states=Object.keys(actions)
const a=new Player(key=>assert.ok(poses[key],key))
const b=new Player(()=>{})
b.set('idle')
for(const from of states)for(const to of states){
  a.set(from)
  a.next()
  a.set(to)
  for(let i=0;i<a.frames.length*2;i++)a.next()
  assert.equal(a.state,to)
  assert.ok(actions[to].some(([key])=>key===a.key))
  assert.equal(b.key,'idle')
}
a.set('idle',true)
const visited=new Set()
for(let i=0;i<100;i++){visited.add(a.state);a.next(true)}
assert.equal(visited.size,states.length)
console.log('25 state pairs, independent players and autoplay passed')
for(const [state,key] of [['completed','done'],['failed','failed']]){
  a.set(state)
  for(let i=0;i<a.frames.length;i++)a.next()
  assert.equal(a.key,key)
  a.next()
  assert.equal(a.key,key)
}
for(const [key,[view,x,y,...arms]] of Object.entries(poses)){
  assert.ok([0,1,2,3].includes(view))
  assert.equal(arms.length,2)
  for(const arm of arms){
    assert.equal(arm.length,4)
    assert.ok([x,y,...arm].every(Number.isFinite),key)
  }
}
function transition(from,to){
  a.set(from)
  for(let i=1;i<a.frames.length;i++)a.next()
  a.set(to)
  return a.frames.slice(0,a.intro).map(([name])=>name).join(',')
}
assert.equal(transition('idle','working'),'release,put,lowerPen,look')
assert.equal(transition('working','waiting_user'),'look,lowerPen,put,free,raise')
assert.equal(transition('waiting_user','idle'),'raise,free,put,release')
for(const stroke of ['left','right']){
  assert.deepEqual(poses[stroke][3].slice(0,2),poses.down[3].slice(0,2))
  assert.deepEqual(poses[stroke].slice(0,3),poses.down.slice(0,3))
}

// Compare the shirt outline before hands, heads and props occlude its edges.
const drawing=new Proxy({}, {get:(obj,key)=>obj[key]??(()=>{})})
const {paint}=vm.runInNewContext(fs.readFileSync(__dirname+'/render.js','utf8')+'\n;({paint})',{
  poses,Image:class {}, Path2D:class {constructor(path){this.path=path}},
  document:{createElement:()=>({getContext:()=>drawing})},head:()=>{}
})
const neutral='M98 334 C120 289 143 264 186 255'
const rightShoulder='H254 C297 264 320 289 342 334'
for(const key of Object.keys(poses)){
  const paths=[]
  drawing.stroke=p=>{if(p)paths.push(p.path)}
  paint(drawing,{hair:0,face:0,shirt:0,pants:0,shoes:0},key)
  const shirt=paths.find(path=>path.includes(rightShoulder))
  assert.ok(shirt,key)
  assert.equal(shirt.startsWith(neutral),key!=='up',key)
}
console.log('Shoulder anchors passed for all poses')
const interrupted=new Player(()=>{})
interrupted.receive('working')
interrupted.receive('waiting_user')
while(interrupted.key!=='raise' && interrupted.index<interrupted.frames.length-1)interrupted.next()
assert.equal(interrupted.key,'raise')
interrupted.receive('waiting_user')
assert.equal(interrupted.key,'raise')
interrupted.receive('working')
assert.deepEqual(Array.from(interrupted.frames.slice(0,interrupted.intro),f=>f[0]),['free','put','lowerPen','look'])
console.log('Interrupted gestures and repeated snapshots passed')
