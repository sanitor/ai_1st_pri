// Each crop is registered to the same chin baseline. Faces use local coordinates
// independent of the hair silhouette (including the bob and the cowlick).
const sheet=new Image(),reading=new Image(),daydream=new Image()
const portraits=[
  // source x,y,w,h; width,height; face offset x,y; angle
  [[38,40,352,362,356,343,2,-94,0],[446,18,356,382,356,348,0,-98,0],[842,46,378,356,370,342,0,-96,0]],
  [[86,72,594,593,356,350,1,-51,0],[790,44,584,622,356,355,0,-54,0],[1472,88,622,580,370,345,0,-51,0]],
  [[26,837,367,358,364,345,16,-89,-.23],[424,818,371,379,364,356,16,-98,-.25],[832,842,394,364,377,346,7,-96,-.27]],
  [[76,46,602,571,372,352,34,-122,-.24],[777,20,590,598,361,359,33,-122,-.24],[1461,55,635,565,382,345,34,-116,-.24]]
]
// The cowlick extends above the crown. Normalize the hair volume separately
// from the jaw and eyes. Cache at native resolution before the head is rotated.
const sideParts=[]
function sidePart(view,source,sx,sy,sw,sh,w,h){
  if(sideParts[view])return sideParts[view]
  const layer=document.createElement('canvas')
  layer.width=layer.height=418
  const ctx=layer.getContext('2d')
  const lift=[12,15,13,10][view]
  const spread=[.04,.045,.04,.04][view]
  const rows=[[0,0],[46,46-lift],[125,120],[205,view===3?210:216],[270,270],[h,h]]
  for(let i=1;i<rows.length;i++){
    const [a,top]=rows[i-1], [b,bottom]=rows[i]
    for(let row=top;row<bottom;row++){
      const v=(row-top)/(bottom-top)
      const width=w*(1+spread*Math.sin(Math.PI*Math.min(1,row/260))**2)
      const srcY=sy+(a+(b-a)*v)*sh/h
      ctx.drawImage(source,sx,srcY,sw,(b-a)*sh/h/(bottom-top),
        209-width/2,404-h+row,width,1)
    }
  }
  sideParts[view]=layer
  return layer
}
function head(canvas,hair,view,style,blink,mood){
  const c=canvas.getContext('2d')
  const [sx,sy,sw,sh,w,h,x,y,angle]=portraits[view][hair]
  c.clearRect(0,0,418,418)
  c.save()
  c.translate(209,404)
  const source=[sheet,reading,sheet,daydream][view]
  if(hair===1)c.drawImage(sidePart(view,source,sx,sy,sw,sh,w,h),-209,-404)
  else c.drawImage(source,sx,sy,sw,sh,-w/2,-h,w,h)
  if(style===null){c.restore();return}
  c.translate(x,y)
  c.rotate(angle)
  const dreaming=view===3, weary=mood==='tired'
  if(weary)c.translate(2,4)
  const down=view===1,rest=view===2
  const ink='#3c2112'
  c.lineCap='round'
  function oval(x,y,w,h,color=ink){
    c.fillStyle=color
    c.beginPath()
    c.ellipse(x,y,w,h,0,0,Math.PI*2)
    c.fill()
  }
  function arc(y,w,h,weight){
    c.lineWidth=weight
    c.strokeStyle=ink
    c.beginPath()
    c.moveTo(-w,y)
    c.quadraticCurveTo(0,y+h,w,y)
    c.stroke()
  }
  for(const sign of [-1,1]){
    c.save()
    c.translate(sign*54,0)
    if(style===2)oval(sign*(down?9:16),down?14:21,down?10:14,down?4:6,'#d7704b85')
    {
      c.save()
      c.rotate(sign*(weary ? .52 : rest ? .4 : .13))
      arc(down?-32:weary?-34:dreaming?-40:-37,weary?18:15,rest?7:-10,7)
      c.restore()
    }
    if(mood==="done")arc(0,19,-24,9)
    else if(blink)arc(3,15,9,9)
    else if(weary){
      oval(0,5,style===1?10:16,15,'#fff6dd')
      oval(5,5,style===1?8:13,14)
      c.rotate(sign*.08)
      arc(-6,21,1,8)
    }
    else if(dreaming){
      oval(0,0,22,22,"#fff4da")
      arc(0,19,-39,5)
      oval(10,-6,style===1?9:13,style===1?12:18)
    }
    else if(style===1)oval(0,1,8,down?7:9)
    else if(down||rest){
      c.beginPath()
      c.moveTo(-12,-6)
      c.quadraticCurveTo(0,-2,12,-6)
      c.bezierCurveTo(13,15,-13,15,-12,-6)
      c.fillStyle=ink
      c.fill()
    }else oval(0,0,12,19)
    c.restore()
  }
  if(mood==="up"){oval(0,48,18,20);oval(0,48,11,13,"#ef9875")}
  else if(mood==="done"||mood==="book"){
    c.beginPath();c.moveTo(-30,34);c.lineTo(30,34);c.bezierCurveTo(24,81,-24,81,-30,34)
    c.fillStyle="#ef9875";c.fill();c.strokeStyle=ink;c.lineWidth=7;c.stroke()
  }else arc(down?23:dreaming?54:48,style===1?11:weary?18:16,rest?-13:12,6)
  c.restore()
}
