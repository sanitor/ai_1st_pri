extends Node2D

# Only the two small controls live in the desktop column. Settings have their
# own transient surface, so opening them never changes the 3D projection.
signal action(key: String)
const INK := Color("583122")
const EDGE := Color("aa612c")
const PAPER := Color("fff4d8")
const ALERT := Color("ffb454")
var font: Font
var gear := Rect2()
var pages := Rect2()
var empty := Rect2()
var panel := Window.new()
var buttons := {}
var state := []
var filtered := false
var summaries := false
var alert := false
var page_text := ""
var unit := 1.
var title_bar: Control
var heading: Label
var note: Label

func box(color: Color, radius: int, border := 1) -> StyleBoxFlat:
	var shape := StyleBoxFlat.new()
	shape.bg_color = color
	shape.border_color = EDGE
	shape.set_corner_radius_all(radius)
	shape.set_border_width_all(border)
	return shape

func setup(root: Window, face: Font) -> void:
	font = face
	z_index = 8
	root.add_child(self)
	panel.visible = false
	panel.force_native = true
	panel.borderless = true
	panel.unfocusable = true
	panel.always_on_top = true
	panel.transparent = true
	panel.transparent_bg = true
	panel.initial_position = Window.WINDOW_INITIAL_POSITION_ABSOLUTE
	panel.close_requested.connect(panel.hide)
	root.add_child(panel)
	var base := Panel.new()
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.add_theme_stylebox_override("panel",box(PAPER,20,2))
	panel.add_child(base)
	heading = caption("教室设置")
	note = caption("")
	title_bar = preload("res://desktop_popup.gd").add_title_bar(panel)
	for key in ["close","filter","summaries","portrait","quit","minus","reset","plus","prev","next"]:
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_font_override("font",font)
		for theme in ["font_color","font_hover_color","font_pressed_color"]:
			button.add_theme_color_override(theme,INK)
		button.add_theme_color_override("font_disabled_color",Color("a78865"))
		button.add_theme_stylebox_override("normal",box(Color("ffe6b4"),12))
		button.add_theme_stylebox_override("hover",box(Color("ffd28b"),12))
		button.add_theme_stylebox_override("pressed",box(ALERT,12))
		button.add_theme_stylebox_override("disabled",box(Color("f3e5cc"),12,0))
		button.pressed.connect(emit_action.bind(key))
		panel.add_child(button)
		buttons[key] = button

func caption(value: String) -> Label:
	var item := Label.new()
	item.text = value
	item.add_theme_font_override("font",font)
	item.add_theme_color_override("font_color",INK)
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(item)
	return item

func emit_action(key: String) -> void:
	action.emit(key)

func hit(point: Vector2) -> String:
	if gear.has_point(point):
		return "gear"
	if pages.has_point(point):
		return "next"
	if empty.has_point(point):
		return "filter"
	return ""

func place(item: Control, rect: Rect2, px: int, scale: float) -> void:
	item.add_theme_font_size_override("font_size",roundi(px*scale))
	item.position = (rect.position*scale).round()
	item.size = (rect.size*scale).round()

func open(overlay) -> void:
	preload("res://desktop_popup.gd").show_centered(panel,overlay.window)

