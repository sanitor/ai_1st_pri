// Run with playwright-core and a local Chromium executable. Only reads fictional assets.
const fs=require('node:fs'),path=require('node:path'), {spawn}=require('node:child_process')
const {once}=require('node:events')
const {chromium}=require('playwright-core')
const out=path.resolve(__dirname,'../../dist/film-v3')
fs.mkdirSync(out,{recursive:true})
;(async()=>{
 const b=await chromium.launch({executablePath:process.env.CHROME,args:['--allow-file-access-from-files','--disable-accelerated-2d-canvas']})
 try{
 const p=await b.newPage()
 p.on('pageerror',e=>console.error(e.message))
 const [format,...times]=process.argv.slice(2)
 await p.goto(require('node:url').pathToFileURL(__dirname+'/cut.html').href+'?'+format)
 await p.evaluate(()=>thirdReady)
 const preview=times.length>0
 const encoder=preview?null:spawn('ffmpeg',['-loglevel','error','-y','-framerate','24','-f','image2pipe','-vcodec','mjpeg','-i','-','-i',out+'/mix.wav','-c:v','libx264','-threads','5','-crf','16','-preset','veryfast','-pix_fmt','yuv420p','-colorspace','bt709','-vf','scale=in_range=full:out_range=tv:out_color_matrix=bt709','-af','volume=4dB,alimiter=limit=0.81:attack=5:release=90:level=false:latency=true','-c:a','aac','-b:a','224k','-movflags','+faststart',out+'/AI-First-Pri-'+format+'.mp4'],{stdio:['pipe','inherit','inherit']})
 for(let i=0;i<(preview?times.length:1440);i++){
 const sec=preview?+times[i]:i/24
 const data=await p.evaluate(async([sec,preview])=>{
 await third(sec)
 if(preview){let s=document.createElement('canvas');s.width=W*.48;s.height=H*.48;s.getContext('2d').drawImage(canvas,0,0,s.width,s.height);return s.toDataURL('image/jpeg',.93)}
 return canvas.toDataURL('image/jpeg',.965)
 },[sec,preview])
 const buf=Buffer.from(data.split(',')[1],'base64')
 if(preview)fs.writeFileSync(out+'/'+format+times[i]+'.jpg',buf)
 else if(!encoder.stdin.write(buf))await once(encoder.stdin,'drain')
 if(!preview&&i%120===0)console.log(format,sec)
 }
 if(encoder){encoder.stdin.end();if((await once(encoder,'exit'))[0])throw Error("encoding failed")}
 }finally{await b.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
