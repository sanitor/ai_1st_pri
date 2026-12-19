extends Node2D

# An illustrated workspace. No screen capture, user files or real session data.
const SIZE := Vector2i(1060,600)
const SKY := """<svg xmlns="http://www.w3.org/2000/svg" width="1060" height="600">
<defs>
<linearGradient id="sky" x2="0" y2="1">
<stop stop-color="#9fdace"/><stop offset=".56" stop-color="#ffefbe"/><stop offset="1" stop-color="#ffc994"/>
</linearGradient>
<linearGradient id="lake" x2="0" y2="1">
<stop stop-color="#aedacc"/><stop offset="1" stop-color="#57aba5"/>
</linearGradient></defs>
<rect width="1060" height="600" fill="url(#sky)"/>
<circle cx="734" cy="213" r="105" fill="#fff3cf" opacity=".32"/>
<circle cx="734" cy="213" r="76" fill="#fff9d9"/>
<g fill="#fffcdf" opacity=".78">
<path d="M467 134q11-20 47-18 23-45 66-10 43-1 53 28Z"/>
<path d="M790 83q13-16 41-16 19-35 52-4 24-1 35 20Z"/>
<path d="M20 62q16-22 52-17 28-37 54-9 58-3 76 26Z"/>
</g>
<path fill="#eeb58f" d="M0 323Q170 185 350 263T670 292Q732 266 779 261T920 194L1060 269V600H0Z"/>
<path fill="#83b6a5" d="M0 290Q99 191 258 236T516 252Q570 261 659 307T875 273L1060 306V600H0Z"/>
<path fill="#5f9c91" d="M0 368Q185 280 351 332T648 374Q769 313 855 311T1060 222V600H0Z"/>
<path fill="url(#lake)" d="M0 366H1060V600H0Z"/>
<g stroke="#ffefc4" stroke-width="4" stroke-linecap="round" opacity=".75">
<path d="M680 378h78m-51 14h86m-123 16h80m-49 13h64m-56 18h31m17 0h14m-119 20h60m12 22h35m-160-41h24m-58-36h31"/>
</g>
<path fill="#31857e" d="M0 475q109-61 224 1t269 25q127-33 207 14t360-67v152H0Z"/>
<path fill="#246861" d="M0 516q98-38 219 1t284 29q106-18 211 5t346-45v94H0Z"/>
<path fill="#184f50" d="M0 548q66-45 166 6t208 7q90-31 200 11t305-4l181-51v83H0Z"/>
<g fill="none" stroke="#417d74" stroke-width="3" stroke-linecap="round">
<path d="M611 78q9-2 14 5 2-9 13-13m-48 26q5-1 10 4 2-7 8-9m57 19q8-2 12 5 3-9 10-10"/>
</g></svg>"""

func block(rect: Rect2, color: Color, corner: int) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(corner)
	draw_style_box(box,rect)

var background: ImageTexture
var mono := SystemFont.new()
var ui := SystemFont.new()

func _draw() -> void:
	var art := Image.new()
	assert(art.load_svg_from_string(SKY) == OK)
	background = ImageTexture.create_from_image(art)
	draw_texture(background,Vector2.ZERO)
	mono.font_names = PackedStringArray(["Consolas","Cascadia Mono"])
	ui.font_names = PackedStringArray(["Segoe UI"])
	ui.font_weight = 600
	var rect := Rect2(42,68,476,462)
	for i in 22:
		block(Rect2(rect.position+Vector2(0,10),rect.size).grow(i),Color(0.04,.16,.19,.012),18+i)
	block(rect,Color("202c3b"),18)
	block(Rect2(42,68,476,52),Color("2f3e51"),18)
	draw_rect(Rect2(42,95,476,25),Color("2f3e51"))
	for i in 3:
		draw_circle(Vector2(67+19*i,94),5.5,Color(["ff896f","ffd574","68d6a4"][i]),true,-1,true)
	draw_string(ui,Vector2(223,100),"kite.ts",HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color("e4ecfa"))
	draw_string(ui,Vector2(452,98),"···",HORIZONTAL_ALIGNMENT_LEFT,-1,22,Color("9fb6c8"))
	var lines := [
		["// A perfect day to fly"],
		["const ","kite"," = ","{"],
		["  name: ","'Paper Kite'",","],
		["  color: ","'coral'",","],
		["  altitude: ","120",","],
		["}"],[""],
		["function ","launch","(wind: ","number",") {"],
		["  if ","(wind > ","3",") {"],
		["    fly","(kite)"],
		["  }"],["}"]]
	var palette := {"const ":"ef9eab","function ":"ef9eab","  if ":"ef9eab","kite":"91dff7","launch":"ffd887","    fly":"ffd887","'coral'":"a4e6b0","'Paper Kite'":"a4e6b0","120":"ffbb87","3":"ffbb87","number":"91dff7","// A perfect day to fly":"92acbb"}
	for i in lines.size():
		var y := 154+i*28
		draw_string(mono,Vector2(61,y),"%2d"%(i+1),HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("859aaf"))
		var x := 103.
		for token in lines[i]:
			draw_string(mono,Vector2(x,y),token,HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color(palette.get(token,"e5eef9")))
			x += mono.get_string_size(token,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
	draw_line(Vector2(42,485),Vector2(518,485),Color("425165"))
	draw_circle(Vector2(67,508),5,Color("6cddbc"))
	draw_string(ui,Vector2(82,513),"main",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("bed0da"))
	draw_string(ui,Vector2(332,513),"UTF-8       TypeScript",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("bed0da"))
