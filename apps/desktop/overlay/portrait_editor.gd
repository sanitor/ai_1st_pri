extends Control

const Ui := preload("res://classroom/language.gd")

signal saved(id: String, look: Dictionary)
const Portrait := preload("res://render/portrait.gd")
const Preview := preload("res://overlay/portrait_preview.gd")
const CANVAS := Vector2i(896,624)
const PAPER := Color("fff9ed")
const INK := Color("4e3026")
const MUTED := Color("886652")
const RIM := Color("e6d4bb")
const GOLD := Color("f9ad46")
const MINT := Color("cce8da")
const FOREST := Color("226957")
const TABS := ["发型","眼睛","表情","配饰"]
const HAIR := ["侧分","短发","斜刘海","蓬松","双丸子","高丸子",
	"中分","齐刘海","波波头","长直发","大波浪","高马尾",
	"平头","飞机头","小卷发","蓬蓬卷","双卷髻","双麻花辫"]
const SETS := ["经典","中长发","造型"]
var hair_page := 0
const EYES := ["原版","圆眼","豆豆眼","杏眼","星眸","笑眼","眯眯眼"]
const GLASSES := ["不戴","圆框","方框","椭圆","猫眼","细框"]
const ACCESSORIES := ["眼镜","发饰","头戴耳机","口罩"]
const ITEMS := ["glasses","pin","headset","mask"]
const COLORS := ["frame","pin_color","cup_color","mask_color"]
const PALETTES := [Portrait.FRAMES,Portrait.PINS,Portrait.CANS,Portrait.MASKS]
const PINS := ["不戴","小花","蝴蝶结","星星","一字夹","串珠"]
const PHONES := ["不戴","包耳式","细梁贴耳","双梁监听","方形耳罩","复古开放式"]
const MASKS := ["不戴","布口罩","立体口罩","褶皱口罩","呼吸阀","猫咪口罩"]
var accessory := 0
const GROUPS := ["hair","eyes","mouth","glasses"]
var panel: Window
var font: Font
var main := Preview.new()
var grid := Preview.new()
var target := ""
var title := ""
var warm := false
var look := {}
var tab := 0
var yaw := 0.
var hits := {}
var hover := ""
var dragging := false
var variants := []
var undo_stack := []
var redo_stack := []

signal back

func setup(study, face: Font, window: Window) -> void:
	font = face
	panel = window
	panel.add_child(self)
	hide()
	size = CANVAS
	var drag := preload("res://overlay/desktop_popup.gd").add_title_bar(panel,self)
	drag.position = Vector2(130,0)
	drag.size = Vector2(510,76)
	add_child(main)
	add_child(grid)
	main.setup(study,false)
	grid.setup(study,true)

func open(study, seat: Dictionary, value: Dictionary, skin: bool, controls) -> void:
	target = seat.id
	title = str(seat.projectName)+"  /  "+str(seat.get("conversation",seat.agent))+"  ·  "+str(seat.workspace)
	undo_stack.clear()
	redo_stack.clear()
	look = value.duplicate()
	hair_page = look.hair / 6
	warm = skin
	yaw = 0.
	tab = 0
	accessory = 0
	hover = ""
	var area: Rect2i = study.overlay.last_area
	var scale_factor := minf(study.overlay.panel_scale(1.4),minf((area.size.x-20.)/CANVAS.x,(area.size.y-20.)/CANVAS.y))
	controls.page.hide()
	show()
	controls.show_page(CANVAS,Vector2i((Vector2(CANVAS)*scale_factor).round()),study.root)
	refresh()

func cancel() -> void:
	target = ""
	dragging = false
	hide()
	back.emit()

func refresh() -> void:
	main.display([look],warm,yaw)
	variants.clear()
	if tab in [0,3]:
		var key: String = ITEMS[accessory] if tab == 3 else GROUPS[tab]
		for i in 6:
			var sample := Portrait.defaults(false)
			sample.tint = look.tint
			for color in COLORS:
				sample[color] = look[color]
			sample[key] = i+hair_page*6 if tab == 0 else i
			variants.append(sample)
		grid.display(variants,warm,-.62 if key == "headset" else (-.34 if key == "hair" else 0.),key)
	queue_redraw()

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			cancel()
		elif event.ctrl_pressed and event.keycode == KEY_Z:
			select("redo" if event.shift_pressed else "undo")
		elif event.ctrl_pressed and event.keycode == KEY_Y:
			select("redo")

