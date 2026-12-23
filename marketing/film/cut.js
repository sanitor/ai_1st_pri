// The same agent index drives the session badge, the flight and the live desk.
const [gate,aisle,smiles,lake]=['live/gate.png','live/aisle.png','live/smiles.png','../lake.svg'].map(asset)
const thirdReady=Promise.all([ready,...[gate,aisle,smiles,lake].map(i=>i.decode())]).then(()=>true)
let time=0,badges
const appNames=['视频','今日新闻','购物商城']
const appIndex=()=>time<36?-1:time<37.95?0:time<39.55?1:time<40.75?2:time<41.32?0:time<41.84?1:2
function activeApp(){
 if(time<24.3||time>=50.65&&time<52.8)return '工作区'
 return appNames[appIndex()]||'访达'
}
function clockTime(){return time<20?'12':time<34?'14':time<44?'18':'19'}
const padFrame=i=>String(i).padStart(3,'0')+'.png'
async function nativeFrame(i,folder='slow'){
 const key=folder+i
 if(!shots.has(key)){
 const m=asset('../../apps/desktop/.godot/readme/'+folder+'/'+padFrame(i))
 await m.decode();shots.set(key,m)
 if(shots.size>10)shots.delete(shots.keys().next().value)
 }
 return shots.get(key)
}
function entrance(){
 const n=time
 if(n<1.6){
 const r=ease(.08,1.58,n)
 still(gate,0,.50+.06*r,.54-.16*r,1.04+.34*r)
 glow(W*(V?.5:.503),H*(V?.36:.35),95,'#53fe9730')
 }else{
 const i=n<3.68?0:n<4.93?1:2
 const start=[1.6,3.68,4.93][i],end=[3.68,4.93,6][i],k=(n-start)/(end-start)
 const x=i===0?lerp(V?.2:.4,V?.792:.63,ease(.18,.68,k)):i===1?.59+.07*k:.713-.07*k
 still(i?aisle:gate,i===2||!i?1:0,x,i===2?.59:.47+.024*Math.sin(n*6),1.06+.16*k)
 for(const at of [3.68,4.93]){
 const p=(n-at)/.19
 if(Math.abs(p)<1){
 const x=W*(.5-p*2.4),w=W*.89,g=c.createLinearGradient(x-w,0,x+w,0)
 ;['#111b2400','#111b24fa','#101822','#101822f9','#111b2400'].forEach((s,i)=>g.addColorStop(i/4,s))
 box(x-w,0,2*w,H,0,g)
 }
 }
 }
 fade(1-ease(0,.17,n),()=>box(0,0,W,H,0,'#101923'))
}
const stride=(deskBottom-42-194)/5
const badgeY=i=>164+stride*(i+.63)
const burst=i=>time-20.45-[0,.75,1.21,1.61,1.98][i]
function activeList(h){
 box(10,124,bar-20,34,7,'#313133','#404043')
 label('▤   Local Mac     /     进行中   5',21,141,16,white,600)
 for(let i=0;i<5;i++){
 const y=badgeY(i),[name,branch,job]=work[i]
 if(i===1)box(11,y-stride*.59,bar-22,stride*.91,9,'#39393c')
 fade(1-ease(0,.2,burst(i))+ease(.6,.95,burst(i)),()=>{
 label(name,23,y-42,20,white,660)
 label(branch,103,y-42,15,gray)
 label(job,87,y,17,white,500)
 oval(bar-30,y,4,4,orange)
 })
 fade(1-ease(0,.26,burst(i)),()=>{
 oval(49,y,21,21,['#617b66','#497bb0','#a06b79','#976238','#69639d'][i])
 clip(29,y-20,40,40,20,()=>c.drawImage(badges,83,55+322*i,162,162,29,y-20,40,40))
 })
 }
 label('⚙    设置                         18 个项目',22,h-17,14,gray)
}
const ratio=(deskH-26)/1664
function strip(){c.drawImage(student,W-2-student.width*ratio,54,student.width*ratio,1664*ratio)}
function flight(){
 t=15
 const z=1+(V?.92:1.46)*(1-ease(20.96,21.88,time))
 focusAt(142,42+badgeY(0),z,()=>{
 mac()
 fade(1-ease(24.05,24.72,time),()=>workspace())
 dockBar()
 fade(.46*ease(20,20.6,time)*(1-ease(23.82,24.55,time)),()=>box(bar+19,42,W-bar-38,deskBottom-42,10,'#050911'))
 for(let i=0;i<5;i++){
 const u=burst(i),appear=ease(0,.32,u),k=ease(.52,1.62,u)
 if(!appear)continue
 const y0=42+badgeY(i),x0=(V?6:19)+49+(V?40:0)*appear
 const sy=28+i*322+(i?0:22),sh=i?322:300
 const arc=Math.sin(pi*k),x=lerp(x0,W-2-122*ratio,k),y=lerp(y0,54+(sy+sh/2)*ratio,k)-arc*(V?51:39)
 const scale=lerp((V?.65:.34)*appear,ratio,k)*(1+.49*arc)
 if(!i)fade(ease(23.68,24.2,time),()=>c.drawImage(student,0,0,244,50,W-2-244*ratio,54,244*ratio,50*ratio))
 glow(x,y,scale*212,'#ffda8866')
 fade(appear,()=>c.drawImage(student,0,sy,244,sh,x-122*scale,y-sh*.5*scale,244*scale,sh*scale))
 }
 })
}
const beats=[26.4,27.53,29.12,29.82,30.4,30.89,31.72,32.05,32.33,32.57,32.77,32.94]
async function wardrobe(){
 const n=time
 if(n<26.4){t=18+(n-25)*1.5;actress();return}
 if(n>=28.4&&n<29.12){still(smiles,0,.535,.46,1+.22*(n-28.4));return}
 if(n>=31.28&&n<31.72){still(sun,1,.519,.45,1.29-.44*(n-31.28));return}
 if(n>=33.22){still(smiles,1,.46,.44,1.24-.18*(n-33.22));return}
 const i=beats.findLastIndex(s=>s<=n),d=n-beats[i]
 const [kid,panel]=await Promise.all([nativeFrame(10*i+Math.floor(d*20)%10,'outfits'),nativeFrame(200+i,'outfits')])
 t=33
 mac();box(0,0,W,H,0,'#101d34a6')
 const jump=Math.sin(pi*clamp(d/.14))
 const sz=V?2.42:2.18,x=V?W/2:W*.69,y=V?H*.66:H*.51
 glow(x,y,540,'#ffdfa883')
 if(i===2||i===3){
 const ed=await nativeFrame(218+i,'outfits'),w=V?815:766
 shadow(()=>c.drawImage(ed,V?42:36,V?102:174,w,w*624/896))
 }else{
 const w=Math.min(V?534:604,(V?606:802)*panel.width/panel.height)
 const left=V?W/2-w/2:445-w/2,top=V?38:49
 shadow(()=>c.drawImage(panel,left,top,w,w*panel.height/panel.width))
 }
 group(x,y-13*jump,sz*(1+.038*jump),0,()=>c.drawImage(kid,-122,-161))
}
function choices(){
 const x=W*.44,y=H*.44
 appNames.forEach((name,i)=>{
 const a=x+(i-1)*(V?198:253)
 group(a,y,2*ease(34.46+i*.09,34.8+i*.09,time)+.24,0,()=>{
 if(i===2)bagIcon(0,0,1)
 else {
 box(-26,-26,52,52,12,i?'#e84747':'#473ed8')
 if(i)label('报',0,0,34,'white',800,44,'center')
 else path('M-8 -13L14 0L-8 13Z','white')
 }
 })
 text(name,a,y+90,26,'white',680,'center')
 })
 pointer(lerp(x+112,x-(V?192:246),ease(34.86,35.88,time)),lerp(y+185,y+13,ease(34.86,35.88,time)),ease(35.87,35.96,time))
}
function dayOff(id){
 const w=W-244*ratio-54,x=27,top=62,h=deskBottom-top-10
 clip(x,top,w,h,18,()=>group(x,top,1,0,()=>{
 box(0,0,w,h,0,id?'#fffefa':'#18202a')
 signals(23,24)
 if(!id){
 label('视频     /     正在播放',w/2,25,19,white,620,380,'center')
 const height=V?812:h-126
 clip(0,54,w,height,0,()=>{
 const r=Math.max(height/640,w/1280)*1.14
 c.drawImage(lake,(w-1280*r)*(V?.015+.19*ease(36,38,time):.24+.092*(time-36)),54+(height-640*r)*.5,1280*r,640*r)
 box(0,height-40,w,96,0,gradient(height-40,height+54,'#12142000','#121420d9'))
 label('Ⅱ      00:0'+Math.floor(time-34)+'   /   03:26',35,height+9,20)
 box(27,height+37,w-54,4,2,'#ffffff60')
 box(27,height+37,64+26*(time-36),4,2,'#f9c855')
 })
 label('周末骑行  |  沿着湖边，一直骑到日落',28,height+93,26,white,670,w-56)
 if(V){
 label('接下来播放',28,1010,24,gray)
 for(let j=0;j<2;j++){
 photo(j?3:2,28,1054+155*j,130)
 label(j?'露营的一天':'带相机去散步',189,1117+155*j,25)
 }
 }
 }else{
 const ink='#1a232d'
 label('今日新闻',35,92,44,ink,820)
 label('推荐     关注     科技     城市     生活',37,162,24,'#be4335',680)
 clip(0,197,w,h-197,0,()=>{
 const headlines=['城市滨水步道周末开放，全长 18 公里','今年秋天，大家又开始用相机了','首届城市露营节本周五开幕','开源社区发布新一代开发工具','独立咖啡店，正在走进社区','周末短途旅行热度持续攀升','骑行成为年轻人的通勤新选择']
 const rw=V?188:170
 headlines.forEach((title,i)=>{
 const y=202+i*rw-315*ease(38.15,39.62,time)
 box(30,y,w-60,1,0,'#ddd')
 photo([0,2,3,15,9,10,4][i],w-rw,y+15,rw-30)
 if(V&&title.length>10){
 label(title.slice(0,10),31,y+48,29,ink,680,w-rw-45)
 label(title.slice(10),31,y+87,29,ink,680)
 }else label(title,31,y+56,34,ink,680,w-rw-45)
 label('生活周刊     ·     '+(i+1)+' 小时前',32,y+rw-41,19,'#888')
 })
 })
 }
 }))
}
async function third(sec){
 time=sec
 if(!badges)badges=await nativeFrame(0)
 if(sec>=6&&sec<20)return film(sec-6)
 if(sec>=44&&sec<55.5)return film(20.2+sec-44)
 if(sec>=55.5&&sec<57.3)return film(38.5+sec-55.5)
 if(sec>=57.3)return film(42.3+sec-57.3)
 c.setTransform(1.2,0,0,1.2,0,0);c.lineJoin=c.lineCap='round';c.imageSmoothingQuality='high'
 box(0,0,W,H,0,'#131926')
 if(sec<6)return entrance()
 if(sec<25){student=await nativeFrame(Math.floor((sec-20)*20));return flight()}
 if(sec<34.5)return wardrobe()
 if(sec>=40.32&&sec<40.75){still(smiles,0,.536,.445,1.46-.42*(sec-40.32));return}
 student=await nativeFrame(350+Math.floor((sec-34.5)*20))
 const app=appIndex()
 t=app===2?35.73+(sec<41?sec-39.55:1.04+.64*(sec-41.84)):34
 mac()
 if(app<0)choices()
 else if(app<2)dayOff(app)
 else store()
 dockBar();strip()
}
