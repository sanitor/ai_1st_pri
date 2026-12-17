const parts=new Image(),hands=new Image()
const gestures={
  cheek:[64,112,262,259],write:[449,27,311,382],rest:[874,149,309,229],
  wave:[52,471,311,288],book:[505,509,204,250],fold:[891,539,302,193],
  put:[78,914,244,260],free:[485,930,269,231],raise:[882,874,310,289]
}
const crops={
  desk:[22,76,389,331],paper:[430,145,391,186],star:[850,93,375,280],
  pencil:[156,448,121,380],
  canvas:[29,940,375,222],leather:[435,937,382,228]
}
const faceLayer=document.createElement('canvas')
faceLayer.width=faceLayer.height=418
const ink='#412818'
function fabric(rgb){
  const tile=document.createElement('canvas')
  tile.width=tile.height=128
  const c=tile.getContext('2d')
  c.fillStyle='rgb('+rgb+')'
  c.fillRect(0,0,128,128)
  let seed=175
  function rand(){seed=seed*16807%2147483647;return seed/2147483647}
  for(let i=0;i<8400;i++){
    const x=rand()*128,y=rand()*128
    c.strokeStyle=rand()<.5?'#fffae736':'#54331229'
    c.lineWidth=1+rand()
    c.beginPath();c.moveTo(x,y);c.lineTo(x+rand()*6-2,y-rand()*5);c.stroke()
  }
  return c.createPattern(tile,'repeat')
}
const shirts=[fabric('197,178,55'),fabric('151,185,216'),fabric('209,113,87'),fabric('54,94,133'),fabric('239,173,68'),fabric('80,153,132'),fabric('168,138,191')]
const trousers=[fabric('176,133,96'),fabric('135,157,189'),fabric('66,79,105'),fabric('113,132,92')]
function loadArt(base=document.baseURI){
  return Promise.all([[sheet,'../heads/views.png'],[reading,'../heads/reading.png'],[daydream,'../heads/daydream.png'],[parts,'parts.png'],[hands,'hands.png']].map(([img,url])=>
    new Promise((resolve,reject)=>{
      img.onload=resolve
      img.onerror=()=>reject(Error('无法读取 '+url))
      img.src=new URL(url,base).href
    })))
}
function paint(c,skin,key,blink,layer){
  const [view,hx,hy,left,right]=poses[key]
  const cloth=shirts[skin.shirt]
  const asleep=key==='failed', folded=asleep||key==='tired'
  const lifting=key==='book'||key==='done'
  c.clearRect(0,0,440,660)
  c.lineJoin=c.lineCap='round'
  function sprite(name,x,y,w,h,angle=0,flip=false){
    c.save()
    c.translate(x,y);c.rotate(angle)
    if(flip)c.scale(-1,1)
    c.drawImage(gestures[name]?hands:parts,...(gestures[name]??crops[name]),-w/2,-h/2,w,h)
    c.restore()
  }
  function shape(path,color,width=7){
    const p=new Path2D(path)
    c.fillStyle=color;c.strokeStyle=ink;c.lineWidth=width
    c.fill(p);c.stroke(p)
  }

  // The inner elbow and the overlapping forearms need different outlines
  // when the arm folds back on itself. Leave shoulder joins open.
  function tailored(path,creases){
    const outline=new Path2D(path)
    c.fillStyle=cloth
    c.fill(outline)
    c.lineWidth=7
    c.strokeStyle=ink
    c.stroke(outline)
    c.lineWidth=4
    c.stroke(new Path2D(creases))
  }
  // The shirt owns the shoulder silhouette down to the sleeve joins at y=334.
  // Arm motion below those joins cannot shift either shoulder.
  function shirt(){
    const leftEdge=key==='up'
      ? 'M128 334 Q131 281 166 261 L186 255'
      : 'M98 334 C120 289 143 264 186 255'
    shape(leftEdge+' H254 C297 264 320 289 342 334 L315 395 H125 Z',cloth)
  }
  function sleeve(isLeft){
    if(key==='tired'){
      if(!isLeft)return tailored(
        'M342 334 C370 389 343 405 308 408 L200 409 Q185 379 206 354 Q252 359 300 344',
        'M265 353 Q285 337 304 335 M285 341 L290 329')
      return tailored(
        'M98 334 C75 384 95 412 136 412 L197 409 Q208 386 197 361 Q165 346 127 357',
        'M141 356 L130 345 M181 360 Q188 382 182 410')
    }
    if(folded){
      if(!isLeft)return tailored(
        'M342 334 Q351 351 354 363 Q369 405 319 408 L203 408 Q190 385 205 356 Q244 350 297 355',
        'M273 354 Q291 341 308 340 M287 349 L290 336')
      return tailored(
        'M98 334 Q92 347 90 356 Q77 405 126 412 Q155 416 203 412 Q214 388 203 361 Q163 353 132 357',
        'M141 356 L129 346 M186 361 Q192 386 186 411')
    }
    if(isLeft && key==='up')return tailored(
      'M171 261 Q113 225 83 160 Q59 161 36 184 Q74 267 144 312',
      'M43 198 Q62 180 89 176 M90 248 L102 253')
    if(isLeft && key==='idle')return tailored(
      'M98 334 C84 375 113 388 137 378 Q167 369 180 298 Q155 283 128 284 Q110 303 98 334',
      'M119 299 Q141 300 175 312 M153 372 Q161 360 156 352')
    if(isLeft && key==='raise')return tailored(
      'M113 326 L89 271 Q62 268 39 295 Q48 341 65 366 Q84 394 117 372 L158 336',
      'M44 308 Q68 287 95 287 M109 319 L114 337')
    if(isLeft && (key==='free'||key==='release'))return tailored(
      'M98 334 C79 373 90 399 110 400 Q137 405 164 352 Q160 330 128 317 L110 337',
      'M110 340 Q133 343 150 363')
    if(lifting){
      c.save()
      if(!isLeft){c.translate(440,0);c.scale(-1,1)}
      tailored('M98 334 C73 385 92 405 134 395 L151 360 L139 338',
        'M140 356 Q130 349 120 351')
      c.restore()
      return
    }
    if(!isLeft)return tailored(
      'M342 334 C371 393 355 403 291 410 Q280 385 287 360 L306 356',
      'M304 356 L289 337 M303 357 Q317 354 323 356')
    const [,,wx,wy]=left
    tailored(
      `M98 334 C74 383 89 399 119 405 L${wx} ${wy+21} L${wx+5} ${wy-23} Q134 349 116 353`,
      'M132 353 Q133 342 141 336')
  }
  // Furniture, trousers and shoes stay fixed for all actions.
  shape('M135 443H305V619H285V535H155V619H135Z','#a47140')
  for(const x of [145,222]){
    c.save();c.translate(x,0)
    shape('M0 480H73L71 590Q35 600 2 590Z',trousers[skin.pants])
    c.restore()
  }
  layer?.('pants')
  sprite(skin.shoes?'leather':'canvas',220,610,162,91)
  layer?.('shoes')
  shirt()

  if(skin.shirt===3){
    shape('M144 293 Q220 316 296 293 L310 308 Q220 334 130 308Z','#ffedcb',4)
    shape('M125 325 Q220 348 315 325 L324 340 Q220 363 116 340Z','#ffedcb',4)
  }
  if(skin.shirt===5){
    shape('M212 279 H228 V370 H212Z','#ffefcb',4)
    shape('M244 315 H276 V337 L260 347 L244 337Z','#f7cd75',4)
  }
  if(skin.shirt===6){
    shape('M154 272 L220 332 L286 272 L273 265 L220 311 L167 265Z','#fff1d6',5)
  }
  if(skin.shirt<3&&skin.shirt!==1)shape('M220 316a5 5 0 1 0 1 0M220 338a5 5 0 1 0 1 0',cloth,4)
  sprite('desk',220,507,364,280)
  if(!lifting)sprite('paper',220,411,249,93)
  const writing=['left','down','right','look','lowerPen'].includes(key)
  if(key==='idle')sprite('pencil',169,416,34,122,-1.23)
  else if(!writing&&!lifting&&!folded)sprite('pencil',166,422,27,130,-1.43)
  sleeve(!folded)
  sleeve(folded)
  if(!folded){
    if(skin.shirt===4){
      shape('M139 280 Q136 245 190 259 H250 Q304 245 301 280 Q292 312 220 312 Q148 312 139 280Z','#cb7134',6)
      shape('M202 302 L199 338 M238 302 L241 338','#fff4d9',8)
      c.strokeStyle='#fff4d9';c.lineWidth=4;c.stroke(new Path2D('M202 302 L199 338 M238 302 L241 338'))
    }else if(skin.shirt===3){
      shape('M157 267 Q220 340 283 267 L269 254 H171Z','#fff1d6',6)
      shape('M220 294 L202 329 L220 346 L238 329Z','#db624c',5)
    }else shape('M174 266L183 317L220 291L257 317L266 266Z',skin.shirt?'#fff2d7':cloth,6)
    shape('M185 271L220 292L255 271Z','#ffd89d',5)
  }

  if(!lifting&&!folded)sprite('rest',272,386,80,57)
  if(key==='tired')sprite('fold',220,391,77,45,-.06)
  if(asleep)sprite('fold',230,392,80,50,-.06)
  if(lifting)sprite('star',220,key==='done'?353:396,237,key==='done'?170:104)
  layer?.('shirt')
  head(faceLayer,skin.hair,view,skin.face,blink||asleep,key)
  c.save()
  c.translate(hx,hy)
  c.drawImage(faceLayer,-168,-325,336,336)
  c.restore()
  layer?.('head')
  const [,,wx,wy]=left
  if(writing){
    // Rotate hand and pencil as one piece about the grip, keeping the tip on the page.
    c.save()
    c.translate(wx+10,wy+2)
    c.rotate({left:-.10,right:.16,lowerPen:-.46}[key]??0)
    sprite('write',0,-31,104,133)
    c.restore()
  }else if(key==='idle')sprite('cheek',wx-12,wy-25,78,66,.06)
  else if(key==='release')sprite('cheek',wx-6,wy-17,68,63,.23)
  else if(key==='put')sprite('put',wx+8,wy+5,63,63)
  else if(lifting){
    sprite('book',111,wy,63,72)
    sprite('book',329,right[3],63,72,0,true)
  }else if(key==='free')sprite('free',wx+4,wy-13,72,62,-.42,true)
  else if(key==='raise')sprite('raise',wx-10,wy-24,86,80)
  else if(key==='up')sprite('wave',wx-12,wy-28,88,84,-.33)
}
