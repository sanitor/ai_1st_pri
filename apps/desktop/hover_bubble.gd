extends Control

const PAPER := Color("fff4d8")
const EDGE := Color("a65a28")
var paper := StyleBoxFlat.new()
const MAX_HEIGHT_FRACTION := .70
var tail_y := 0.
var pixels := 0
var panel: Window
var heading := Label.new()
var body := Label.new()
var measured_width := 0
var text := ""

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var regular := SystemFont.new()
	regular.font_names = PackedStringArray(["Arial","Segoe UI"])
	var bold := SystemFont.new()
	bold.font_names = PackedStringArray(["Arial Rounded MT Bold","Arial","Segoe UI"])
	bold.font_weight = 700
	# Some macOS images list PingFang without installing its font data.
	# Let Godot select the fallback when the collection is unavailable.
	var families := PackedStringArray(["Microsoft YaHei UI","YouYuan","幼圆"])
	if OS.get_name() == "macOS":
		var path := OS.get_system_font_path("PingFang SC",700)
		var file := FileAccess.open(path,FileAccess.READ) if not path.is_empty() else null
		if file and file.get_buffer(4).get_string_from_ascii() == "ttcf":
			families.insert(0,"PingFang SC")
	var chinese := SystemFont.new()
	chinese.font_weight = 700
	chinese.font_names = families
	bold.fallbacks = [chinese]

	# Other windows borrow the original classroom typeface from this control.
	var classroom := SystemFont.new()
	classroom.font_weight = 700
	classroom.font_names = PackedStringArray(["Arial Rounded MT","Arial Rounded MT Bold","Comic Sans MS","Segoe UI"])
	var fallback := SystemFont.new()
	fallback.font_names = PackedStringArray(["YouYuan","幼圆","Microsoft YaHei UI"])
	var rounded := FontVariation.new()
	rounded.base_font = fallback
	rounded.variation_embolden = 1.05
	classroom.fallbacks = [rounded]
	add_theme_font_override("font",classroom)
	for part in [heading,body]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		part.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		part.add_theme_font_override("font",bold if part == heading else regular)
		part.add_theme_color_override("font_color",Color("542c1d"))
		add_child(part)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	paper.bg_color = PAPER
	paper.border_color = EDGE
	paper.shadow_color = Color("632a1644")

# Layout is in desktop points, independent of character zoom.
func fit(width: int, available: int, scale_factor: float) -> void:
	var target := maxi(10,roundi(13.*scale_factor))
	if pixels != target:
		pixels = target
		measured_width = 0
		for part in [heading,body]:
			part.add_theme_font_size_override("font_size",pixels)
			part.add_theme_constant_override("line_spacing",0)
		var stroke := maxi(1,roundi(pixels*.1))
		paper.set_border_width_all(stroke)
		paper.set_corner_radius_all(roundi(pixels*1.05))
		paper.content_margin_left = roundi(pixels*.96)
		paper.content_margin_right = paper.content_margin_left
		paper.content_margin_top = paper.content_margin_left
		paper.content_margin_bottom = paper.content_margin_left
		paper.shadow_size = stroke
		paper.shadow_offset = Vector2(0,stroke)
		queue_redraw()
	if measured_width == 0:
		for part in [heading,body]:
			var font: Font = part.get_theme_font("font")
			measured_width = maxi(measured_width,ceili(font.get_multiline_string_size(part.text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x))
	var inset := paper.content_margin_top
	var inner := maxi(1,mini(width-2*inset,measured_width+4))
	heading.position = Vector2(inset,inset)
	heading.size.x = inner
	var title_height := heading.get_line_height()*heading.get_line_count()
	heading.size.y = title_height
	var total := title_height+2*inset
	if body.visible:
		total += roundi(pixels*.25)
		body.position = Vector2(inset,total-inset)
		body.size.x = inner
		var pitch := body.get_line_height()
		var capacity := maxi(1,floori((available-total)/float(pitch)))
		if body.max_lines_visible != capacity:
			body.max_lines_visible = capacity
		body.size.y = mini(capacity,body.get_line_count())*pitch
		total += roundi(body.size.y)
	size = Vector2(inner+2*inset,total)

func attach(root: Window) -> void:
	# A separate click-through surface keeps the 3D viewport and hit mask unchanged.
	panel = Window.new()
	panel.visible = false
	panel.force_native = true
	panel.borderless = true
	panel.transparent = true
	panel.transparent_bg = true
	panel.unfocusable = true
	panel.always_on_top = true
	panel.mouse_passthrough = true
	panel.min_size = Vector2i.ONE
	panel.initial_position = Window.WINDOW_INITIAL_POSITION_ABSOLUTE
	root.add_child(panel)
	panel.add_child(self)

func clear_content() -> void:
	text = ""
	heading.text = ""
	body.text = ""
	measured_width = 0
	hide()
	panel.hide()

func present(content: String, anchor: Vector2i, area: Rect2i, scale_factor: float, section := "", detail := "") -> void:
	var room := anchor.x-area.position.x
	visible = not content.is_empty() and room >= 100
	if not visible:
		panel.hide()
		return
	var detailed := not detail.is_empty()
	var title := content+"\n"+section if detailed else content
	if heading.text != title or body.text != detail:
		text = content
		heading.text = title
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if detailed else HORIZONTAL_ALIGNMENT_CENTER
		heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if detailed else TextServer.AUTOWRAP_OFF
		body.text = detail
		body.visible = detailed
		measured_width = 0
	var inset := ceili(3.*scale_factor)
	var tail := ceili(11.*scale_factor)
	var limit := 240. if not detailed else (440. if detail.length() > 160 else 336.)
	var width := mini(room,roundi(limit*scale_factor))
	fit(width-tail-2*inset,floori(area.size.y*MAX_HEIGHT_FRACTION)-2*inset,scale_factor)
	width = ceili(size.x)+tail+2*inset
	position = Vector2(inset,inset)
	var extent := Vector2i(width,ceili(size.y)+2*inset)
	var origin := Vector2i(anchor.x-width,clampi(anchor.y-extent.y/2,area.position.y,area.end.y-extent.y))
	# Clamping a tall bubble to the work area must not move its pointer
	# onto a different student.
	var edge := minf(size.y*.5,pixels*1.9)
	var tip := clampf(anchor.y-origin.y-inset,edge,size.y-edge)
	if tail_y != tip:
		tail_y = tip
		queue_redraw()
	if panel.size != extent:
		panel.size = extent
	if panel.position != origin:
		panel.position = origin
	if not panel.visible:
		panel.show()

func _draw() -> void:
	draw_style_box(paper,Rect2(Vector2.ZERO,size))
	var a := Vector2(size.x-paper.border_width_right*.5,tail_y)
	var reach := maxi(10,roundi(pixels*.8))
	var tip := a+Vector2(reach,1)
	var top := a-Vector2(0,reach*.58)
	var bottom := a+Vector2(0,reach*.58)
	draw_colored_polygon(PackedVector2Array([top,tip,bottom,bottom-Vector2(2,0),top-Vector2(2,0)]),PAPER)
	draw_polyline(PackedVector2Array([top,tip,bottom]),EDGE,paper.border_width_right,true)
