const canvas=document.querySelector("canvas"),c=canvas.getContext("2d",{alpha:false})
const V=location.search.includes("portrait"),W=V?900:1600,H=V?1600:900,pi=Math.PI
canvas.width=W*1.2;canvas.height=H*1.2
let t,student
const icon=new Image(); icon.src="../../apps/desktop/classroom.svg"
const clamp=x=>Math.max(0,Math.min(1,x)), lerp=(x,y,k)=>x+(y-x)*k
function ease(a,b,u=t){const x=clamp((u-a)/(b-a));return x*x*(3-2*x)}
function phase(a,b,d,e){return ease(a,b)-ease(d,e)}
function group(x,y,s,r,fn){c.save();c.translate(x,y);c.scale(s,s);c.rotate(r);fn();c.restore()}
function fade(k,fn){if(k>0){c.save();c.globalAlpha*=clamp(k);fn();c.restore()}}
function cam(x,y,s,r,fn){group(W/2,H/2,s,r,()=>{c.translate(-x,-y);fn()})}
function gradient(y,end,...cols){let g=c.createLinearGradient(0,y,0,end);cols.forEach((k,i)=>g.addColorStop(i/(cols.length-1),k));return g}
function glow(x,y,r,col){let g=c.createRadialGradient(x,y,0,x,y,r);g.addColorStop(0,col);g.addColorStop(1,'transparent');box(x-r,y-r,r*2,r*2,0,g)}
function paint(f,l,w,p){if(f){c.fillStyle=f;p?c.fill(p):c.fill()}if(l){c.strokeStyle=l;c.lineWidth=w;p?c.stroke(p):c.stroke()}}
function box(x,y,w,h,r,f,l,d=1){c.beginPath();c.roundRect(x,y,w,h,r);paint(f,l,d)}
function oval(x,y,a,b,f,l,w=1,r=0){c.beginPath();c.ellipse(x,y,a,b,r,0,pi*2);paint(f,l,w)}
function path(p,f,l,w=1){paint(f,l,w,new Path2D(p))}
function line(p,l,w=2){path(p,null,l,w)}
function text(s,x,y,px,color,weight=600,align='left',width=2000){c.fillStyle=color;c.font=weight+' '+px+'px "PingFang SC","Avenir Next",sans-serif';c.textBaseline="middle";c.textAlign=align;c.fillText(s,x,y,width)}
function shadow(fn,n=40){c.save();c.shadowOffsetY=n*.35;c.shadowBlur=n;c.shadowColor='#0d1f3959';fn();c.restore()}
function pointer(x,y,click=0){
 group(x,y,1-.13*click,0,()=>{
 if(click)oval(2,3,19,19,null,'#fed354',3)
 path("M0 0L1 30 9 23 15 35 22 32 16 20 27 20Z","#152631","#fff",2)
 })
}
const shots=new Map()
