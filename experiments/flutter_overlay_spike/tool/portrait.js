// Offline portrait layers. Coordinates match the 418 px source head canvas.
const hairBases=[0,1,2,2]
function portrait(c, view, cut, tint) {
  const base = hairBases[cut]
  head(faceLayer,base,view,null)
  // Leave space for the outer hair silhouette in the tilted views.
  const layer=document.createElement('canvas')
  layer.width=layer.height=518
  const ctx=layer.getContext('2d',{willReadFrequently:true})
  if(cut===3){
    for(const side of [-1,1]){
      ctx.save()
      ctx.translate(259,271)
      ctx.scale(side,1)
      if(view>=2)ctx.rotate(-side*.24)
      ctx.translate(133,view>=2?-69:-87)
      drawBun(ctx)
      ctx.restore()
    }
  }
  ctx.drawImage(faceLayer,50,50)
  if(tint){
    const pixels=ctx.getImageData(0,0,518,518), d=pixels.data
    const rgb=[[0,0,0],[47,41,39],[139,71,42],[213,171,102],[77,48,34],[155,106,67]][tint]
    for(let i=0;i<d.length;i+=4){
      if(!d[i+3]||d[i]-d[i+1]>104)continue
      const crown=i/4/518<167
      if(!crown&&d[i]>225&&d[i+1]>161)continue
      const blend=Math.max(0,Math.min(1,(d[i]-58)/28,crown?1:(179-d[i+1])/24))
      const grain=(d[i+1]-(base===2?57:100))*(tint===1 ? .50 : .78)
      for(let j=0;j<3;j++)d[i+j]+=(rgb[j]+grain-d[i+j])*blend
    }
    ctx.putImageData(pixels,0,0)
  }
  const margin=50*336/418
  c.drawImage(layer,-168-margin,-325-margin,336+2*margin,336+2*margin)
}

function drawBun(ctx){
  const outline=new Path2D()
  outline.ellipse(0,0,72,72,0,0,Math.PI*2)
  ctx.save()
  ctx.clip(outline)
  // Sample the hand-drawn crown for the same grain as the rest of the hair.
  ctx.drawImage(faceLayer,123,101,148,89,-74,-95,150,232)
  ctx.lineCap='round';ctx.lineWidth=4;ctx.strokeStyle='#44201288'
  for(const x of [2,24]){
    ctx.beginPath()
    ctx.moveTo(x-16,-49)
    ctx.quadraticCurveTo(x+28,-9,x+4,40)
    ctx.stroke()
  }
  ctx.restore()
  ctx.strokeStyle='#402412';ctx.lineWidth=9;ctx.stroke(outline)
}