func refresh(overlay, projects, online: bool) -> void:
	var root: Window = overlay.window
	var show_empty: bool = projects.attention_only and projects.project_ids.is_empty() and online
	alert = projects.other_page_attention and online
	var snapshot := [root.size,root.position,overlay.last_area,overlay.last_dpi,overlay.logical_height,
		projects.page,projects.page_count,projects.attention_only,summaries,alert,show_empty,projects.project_ids.size(),projects.groups.size()]
	if state == snapshot:
		return
	state = snapshot
	filtered = projects.attention_only
	page_text = "%d/%d"%[projects.page+1,projects.page_count]
	unit = clampf(overlay.seat_height/180.,.75,2.5)
	var diameter := roundf(unit*21.)
	var x := root.size.x-diameter-2.
	gear = Rect2(x,2,diameter,diameter)
	pages = Rect2() if projects.page_count == 1 else Rect2(x-2,roundf(overlay.seat_height*.35),diameter+4,diameter*.81)
	empty = Rect2()
	if show_empty:
		empty = Rect2(root.size.x*.06,overlay.seat_height*.38,root.size.x*.88,roundf(unit*29.))
	queue_redraw()
	var s := minf(clampf(overlay.last_dpi/96.,1.,2.),minf(overlay.last_area.size.x/248.,overlay.last_area.size.y/293.))
	var extent := Vector2i((Vector2(248,293)*s).round())
	if panel.size != extent:
		panel.size = extent
		if panel.visible:
			panel.position = preload("res://desktop_popup.gd").center(panel,root.current_screen)
	title_bar.size = (Vector2(204,44)*s).round()
	place(heading,Rect2(16,10,170,28),17,s)
	buttons.close.text = "×"
	place(buttons.close,Rect2(206,9,28,28),19,s)
	buttons.filter.text = "仅显示需关注     "+("开" if projects.attention_only else "关")
	buttons.filter.add_theme_stylebox_override("normal",box(ALERT if projects.attention_only else Color("ffe6b4"),12))
	place(buttons.filter,Rect2(14,46,220,35),15,s)
	buttons.summaries.text = "悬停任务摘录     "+("开" if summaries else "关")
	buttons.summaries.add_theme_stylebox_override("normal",box(ALERT if summaries else Color("ffe6b4"),12))
	place(buttons.summaries,Rect2(14,90,220,35),15,s)
	buttons.minus.text = "−"
	buttons.reset.text = "大小  %d%%"%roundi(overlay.logical_height/1.8)
	buttons.plus.text = "+"
	buttons.minus.disabled = overlay.logical_height <= 90
	buttons.plus.disabled = overlay.logical_height >= 320
	place(buttons.minus,Rect2(14,134,40,32),18,s)
	place(buttons.reset,Rect2(61,134,126,32),14,s)
	place(buttons.plus,Rect2(194,134,40,32),18,s)
	buttons.prev.text = "上一页"
	buttons.next.text = "下一页"+(" !" if alert else "")
	for key in ["prev","next"]:
		buttons[key].disabled = projects.page_count == 1
		place(buttons[key],Rect2(14 if key == "prev" else 129,175,105,32),14,s)
	note.text = "%d / %d 个项目     第 %d / %d 页"%[projects.project_ids.size(),projects.groups.size(),projects.page+1,projects.page_count]
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place(note,Rect2(8,212,232,28),13,s)
	buttons.portrait.text = "学生造型"
	buttons.portrait.disabled = projects.seats.is_empty()
	buttons.quit.text = "退出"
	place(buttons.portrait,Rect2(14,247,139,32),15,s)
	place(buttons.quit,Rect2(161,247,73,32),15,s)

func badge(rect: Rect2, text: String, hot: bool) -> void:
	draw_style_box(box(ALERT if hot else PAPER,roundi(rect.size.y*.43)),rect)
	var px := roundi(unit*(11 if rect == empty else 10))
	while px > 7 and font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > rect.size.x-3:
		px -= 1
	var baseline := rect.get_center().y+(font.get_ascent(px)-font.get_descent(px))*.5
	draw_string(font,Vector2(rect.position.x,baseline),text,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,px,INK)

func _draw() -> void:
	if state.is_empty():
		return
	var center := gear.get_center()
	var radius := gear.size.x*.5
	draw_circle(center,radius,ALERT if filtered else PAPER,true,-1,true)
	draw_circle(center,radius,EDGE,false,1.2*unit,true)
	for n in 8:
		var v := Vector2.from_angle(n*TAU/8.)*radius
		draw_line(center+v*.43,center+v*.68,INK,2.25*unit,true)
	draw_circle(center,radius*.42,INK,false,2.*unit,true)
	if pages.has_area():
		badge(pages,page_text,alert)
	if empty.has_area():
		badge(empty,"暂无待办 · 查看全部",false)
