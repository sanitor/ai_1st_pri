extends Node2D

# Canvas units are pixels at the 136 x 180 desktop size.
var row := 0
var header := 0
var row_count := 1
var row_step := 0.
var column := 0.
var column_count := 1
var dock_left := false
var is_error := false
var asking := false
static var question_mark := PackedVector2Array()
var sleeping := false
var phase := 0.
var reveal := 0.

var sheet := OS.get_cmdline_user_args().has("--sheet")

func _ready() -> void:
	# D3D12 on Godot 4.5.1 can corrupt the first bubble and toolbar
	# when resolving a transparent 2D MSAA viewport. Keep 3D AA unchanged.
	if RenderingServer.get_current_rendering_driver_name() != "d3d12":
		visibility_changed.connect(update_smoothing)
	get_viewport().size_changed.connect(layout)

func update_smoothing() -> void:
	if is_inside_tree():
		var any_visible := visible
		if not any_visible:
			for child in get_parent().get_children():
				if child != self and child.get_script() == get_script() and child.visible:
					any_visible = true
					break
		get_viewport().msaa_2d = Viewport.MSAA_4X if any_visible else Viewport.MSAA_DISABLED

func breathe(anchor: Vector2, pixels: float, breath: float, amount: float) -> void:
	sleeping = true
	asking = false
	is_error = false
	visible = true
	reveal = amount
	position = anchor
	scale = Vector2.ONE*maxf(.001,pixels*(.23+.27*breath)*amount/16.)
	queue_redraw()

func present(error: bool, cycle: float, amount: float, question := false) -> void:
	sleeping = false
	asking = question
	is_error = error
	phase = TAU*fposmod(cycle,1.)
	reveal = amount
	visible = true
	layout()
	queue_redraw()

func layout() -> void:
	if not is_inside_tree():
		return
	if sleeping:
		return
	var size := get_viewport_rect().size
	size.x /= column_count
	size.y = size.y-header-row_step*(row_count-1) if row_step else size.y/row_count
	var unit := minf(size.x/136.,size.y/180.)
	var bob := .85*sin(phase*3.)
	var center := Vector2(size.x*(column+.5),header+size.y*.5+row*(row_step if row_step else size.y))+Vector2(41. if dock_left else -41.,-66.+bob)*unit
	if sheet:
		# The side and rear columns crop up to 59 px from the left.
		center.x = maxf(center.x,60.+19.*unit)
	var pop := reveal*(1.+.14*sin(PI*reveal))
	scale = Vector2.ONE*maxf(.001,pop*unit)
	position = center+Vector2(-13 if dock_left else 13,15)*unit*(1.-pop)

func bubble_contour() -> PackedVector2Array:
	# Mirror only the outline so the question mark stays readable.
	var direction := -1. if dock_left else 1.
	var contour := PackedVector2Array()
	for i in 96:
		if i == 10:
			contour.append(Vector2(15.3*direction,16.6))
		if i < 10 or i > 14:
			contour.append(Vector2.from_angle(TAU*i/96.)*Vector2(17.8*direction,15.3))
	return contour

func _draw() -> void:
	if sleeping:
		var center := Vector2(16.8,-1.8)
		draw_circle(center,16.,Color("9bdef6bd"),true,-1,true)
		draw_circle(center,16.,Color("538ba9"),false,1.45,true)
		draw_arc(center,14.5,2.95,5.95,32,Color("e5faff"),1.6,true)
		draw_arc(center,11.,3.69,4.52,12,Color.WHITE,3.,true)
		draw_circle(center+Vector2(7,8),1.9,Color("efffff"),true,-1,true)
		return
	var contour := bubble_contour()
	var shadow := PackedVector2Array()
	for point in contour:
		shadow.append(point+Vector2(0,1.25))
	draw_colored_polygon(shadow,Color("67391245"))
	draw_colored_polygon(contour,Color("fff9e9"))
	contour.append(contour[0])
	draw_polyline(contour,Color("aa7145"),1.12,false)
	if asking:
		if question_mark.is_empty():
			var curve := Curve2D.new()
			curve.bake_interval = .5
			curve.add_point(Vector2(-6,-5),Vector2.ZERO,Vector2(0,-8))
			curve.add_point(Vector2(6,-5),Vector2(0,-8),Vector2(0,5))
			curve.add_point(Vector2(0,4),Vector2(0,-5))
			question_mark = curve.get_baked_points()
		draw_polyline(question_mark,Color("276f78"),4.4)
		draw_circle(Vector2(0,9),2.45,Color("276f78"),true,-1,true)
	elif is_error:
		scribble()
	else:
		bulb()

func scribble() -> void:
	# One continuous stroke. Animate both the loops and their crossing points.
	var ink := PackedVector2Array()
	var turn := .36*sin(phase*7.)-.25
	for i in 161:
		var u := float(i)/160.
		var a := u*TAU*3.85
		var x := 6.*(u-.5)+8.6*cos(a+.42*sin(phase*9.+a*.6))
		var y := 7.8*sin(a*1.37+phase*5.)+.85*sin(a*2.+phase*11.)
		ink.append(Vector2(x,y).rotated(turn))
	for i in ink.size()-1:
		draw_line(ink[i],ink[i+1],Color("522e27"),1.38)
		draw_circle(ink[i],.69,Color("522e27"))

func bulb() -> void:
	var glow := pow(.5+.5*cos(phase*4.),2.)
	var amber := Color("b56918")
	var gold := Color("ffbc23").lerp(Color("ffe55a"),glow)
	for i in 5:
		var ray := Vector2.from_angle(-PI+i*PI/4.)
		var origin := Vector2(0,-1.4)
		draw_line(origin+ray*8.7,origin+ray*(10.1+1.85*glow),Color("f49715"),1.45)
	draw_line(Vector2(0,4),Vector2(0,10),Color("634033"),6.)
	draw_circle(Vector2(0,9.7),1.8,Color("634033"),true,-1,true)
	draw_line(Vector2(-2.8,8.5),Vector2(2.8,8),Color("ca9980"),1.15)
	draw_line(Vector2(0,1),Vector2(0,7),amber,8.)
	draw_circle(Vector2(0,-1.4),6.75,amber,true,-1,true)
	draw_line(Vector2(0,1),Vector2(0,5.8),gold,5.7)
	draw_circle(Vector2(0,-1.4),5.55,gold,true,-1,true)
	draw_arc(Vector2(0,-1.4),3.7,3.46,4.54,12,Color.WHITE,1.65)
	draw_polyline(PackedVector2Array([Vector2(-2,.3),Vector2(0,2.5),Vector2(2,.3)]),amber,1.1)
	draw_line(Vector2(0,2),Vector2(0,5.6),amber,1.1)
	for side in [-1.,1.]:
		var center := Vector2(10.8*side,5.2)
		var r: float = 1.9+1.4*side*cos(phase*4.)
		var star := PackedVector2Array()
		for i in 8:
			star.append(center+Vector2.from_angle(i*PI/4.)*r*(1. if i%2 == 0 else .32))
		draw_colored_polygon(star,Color("ffac14"))
