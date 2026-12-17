// Offline build step. The Flutter app needs only the resulting atlas and rig.
const fs=require('node:fs'),path=require('node:path'),os=require('node:os')
const {execFileSync}=require('node:child_process')
const dir=fs.mkdtempSync(path.join(os.tmpdir(),'classroom-'))
const dest=path.resolve(__dirname,'../assets/classroom')
async function bake(){
  await loadArt()
  const atlas=document.createElement('canvas'),canvas=document.createElement('canvas')
  atlas.width=atlas.height=4096
  canvas.width=286;canvas.height=429
  const a=atlas.getContext('2d'),c=canvas.getContext('2d',{willReadFrequently:true})
  c.scale(.65,.65)
  const layers={},known=new Map(),masks={}
  // Each layer is sampled in seat coordinates, including its transparent margins.
  const sample=document.createElement('canvas')
  sample.width=36;sample.height=54
  const sampler=sample.getContext('2d',{willReadFrequently:true})
  let x=0,y=0,h=0
  function capture(name){
    const pixels=c.getImageData(0,0,286,429).data
    let l=286,t=429,r=-1,b=-1
    for(let i=3;i<pixels.length;i+=4)if(pixels[i]){
      const u=(i>>2)%286,v=Math.floor((i>>2)/286)
      l=Math.min(l,u);r=Math.max(r,u);t=Math.min(t,v);b=Math.max(b,v)
    }
    if(r>=0){
      const w=r-l+1,height=b-t+1
      const hash=canvas.toDataURL()
      if(!known.has(hash)){
        if(x+w+2>4096){x=0;y+=h+4;h=0}
        if(y+height>4096)throw Error('atlas overflow')
        a.drawImage(canvas,l,t,w,height,x,y,w,height)
        sampler.clearRect(0,0,36,54)
        sampler.imageSmoothingQuality='high'
        sampler.drawImage(canvas,0,0,36,54)
        const rgba=sampler.getImageData(0,0,36,54).data
        const spans=[]
        for(let row=0;row<54;row++){
          let start=-1
          for(let col=0;col<=36;col++){
            const filled=col<36&&rgba[(row*36+col)*4+3]>=24
            if(filled&&start<0)start=col
            if(!filled&&start>=0){spans.push(row,start,col);start=-1}
          }
        }
        masks[x+','+y]=spans
        known.set(hash,[x,y,w,height,l,t])
        h=Math.max(h,height);x+=w+4
      }
      layers[name]=known.get(hash)
    }
    c.clearRect(0,0,440,660)
  }
  for(const key in poses)for(const blink of [false,true]){
    if(blink&&!['idle','up'].includes(key))continue
    for(let i=0;i<3;i++)for(let face=0;face<3;face++){
      const skin={shirt:i,hair:i,pants:i%2,shoes:i%2,face}
      paint(c,skin,key,blink,part=>{
        if(part==='head')capture('head/'+key+'/'+i+'/'+face+'/'+Number(blink))
        else if(!face&&!blink)capture(part+'/'+key+'/'+skin[part])
        else c.clearRect(0,0,440,660)
      })
      if(!face&&!i&&!blink)capture('hands/'+key)
    }
  }
  // Compile the macOS icon from the same rig as the classroom.
  const icons={}
  for(const size of [16,32,64,128,256,512,1024]){
    const icon=document.createElement('canvas')
    icon.width=icon.height=size
    const ctx=icon.getContext('2d')
    ctx.scale(size/440,size/440)
    ctx.beginPath()
    ctx.roundRect(38,38,364,364,84)
    const paper=ctx.createLinearGradient(0,38,0,402)
    paper.addColorStop(0,'#fff6d3')
    paper.addColorStop(1,'#e8aa59')
    ctx.fillStyle=paper
    ctx.fill()
    ctx.clip()
    const student=document.createElement('canvas')
    student.width=440;student.height=660
    paint(student.getContext('2d'),{shirt:1,hair:1,pants:1,shoes:1,face:0},'up',false)
    ctx.drawImage(student,38,78,388,582)
    icons[size]=icon.toDataURL().split(',')[1]
  }
  document.body.textContent=JSON.stringify({icons,png:atlas.toDataURL().split(',')[1],rig:{layers,actions,branches,masks}})
}
try{
  for(const folder of ['doll','heads'])fs.cpSync(path.resolve(__dirname,'../../m0',folder),path.join(dir,folder),{recursive:true})
  const html=path.join(dir,'doll/export.html')
  fs.writeFileSync(html,`<body><script src="../heads/head.js"></script><script src="rig.js"></script><script src="render.js"></script><script>(${bake})().catch(e=>document.body.textContent=e.message)</script>`)
  const output=execFileSync(process.env.CHROME||'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
    ['--headless','--disable-gpu','--allow-file-access-from-files','--user-data-dir='+dir+'/profile','--virtual-time-budget=10000','--dump-dom','file://'+html],
    {encoding:'utf8',maxBuffer:50e6})
  const {png,rig,icons}=JSON.parse(output.split('<body>')[1].split('</body>')[0])
  for(const [size,icon] of Object.entries(icons)){
    const file=path.resolve(__dirname,'../macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_'+size+'.png')
    fs.writeFileSync(file,Buffer.from(icon,'base64'))
  }
  fs.writeFileSync(path.join(dest,'atlas.png'),Buffer.from(png,'base64'))
  fs.writeFileSync(path.join(dest,'rig.json'),JSON.stringify(rig))
}finally{fs.rmSync(dir,{recursive:true,force:true})}