func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouse:
		return
	var pos: Vector2 = event.position
	if event is InputEventMouseMotion and dragging:
		yaw = clampf(yaw+event.relative.x*.014,-PI,PI)
		main.rotate_preview(yaw)
		return
	var over := ""
	for key in hits:
		if hits[key].has_point(pos):
			over = key
			break
	if over != hover:
		hover = over
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not over.is_empty() else Control.CURSOR_ARROW
		queue_redraw()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			dragging = false
		elif Rect2(26,92,332,344).has_point(pos):
			dragging = true
		elif not over.is_empty():
			select(over)

func select(key: String) -> void:
	var previous := look.duplicate()
	match key:
		"undo","redo":
			var source: Array = undo_stack if key == "undo" else redo_stack
			if source.is_empty():
				return
			var destination: Array = redo_stack if key == "undo" else undo_stack
			destination.append(previous)
			look = source.pop_back()
			hair_page = look.hair / 6
			refresh()
			return
		"dismiss":
			cancel()
			panel.hide()
			return
		"cancel":
			cancel()
			return
		"save":
			saved.emit(target,look.duplicate())
			cancel()
			return
		"reset":
			look = Portrait.defaults(warm)
			yaw = 0.
		"random":
			for part in Portrait.MAXIMUM:
				look[part] = randi_range(0,Portrait.MAXIMUM[part])
		"left","right","front":
			yaw = 0. if key == "front" else clampf(yaw+(-.5 if key == "left" else .5),-PI,PI)
			main.rotate_preview(yaw)
			return
		"original":
			for part in ["eyes","size","gap","iris"]:
				look[part] = Portrait.defaults(warm)[part]
		_:
			var pair := key.split("/")
			if pair[0] == "page":
				hair_page = int(pair[1])
			elif pair[0] == "tab":
				tab = int(pair[1])
			elif pair[0] == "group":
				accessory = int(pair[1])
			else:
				look[pair[0]] = int(pair[1])
	if previous.hair != look.hair or key in ["reset","random"]:
		hair_page = look.hair / 6
	if previous != look:
		undo_stack.append(previous)
		if undo_stack.size() > 50:
			undo_stack.pop_front()
		redo_stack.clear()
	refresh()

func box(rect: Rect2, color: Color, radius: int, border := Color.TRANSPARENT, stroke := 1) -> void:
	var shape := StyleBoxFlat.new()
	shape.bg_color = color
	shape.set_corner_radius_all(radius)
	if border.a > 0.:
		shape.set_border_width_all(stroke)
		shape.border_color = border
	draw_style_box(shape,rect)

func text_at(value: String, rect: Rect2, px: int, color := INK, align := HORIZONTAL_ALIGNMENT_CENTER, localize := true) -> void:
	if localize:
		value = Ui.text(value)
	while px > 12 and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > rect.size.x-4:
		px -= 1
	var baseline := rect.get_center().y+(font.get_ascent(px)-font.get_descent(px))*.5
	draw_string(font,Vector2(rect.position.x,roundf(baseline)),value,align,rect.size.x,px,color)

func button(key: String, value: String, rect: Rect2, on := false, px := 17) -> void:
	hits[key] = rect
	var bg := FOREST if on else (Color("ffe6b0") if hover == key else Color("fffefd"))
	box(rect,bg,14,GOLD if hover == key else (FOREST if on else RIM),2 if hover == key else 1)
	text_at(value,rect,px,Color.WHITE if on else INK)

func swatches(key: String, colors: Array, y: float, caption: String) -> void:
	text_at(caption,Rect2(389,y,72,38),17,INK,HORIZONTAL_ALIGNMENT_LEFT)
	for i in colors.size():
		var c := Vector2(472+i*40,y+19)
		var action := key+"/"+str(i)
		hits[action] = Rect2(c-Vector2(19,19),Vector2(38,38))
		if look[key] == i or hover == action:
			draw_circle(c,18,FOREST if look[key] == i else GOLD,false,2.5,true)
		draw_circle(c,14,Color(colors[i]),true,-1,true)
		if look[key] == i:
			draw_polyline(PackedVector2Array([c+Vector2(-6,0),c+Vector2(-2,4),c+Vector2(6,-5)]),Color.WHITE,2.5,true)

