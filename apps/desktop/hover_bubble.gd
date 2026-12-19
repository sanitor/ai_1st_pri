extends Label

const PAPER := Color("fff4d8")
const EDGE := Color("a65a28")
var paper := StyleBoxFlat.new()
var pixels := 0
var panel: Window
var measured_text := ""
var content_width := 0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clip_text = false
	text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var latin := SystemFont.new()
	latin.font_weight = 700
	latin.font_names = PackedStringArray(["Arial Rounded MT","Arial Rounded MT Bold","Comic Sans MS","Segoe UI"])
	var chinese := SystemFont.new()
	chinese.font_names = PackedStringArray(["YouYuan","幼圆","Microsoft YaHei UI"])
	var rounded := FontVariation.new()
	rounded.base_font = chinese
	rounded.variation_embolden = 1.05
	latin.fallbacks = [rounded]
	add_theme_font_override("font",latin)
	add_theme_color_override("font_color",Color("542c1d"))
	add_theme_constant_override("line_spacing",-2)
	paper.bg_color = PAPER
	paper.border_color = EDGE
	paper.shadow_color = Color("632a1644")
	add_theme_stylebox_override("normal",paper)

static func font_pixels(height: float) -> int:
	return maxi(10,roundi(height*.067))

func fit(width: float, height: float) -> void:
	var target := font_pixels(height)
	if pixels != target:
		pixels = target
		measured_text = ""
		add_theme_font_size_override("font_size",pixels)
		var stroke := maxi(1,roundi(pixels*.12))
		paper.set_border_width_all(stroke)
		paper.set_corner_radius_all(roundi(pixels*1.05))
		paper.content_margin_left = roundi(pixels*1.1)
		paper.content_margin_right = paper.content_margin_left
		paper.content_margin_top = paper.content_margin_left
		paper.content_margin_bottom = paper.content_margin_left
		paper.shadow_size = stroke
		paper.shadow_offset = Vector2(0,stroke)
	if measured_text != text:
		measured_text = text
		var font := get_theme_font("font")
		content_width = ceili(font.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x)
	var fitted := minf(width,content_width+paper.content_margin_left*2+4)
	if size.x != fitted:
		size.x = fitted
	var lines := mini(7,get_line_count())
	size.y = paper.content_margin_top+paper.content_margin_bottom+lines*get_line_height()+(lines-1)*get_theme_constant("line_spacing")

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
	measured_text = ""
	content_width = 0
	hide()
	panel.hide()

func present(content: String, anchor: Vector2i, area: Rect2i, height: float) -> void:
	var room := anchor.x-area.position.x
	visible = not content.is_empty() and room >= 100
	if not visible:
		panel.hide()
		return
	var detailed := content.count("\n") >= 2
	if text != content:
		autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if detailed else TextServer.AUTOWRAP_OFF
		max_lines_visible = 7 if detailed else -1
		text = content
	var inset := 5
	var tail := maxi(10,roundi(height*.053))
	var limit := clampf(height*1.65,280.,550.) if detailed else clampf(height*.94,184.,360.)
	var width := mini(room,roundi(limit))
	fit(width-tail-2*inset,height)
	width = ceili(size.x)+tail+2*inset
	position = Vector2(inset,inset)
	var extent := Vector2i(width,ceili(size.y)+2*inset)
	var origin := Vector2i(anchor.x-width,clampi(anchor.y-extent.y/2,area.position.y,area.end.y-extent.y))
	if panel.size != extent:
		panel.size = extent
	if panel.position != origin:
		panel.position = origin
	if not panel.visible:
		panel.show()

func _draw() -> void:
	var a := Vector2(size.x-paper.border_width_right*.5,size.y*.5)
	var reach := maxi(10,roundi(pixels*.8))
	var tip := a+Vector2(reach,1)
	var top := a-Vector2(0,reach*.58)
	var bottom := a+Vector2(0,reach*.58)
	draw_colored_polygon(PackedVector2Array([top,tip,bottom,bottom-Vector2(2,0),top-Vector2(2,0)]),PAPER)
	draw_polyline(PackedVector2Array([top,tip,bottom]),EDGE,paper.border_width_right,true)
