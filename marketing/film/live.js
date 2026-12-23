// Fictional sessions and merchandise only. All filesystem paths are public system artwork or project assets.
const asset=url=>{let i=new Image();i.src=url;return i},local='../../dist/film-v2/'
const [morning,stress,sun,products]=['morning','reaction','afternoon','catalog'].map(k=>asset('live/'+k+'.png'))
const wall=asset(local+'mac.jpg'),dock=Array.from({length:13},(_,i)=>asset(local+'dock-'+i+'.png'))
const ready=Promise.all([morning,stress,sun,products,icon,wall,...dock].map(i=>i.decode())).then(()=>true)
const white='#f3f3f3',gray='#ababaf',mint='#57cb93',orange='#eaa243'
function label(s,x,y,n=16,col=white,b=450,max=1600,align='left'){text(s,x,y,n,col,b,align,max)}
function clip(x,y,w,h,r,draw){c.save();c.beginPath();c.roundRect(x,y,w,h,r);c.clip();draw();c.restore()}
function still(img,row,fx,fy,mag){
 const sh=img.height/2-8,sw=img.width
 const s=Math.max(W/sw,H/sh)*mag,bw=W/s,bh=H/s
 const sx=Math.min(sw-bw,Math.max(0,fx*sw-bw/2)),sy=Math.min(sh-bh,Math.max(0,fy*sh-bh/2))
 c.drawImage(img,sx,sy+row*img.height/2+4,bw,bh,0,0,W,H)
}
function actress(){
 if(t<2.65){
 const k=ease(.05,2.8)
 still(morning,0,.54+.016*k,.476-.062*k,1.008+.12*k)
 }else if(t<8.41){
 const k=ease(6.7,8.56)
 still(morning,1,.519,.443-.077*k,1.01+(V?.13:.36)*k)
 }else if(t<12){
 const k=ease(9.4,11.4)
 still(stress,0,.585-.02*k,.45+.03*k,1.17-.165*k)
 }else if(t<21){
 still(stress,1,.531,.45,1.125-.11*ease(18,20.2))
 }else if(t<34){
 const k=ease(29,32.42)
 still(sun,0,.546,.432+.06*k,(V?1.13:1.37)-(V?.126:.36)*k)
 }else still(sun,1,.519,.462,1.01+.122*ease(40,42))
 if(t>9&&t<12)fade(phase(9.58,9.96,11.01,11.19),()=>{
 const y=H-(V?287:109)
 box(0,y-115,W,460,0,gradient(y-115,y+124,'#10162200','#101622cc'))
 text('到底谁在给谁打工？',W/2,y,V?52:49,'#fffcf6',650,'center')
 })
}
const rowH=V?94:69
const deskTop=43,deskBottom=H-rowH-19,deskH=deskBottom-deskTop
const step=V?53:56,N=dock.length+2,dx=(W-N*step)/2,appX=dx+13.5*step,storeX=appX+step,dockY=H-rowH*.5-6
function bagIcon(x,y,s){
 group(x,y,s,0,()=>{
 box(-26,-26,52,52,13,gradient(-26,26,'#ff9232','#e22b22'))
 line('M-9 -5 V-10 A9 9 0 0 1 9 -10 V-5','#fff',3)
 path('M-15 -8H15L17 16H-17Z','#fff')
 line('M-7 3Q0 12 8 3','#ed512b',2)
 })
}
function mac(){
 const s=Math.max(W/wall.width,H/wall.height)
 c.drawImage(wall,(W-wall.width*s)/2,0,wall.width*s,wall.height*s)
 box(0,0,W,34,0,'#0b27464d')
 label('',19,16,20,'white',700)
 label(typeof third==='function'?activeApp():t>35.65?'购物商城':t>=32.4?'访达':'工作区',54,17,16,'white',700)
 label('文件     编辑     显示     窗口     帮助',149,17,15,'white',550)
 label('周一  09:'+(typeof third==='function'?clockTime():t>32?'18':t>18?'14':'12'),W-23,17,16,'white',550,172,'right')
 const x=W-145
 group(x,16,1,0,()=>{
 oval(0,0,6,6,null,white,2);line('M4 5L9 10',white,2)
 box(-88,-6,24,13,4,null,white,1);box(-86,-4,16,9,2,white);box(-62,-3,2,6,1,white)
 for(let k=0;k<3;k++){c.beginPath();c.arc(-32,7,3+5*k,-2.35,-.79);paint(null,white,3)}
 label('拼',-114,1,15)
 })
}
function dockBar(){
 const size=V?57:58
 const iX=t<16?appX:storeX
 let k=phase(12.38,13.22,13.68,14.03)+phase(35,35.48,35.63,36)
 const x=dx-12
 shadow(()=>box(x,dockY-33,W-x*2,66,21,'#ebedf186','#ffffff9e',1),18)
 for(let i=0;i<N;i++){
 let p=dx+(i+.5)*step,z=size+18*clamp(1-Math.abs(p-iX)/step)*k,y=dockY-(z-size)/2
 if(i<13)c.drawImage(dock[i],p-z/2,y-z/2,z,z)
 else if(i===13)c.drawImage(icon,p-z*.39,y-z*.39,z*.78,z*.78)
 else bagIcon(p,y,z/65)
 if(i===0||i===12||i===13&&t>14||i===14&&t>36)oval(p,dockY+28,2.5,2.5,'#14141a')
 }
 fade(k,()=>{
 box(iX-56,dockY-105,112,36,11,'#323236ec')
 text(t<16?'AI 一小':'购物商城',iX,dockY-87,19,white,620,'center')
 })
}
function signals(x,y){
 for(let j=0;j<3;j++)oval(x+j*20,y,6.5,6.5,['#ff5c56','#febc2e','#28c840'][j])
}
const work=[
 ['Atlas','route-search','地图搜索结果去重','修复地图检索超时'],
 ['Kite','checkout-tests','补齐订单回归测试','校验优惠券叠加规则'],
 ['Bloom','profile-layout','重构个人资料页','修复头像上传'],
 ['Dawn','data-migration','检查历史数据迁移','补全迁移脚本'],
 ['Pico','build-tools','修复 CI 构建失败','更新发布脚本'],
 ['Coast','ticket-api','优化搜索索引','复查接口变更'],
 ['Ripple','notifications','批量消息去重','检查推送重试'],
 ['Mango','order-service','订单导出支持筛选','对齐结算金额'],
 ['Cloud','billing-web','修复退款后余额','补充账单用例'],
 ['Paper','editor','支持文档拖放','修复复制格式'],
 ['Oasis','android-client','修复启动白屏','升级组件依赖'],
 ['Moon','analytics','更新报表字段','修复时区转换'],
 ['Fjord','desktop','调整窗口尺寸','检查未读提醒'],
 ['Quartz','sync','离线缓存同步','修复断线重连'],
 ['Kite','checkout-tests','补齐订单回归测试','校验优惠券叠加规则'],
 ['Atlas','route-search','地图搜索结果去重','修复地图检索超时'],
 ['Bloom','profile-layout','重构个人资料页','修复头像上传'],
 ['Dawn','data-migration','检查历史数据迁移','补全迁移脚本'],
 ['Pico','build-tools','修复 CI 构建失败','更新发布脚本'],
 ['Cloud','billing-web','修复退款后余额','补充账单用例'],
 ['Paper','editor','支持文档拖放','修复复制格式']
]
const bar=V?315:326
function sidebar(h,done){
 box(0,0,bar,h,0,'#262628')
 signals(22,23)
 box(99,16,19,14,3,null,gray,1.5);line('M106 17v12',gray,1)
 label('‹    ›',bar-64,22,24,gray)
 box(11,49,bar-24,32,7,'#353538')
 label('⌕   Search',23,65,16,gray)
 label('Projects',19,106,15,gray,600);label('≡    ⊞   +',bar-98,106,19,gray)
 box(10,124,bar-20,34,7,'#313133','#404043')
 label('▤   Local Mac',21,141,16,white,600);label('18',153,141,14,gray)
 if(typeof third==='function'&&t>=11.2&&t<19)return activeList(h)
 const offset=done?135:Math.round(14*135*ease(3.09,6.03))
 clip(0,164,bar,h-198,0,()=>{
 for(let [i,[name,branch,task,task2]] of work.entries()){
 const y=164+i*135-offset
 if(y<-10||y>h)continue
 const active=i===(done||t<4.3?1:14)
 box(21,y+12,15,11,2,null,'#e0a749',1.6);line('M21 '+(y+12)+'v-3h6l3 3','#e0a749')
 label(name,49,y+17,17,white,620)
 label('＋',bar-32,y+16,18,gray)
 if(active)box(10,y+33,bar-20,99,9,'#39393c','#47474d')
 oval(36,y+49,4,4,active&&done?mint:orange)
 label(branch,51,y+48,15,'#e0e0e6',540)
 label('fix/'+branch,51,y+68,13,gray)
 for(let j=0;j<2;j++){
 let py=y+92+24*j,ready=done&&active||(!active&&(i+j)%4===0)
 label(ready?'✓':'◌',42,py,14,ready?mint:'#f2bb4f')
 label(j?'✳':'◎',64,py,18,j?'#e1986b':'#ececee')
 label(j?task2:task,89,py,14,active?white:'#c1c1c5',450,150)
 label(j?'3m':'1m',bar-45,py,13,gray)
 }
 }
 box(bar-5,170+(h-295)*offset/(15*135),3,83,2,'#797979')
 })
 label('⚙    设置                         18 个项目',22,h-17,14,gray)
}
function diff(x,w,h){
 group(x,0,1,0,()=>{
 box(0,0,w,h,0,'#121213')
 box(0,0,1,h,0,'#434347')
 label('⑂   All Changes      ×',20,23,16)
 label('3 changed files vs origin/main',21,71,15,gray)
 label('Collapse all     ⊟    ⊞',21,107,15)
 for(let i=0;i<3;i++){
 let y=151+i*227
 box(0,y-19,w,41,0,'#1b1b1d')
 label(['src/checkout/total.ts','tests/discount.test.ts','tests/cart.test.ts'][i],16,y,15)
 label('+12',w-92,y,14,mint);label('−4',w-54,y,14,'#ec8d8d')
 const lines=i?['describe("checkout", () => {','  const total = calc(cart)','  expect(total).toBe(0)','  expect(total).toBe(98)','  expect(tax).toBe(8)','})']:['export function total(cart: Cart) {','  const { tax, coupon } = cart','  return coupon + tax','  const net = apply(cart, coupon)','  return addTax(net, tax)','}']
 lines.forEach((s,j)=>{
 let dy=y+43+j*25
 if(j>=2&&j<5)box(1,dy-12,w-1,25,0,j===2?'#4c1b1d':'#1a391f')
 label((i*8+j+6)+'  '+(j===2?'−':j===3||j===4?'+':''),12,dy,13,gray)
 c.font='14px Menlo';c.fillStyle=j===0?'#96b7eb':j===2?'#ffb3a7':j>=3?'#bdde9e':'#eecc9a';c.fillText(s,62,dy,w-68)
 })
 }
 })
}
function workspace(done=false){
 const x=V?6:19,y=42,w=W-2*x,h=deskBottom-y
 shadow(()=>box(x,y,w,h,15,'#151516'),26)
 clip(x,y,w,h,15,()=>group(x,y,1,0,()=>{
 sidebar(h,done)
 const cw=V?w-bar:487
 group(bar,0,1,0,()=>{
 box(0,0,cw,h,0,'#131314')
 box(8,5,215,35,8,'#2b2b2e')
 label('◎  补齐订单回归测试   ×',20,23,16)
 label('✳   优惠券叠加    +',240,23,15,gray)
 box(25,78,cw-46,86,17,'#28282a')
 label('请修复结算金额算错的问题，',44,105,19)
 label('补齐测试，跑完告诉我。',44,135,19)
 label('◎   Codex',26,208,20,white,650);label('AI Agent',142,208,15,gray)
 label('我找到了问题。优惠券抵扣后，',26,254,18)
 label('税额仍按原价计算。',26,285,18)
 label('✓   读过 3 个文件，搜索了 2 次',27,340,16,gray)
 label('✓   已修改 total.ts    +12   −4',27,377,16,gray)
 label('✓   已补充订单测试',27,414,16,gray)
 if(done){
 label('12 项测试全部通过',26,483,27,mint,680)
 label('确认后将提交本次修改。',26,527,17,'#d2d2d4')
 box(26,566,215,51,12,t>=28.46?mint:'#ececed')
 label(t>=28.46?'✓  已确认':'确认提交',133,591,20,'#16171d',650,200,'center')
 }else{
 label((t>=8.41&&t<11?'✓   单元测试通过':'◌   正在运行  npm test'+'.'.repeat(Math.floor(t*4)%4)),27,467,18,'#f3bc66')
 label('  tests/checkout.test.ts',26,508,16,gray)
 }
 let base=h-132
 box(19,base,cw-38,114,15,'#202022','#39393b')
 label('Ask anything, @ to mention files, / for commands',35,base+30,16,gray,450,cw-66)
 label('+    Full Access',37,base+85,15,'#e6b356')
 label('Codex    ⌄      ↑',cw-143,base+85,15)
 })
 if(!V){
 diff(bar+cw,424,h)
 const rx=bar+cw+424
 box(rx,0,w-rx,h,0,'#1c1c1e')
 label('⑂    fix/checkout-tests    ⌄',rx+17,70,16)
 label('FILES    3    ⌄',rx+17,127,15,gray)
 ;['total.ts','discount.test.ts','cart.test.ts'].forEach((s,i)=>{
 label('▣  '+s,rx+22,172+35*i,15)
 label('+'+[12,8,14][i],w-79,172+35*i,15,mint)
 label('M',w-36,172+35*i,15,orange)
 })
 }else clip(bar+2,714,w-bar-4,h-866,0,()=>group(0,712,1,0,()=>diff(bar,w-bar,h)))
 }))
}
const names=['轻量复古运动鞋','周末帆布托特包','复古便携相机','户外折叠椅','珊瑚橙运动手表','水洗蓝帆布包','无线降噪耳机','度假编织草帽','宽松春季衬衫','手作陶瓷杯','轻便登机箱','防晒太阳镜','真皮斜挎包','随行保温杯','奶油蘑菇台灯','机械键盘']
const price=[259,89,299,149,369,89,399,59,119,45,379,159,239,99,169,329]
function photo(id,x,y,w){
 const s=products.width/4
 c.drawImage(products,id%4*s+2,Math.floor(id/4)*s+2,s-4,s-4,x,y,w,w)
}
function store(){
 const top=37,h=deskBottom-top+6,red='#fa4a20',black='#282421'
 const cols=V?3:7,pad=V?25:50,gap=13,cw=(W-pad*2-(cols-1)*gap)/cols,rh=cw+88
 clip(0,top,W,h,11,()=>{
 box(0,top,W,h,0,'#f6f6f6')
 box(0,top,W,153,0,'#fff')
 signals(21,top+17)
 label('购物商城   /   首页',W/2,top+17,15,'#515151',520,300,'center')
 bagIcon(pad+27,top+75,1)
 label('购物商城',pad+65,top+75,34,red,800)
 const sw=V?349:608,sx=W/2-sw/2+39
 box(sx,top+51,sw,49,24,'#fff',red,2)
 label('⌕   搜索商品、品牌、店铺',sx+19,top+76,18,'#989594',420,sw-130)
 box(sx+sw-92,top+54,89,43,22,red)
 label('搜索',sx+sw-46,top+76,19,'#fff',670,90,'center')
 label('购物车  (3)',V?695:W-292,top+77,21,red,660)
 const tabs=['猜你喜欢','新品上架','服装','箱包','数码家电','居家','运动户外','美妆','食品','旅行']
 tabs.slice(0,V?6:10).forEach((s,i)=>label(s,pad+i*(V?137:141),top+131,19,i?black:red,i?550:750))
 box(pad,top+149,75,4,2,red)
 const order=[14,8,0,11,13,9,7,4,2,6,1,10,12,3,15,5,8,14,0,7,9,12,11,6,1,4,3,13,15,2,10,5,11]
 const mov=V?rh*2:rh*.94,scroll=mov*ease(36.05,38.16)
 clip(0,top+153,W,h-153,0,()=>{
 order.forEach((id,i)=>{
 const a=pad+i%cols*(cw+gap),b=top+174+Math.floor(i/cols)*rh-scroll
 if(b>deskBottom+6||b+rh<top+153)return
 box(a,b,cw,rh-12,13,'#fff')
 clip(a,b,cw,cw,11,()=>photo(id,a,b,cw))
 label(names[id],a+11,b+cw+20,V?21:17,black,590,cw-22)
 label('¥ '+price[id],a+11,b+cw+53,23,red,720)
 label(123+id*51+'人付款',a+cw-10,b+cw+54,13,'#838383',490,cw-97,'right')
 })
 })
 const bx=pad+(V?1:3)*(cw+gap)+cw*.52,by=top+174+rh*(V?3:1)-scroll+cw*.56
 if(t<38.44)pointer(bx+117*(1-ease(37.28,38.32)),by+31*Math.sin(t*4),phase(38.26,38.38,38.41,38.44))
 if(t>=38.44){
 const blue=t>=39.13&&t<39.95||t>=42.23
 const w=V?650:919,hh=V?918:489,x=(W-w)/2-(V?69:37),y=(H-hh)/2-(V?55:11)
 box(0,top,W,h,0,'#2d1d1566')
 shadow(()=>box(x,y,w,hh,22,'#fff'))
 let size=V?521:426
 clip(x+30,y+32,size,size,12,()=>photo(blue?5:1,x+30,y+32,size))
 const left=V?x+45:x+492,ty=V?y+587:y+90
 label('周末帆布托特包',left,ty,33,black,680)
 label('¥ 89.00',left,ty+56,34,red,750)
 label('包邮   ·   7 天无理由退货',left+154,ty+58,16,red,500)
 label('颜色分类',left,ty+120,19,'#737373')
 const u=left+69,v=ty+175
 for(let [z,color,swatch,on] of [[u,'芥末黄','#d99a27',!blue],[u+166,'湖蓝','#6388b1',blue]]){
 box(z-69,v-27,144,54,9,on?'#fff1ed':'#fafafa',on?red:'#dddddd',2)
 oval(z-42,v,14,14,swatch)
 label(color,z-13,v,22,on?red:black,580)
 }
 box(left,ty+235,345,56,27,red)
 label('加入购物车',left+172,ty+264,24,'#fff',650,300,'center')
 label('×',x+w-45,y+34,35,'#999')
 const k=ease(38.67,39.12)-ease(39.49,39.95)+ease(41.82,42.23)
 pointer(u+24+k*166,v+13,phase(39.02,39.13,39.19,39.24)+phase(39.83,39.95,40,40.1)+phase(42.14,42.23,42.29,42.38))
 }
 })
}
function focusAt(x,y,z,fn){
 const bound=(u,n)=>Math.max(n/(2*z),Math.min(n-n/(2*z),u))
 const close=t>=20.2&&t<26.65?ease(20.2,21.55):0
 const shift=close*(V?39:418)*(1-.61*ease(22.64,23.9))
 if(close){
   box(0,0,W,H,0,gradient(0,H,'#16171c','#363539','#17191c'))
   glow(W,H*.76,320,'#92694a48')
   box(W-shift,0,35, H,0,'#08090c')
   box(W-shift+35,0,4,H,0,'#babbc35c')
 }
 cam(bound(x,W)+shift/z,bound(y,H),z,0,fn)
}
function tasksScene(){
 const k=ease(3.04,4.06),pan=ease(4.82,6.29),flip=t>=8.41
 let z=flip?V?1.55:2.1:lerp(1,V?1.78:1.92,k)-(V?.39:.13)*pan
 let x=flip?bar+220:lerp(W/2,157,k)+pan*382
 let y=flip?552:H*.48-155*pan
 focusAt(x,y,z,()=>{
 mac();workspace();dockBar()
 if(flip){
 box(bar+36,596,392,78,13,'#302917','#9d804d')
 label('等待确认   ·   是否运行全部测试？',bar+55,636,21,'#ffce78')
 }
 pointer(bar-45+pan*230,254+220*ease(3,5.2))
 })
}
function desk(){
 const open=t<14,accept=t>=26.65&&t<29,shop=t>=35.64
 const a=(deskH-26)/1664,right=W-2,top=deskTop+11
 const x=right-121*a,y=top+514*a
 const checkX=(V?6:19)+bar+135,checkY=633
 const action=ease(11.22,13.19),z=ease(20.22,21.55),pan=ease(22.67,23.86)
 let scale=1,cx=W/2,cy=H/2
 if(open){scale=1+(V?2.2:3.14)*action;cx=lerp(cx,appX,action);cy=lerp(cy,dockY,action)}
 else if(t<18){
 let s=ease(14.5,15.67)-ease(16.54,17.91)
 scale=1+s*(V?1.1:1.4);cx=x;cy=top+320*a
 }else if(t<26.65){
 scale=1+(V?2.71:4.62)*z-(V?2.12:1.96)*pan
 cx=x;cy=y
 }else if(accept){
 let j=ease(26.66,27.34),f=ease(27.65,28.4)
 scale=1+j*(V?.46:1.16)+f*.52;cx=checkX+48;cy=lerp(524,586,f)
 }else if(t<35.64){
 let s=1-ease(32.46,34.63)
 scale=1+s*.49;cx=x;cy=deskTop+490*a
 }else if(t>=38.44){
 let f=phase(38.48,39,40.03,40.45)
 scale=1+(V?.13:.41)*f;cx=W/2;cy=H/2
 }
 focusAt(cx,cy,scale,()=>{
 mac()
 if(typeof third==='function'&&t>=20.2&&t<26.65){
 const save=t;t=38.15;store();t=save
 }else if(t<29)workspace(accept)
 if(shop)store()
 dockBar()
 if(open||t>=34.65&&!shop){
 let k=open?ease(11.28,13.29):ease(34.7,35.56)
 pointer(lerp(W*.38,open?appX:storeX,k),lerp(H*.48,dockY-12,k),phase(13.41,13.48,13.53,13.58)+phase(13.6,13.66,13.71,13.79)+phase(35.53,35.6,35.62,35.65))
 }
 if(open)return
 const num=typeof third==='function'?5:1+ease(15.5,16.3)+ease(32.4,33.16)+ease(33.18,33.89)+ease(33.94,34.7)
 // A gentle pullback from the result to the whole desktop keeps the physical screen edge visible.
 if(t>=20.2&&t<26.65){
 const show=phase(20.2,21.35,26.41,26.66)
 fade(show*.89,()=>box(0,0,W,H,0,'#070a14'))
 }
 for(let j=0;j<5;j++){
 let k=j===0?ease(14,14.52):clamp(num-j)
 if(j===0&&t>=20.2&&t<26.65)k*=1-ease(20.4,21.45)
 if(!k)continue
 let sy=j===0?0:28+j*322,sh=j===0?350:j===4?348:322
 fade(k,()=>c.drawImage(student,0,sy,student.width,sh,right-student.width*a+(1-k)*175*a,top+sy*a,student.width*a,sh*a))
 }
 if(t>=22.55&&t<26.65){
 const f=ease(22.55,23.63)
 fade(ease(22.55,22.85),()=>group(x+51*a-145*(1-f),y+33*a+129*(1-f),V?.77:.48,0,()=>pointer(0,0,phase(26.37,26.48,26.52,26.6))))
 }
 if(accept)pointer(checkX+53+67*(1-ease(27.3,28.43)),checkY+11-68*(1-ease(27.3,28.42)),phase(28.37,28.46,28.51,28.59))
 })
 if(t>=42.47)fade(ease(42.47,43.07),()=>{
 const y=V?860:472
 box(0,y,W,H-y,0,gradient(y,y+220,'#0d263100','#0d2631da','#0d2631'))
 c.drawImage(icon,69,y+138,82,82)
 label('AI 一小',174,y+181,43,'#fffbed',750)
 label('省下来的时间，归你。',69,y+277,V?65:67,'#fffbed',700)
 label('github.com/sanitor/ai_1st_pri',70,y+358,32,'#ffc981',640)
 label(typeof third==='function'?'情景演示   ·   入座转场、界面及提示音为影片设计':'情景演示   ·   项目、购物页及提示音为影片设计',70,y+404,21,'#cee0e4')
 })
}
async function film(sec){
 t=sec
 if(t>=14&&t<45){
 const i=Math.min(619,Math.floor((t-14)*20))
 if(!shots.has(i)){
 const m=asset('../../apps/desktop/.godot/readme/slow/'+String(i).padStart(3,'0')+'.png')
 await m.decode();shots.set(i,m);if(shots.size>4)shots.delete(shots.keys().next().value)
 }
 student=shots.get(i)
 }
 c.setTransform(1.2,0,0,1.2,0,0);c.lineJoin=c.lineCap='round';c.imageSmoothingQuality='high'
 box(0,0,W,H,0,'#12151d')
 if(t<2.65||t>=6.83&&t<8.41||t>=9.38&&t<11.2||t>=18&&t<20.2||t>=29&&t<32.4||t>=40.45&&t<41.9)actress()
 else if(t<11.2)tasksScene()
 else desk()
 fade(1-ease(0,.27)+ease(44.82,45),()=>box(0,0,W,H,0,'#131926'))
}