func cards() -> void:
	var key: String = ITEMS[accessory] if tab == 3 else GROUPS[tab]
	var names: Array = [HAIR,EYES,[],[GLASSES,PINS,PHONES,MASKS][accessory]][tab]
	for i in 6:
		var value := i+1 if tab == 1 else (i+hair_page*6 if tab == 0 else i)
		var action := key+"/"+str(value)
		var rect := Rect2(389+i%3*162,(145 if tab == 1 else 197)+floorf(i/3.)*131,151,121)
		hits[action] = rect
		var selected: bool = look[key] == value
		box(rect,Color("fff0cd") if selected else Color("fffef9"),17,GOLD if selected or hover == action else RIM,3 if selected else 1)
		var tile := Rect2((i%3)*200,floorf(i/3.)*200,200,200)
		var center := rect.position+Vector2(75,47)
		if tab == 1:
			eye_sample(center,value)
		elif tab == 3 and value == 0:
			draw_circle(center,19,MUTED,false,3.,true)
			draw_line(center+Vector2(-13,13),center+Vector2(13,-13),MUTED,3.,true)
		else:
			draw_texture_rect_region(grid.get_texture(),Rect2(center-Vector2(47,47),Vector2(94,94)),tile)
		text_at(names[value],Rect2(rect.position+Vector2(0,92),Vector2(151,24)),15,INK if selected else MUTED)
		if selected:
			var c := rect.position+Vector2(132,18)
			draw_circle(c,10,GOLD,true,-1,true)
			draw_polyline(PackedVector2Array([c+Vector2(-5,0),c+Vector2(-1,4),c+Vector2(5,-4)]),INK,2.,true)

func eye_sample(center: Vector2, kind: int) -> void:
	var ink := Color(Portrait.EYES[look.iris])
	for side in [-1,1]:
		var at := center+Vector2(side*25,0)
		if kind >= 5:
			var line := PackedVector2Array()
			for j in range(-10,11):
				line.append(at+Vector2(j,0 if kind == 6 else .045*j*j-2.))
			draw_polyline(line,ink,7.,true)
			continue
		var radius: Vector2 = [Vector2(11,14),Vector2(8,9),Vector2(16,10),Vector2(14,16)][kind-1]
		var curve := PackedVector2Array()
		for j in 48:
			var v := Vector2.from_angle(TAU*j/48.)
			if kind == 3:
				v.y /= 1.+.45*absf(v.x)
			curve.append(at+v*radius)
		draw_colored_polygon(curve,ink)
		var light := at+Vector2(-3,-4)
		if kind == 4:
			draw_colored_polygon(PackedVector2Array([light+Vector2.UP*7,light+Vector2(2,-2),light+Vector2.RIGHT*7,light+Vector2(2,2),light+Vector2.DOWN*7,light+Vector2(-2,2),light+Vector2.LEFT*7,light-Vector2(2,2)]),Color.WHITE)
			draw_circle(at+Vector2(5,6),2.,Color.WHITE,true,-1,true)
		elif kind != 2:
			draw_circle(light,2.7,Color.WHITE,true,-1,true)

func adjust(key: String, caption: String, x: float) -> void:
	text_at(caption,Rect2(x,460,144,26),15,MUTED)
	for i in 5:
		var action := key+"/"+str(i)
		var rect := Rect2(x+29*i,492,26,30)
		hits[action] = rect
		box(rect,FOREST if look[key] == i else Color("f4e8d4"),7,GOLD if hover == action else Color.TRANSPARENT)
		var c := rect.get_center()
		var ink := Color.WHITE if look[key] == i else INK
		if key == "size":
			draw_circle(c,2.5+i*.95,ink,true,-1,true)
		elif key == "gap":
			for side in [-1,1]:
				draw_circle(c+Vector2(side*(3.+i*1.2),0),2.4,ink,true,-1,true)

func expressions() -> void:
	swatches("skin",Portrait.SKIN,482,"肤色")
	var labels := ["眉形","嘴型","脸颊"]
	for row in 3:
		var key: String = ["brow","mouth","cheeks"][row]
		var count: int = Portrait.MAXIMUM[key]+1
		var y := 145.+row*110
		text_at(labels[row],Rect2(389,y,200,23),17,INK,HORIZONTAL_ALIGNMENT_LEFT)
		for i in count:
			var rect := Rect2(389+i*96,y+28,86,69)
			var action := key+"/"+str(i)
			hits[action] = rect
			box(rect,Color("fff0cd") if look[key] == i else Color("fffef9"),15,GOLD if look[key] == i or hover == action else RIM,3 if look[key] == i else 1)
			var c := rect.get_center()
			if key == "cheeks":
				if i == 0:
					text_at("素颜",rect,16)
				for side in [-1,1]:
					var d := c+Vector2(17*side,0)
					if i in [1,3]:
						draw_circle(d,11,Color("f5a082"),true,-1,true)
					if i in [2,3]:
						for j in 3:
							draw_circle(d+Vector2(j*7-7,3 if j==1 else -3),2.3,INK,true,-1,true)
			elif key == "mouth" and i in [3,4]:
				draw_circle(c,8 if i == 3 else 13,INK,true,-1,true)
				if i == 4:
					draw_circle(c+Vector2(0,6),6,Color("ef917a"),true,-1,true)
			else:
				for side in [-1,1]:
					var line := PackedVector2Array()
					for j in 17:
						var t := j/16.
						var offset := 0.
						if key == "brow":
							offset = [3.*pow(t-.42,2.)*6.,0.,28.*pow(t-.5,2.),-9.*(t-.5),9.*(t-.5)][i]
						else:
							offset = [6.-13.*t*t,3.-7.*t*t,4.-38.*pow(t-.5,2.)][i]
						line.append(c+Vector2(side*(t*20+(6 if key == "brow" else 0)),offset))
					draw_polyline(line,INK,6. if i==3 else 3.6,true)

func _draw() -> void:
	if look.is_empty():
		return
	hits.clear()
	box(Rect2(Vector2.ZERO,CANVAS),PAPER,26,Color("b98d60"),2)
	button("cancel","‹  设置",Rect2(26,20,95,40),false,18)
	text_at("学生造型",Rect2(138,15,150,51),24,INK,HORIZONTAL_ALIGNMENT_LEFT)
	text_at(title,Rect2(293,20,335,43),17,MUTED,HORIZONTAL_ALIGNMENT_LEFT,false)
	for i in 2:
		var key: String = ["undo","redo"][i]
		var caption: String = ["撤销","重做"][i]
		var rect := Rect2(645+84*i,20,76,40)
		if (undo_stack if i == 0 else redo_stack).is_empty():
			text_at(caption,rect,16,Color("b39e86"))
		else:
			button(key,caption,rect,false,16)
	button("dismiss","×",Rect2(828,20,40,40),false,24)
	box(Rect2(26,82,334,448),MINT,24)
	for i in 13:
		var c := Vector2(50+(i*79)%289,107+(i*47)%384)
		draw_circle(c,2.+i%3,Color("ffffff88"),true,-1,true)
	draw_texture_rect(main.get_texture(),Rect2(27,91,332,332),false)
	text_at("左右拖动旋转",Rect2(26,409,334,31),15,FOREST)
	button("left","‹",Rect2(82,455,49,44),false,26)
	button("front","正面",Rect2(140,455,106,44))
	button("right","›",Rect2(255,455,49,44),false,26)
	for i in 4:
		button("tab/"+str(i),TABS[i],Rect2(389+121*i,82,112,44),i == tab,18)
	if tab == 2:
		expressions()
	else:
		cards()
	if tab == 0:
		for i in SETS.size():
			button("page/"+str(i),SETS[i],Rect2(389+i*162,143,151,39),i == hair_page,16)
		swatches("tint",Portrait.HAIR,480,"发色")
	elif tab == 1:
		swatches("iris",Portrait.EYES,408,"瞳色")
		button("original","原版眼睛",Rect2(745,408,119,37),false,15)
		adjust("size","大小",433)
		adjust("gap","间距",667)
	elif tab == 3:
		for i in ACCESSORIES.size():
			button("group/"+str(i),ACCESSORIES[i],Rect2(389+i*121,143,112,39),i == accessory,15)
		swatches(COLORS[accessory],PALETTES[accessory],480,"镜框色" if accessory == 0 else "颜色")
	draw_line(Vector2(28,549),Vector2(868,549),RIM,1.)
	button("random","随机造型",Rect2(28,565,145,41))
	button("reset","恢复默认",Rect2(185,565,145,41))
	text_at("只修改这位同学",Rect2(510,567,180,38),15,MUTED)
	button("save","保存造型",Rect2(702,563,166,44),true,18)
