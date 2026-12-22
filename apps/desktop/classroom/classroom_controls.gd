extends Node2D

const Ui := preload("res://classroom/language.gd")

# Only the two small controls live in the desktop column. Settings have their
# own transient surface, so opening them never changes the 3D projection.
signal action(key: String)
const INK := Color("583122")
const EDGE := Color("aa612c")
const PAPER := Color("fff4d8")
const ALERT := Color("ffb454")
var font: Font
var gear := Rect2()
var exit_button := Rect2()
var page := Panel.new()
var desired := Vector2i.ZERO
var project_caption: Label
var member_caption: Label
var outfit_labels := []
const SIZE := Vector2i(348,678)
var feed: RefCounted
var folder_index := 0
var source_caption: Label
var connection: Label
var hint: Label
const DesktopPopup := preload("res://overlay/desktop_popup.gd")
var pages := Rect2()
var empty := Rect2()
var panel := Window.new()
var buttons := {}
var state := []
var is_demo := false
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
	panel.title = "AI 一小 · 教室设置"
	panel.always_on_top = true
	panel.transparent = true
	panel.transparent_bg = true
	panel.initial_position = Window.WINDOW_INITIAL_POSITION_ABSOLUTE
	panel.close_requested.connect(emit_action.bind("close"))
	root.add_child(panel)
	panel.add_child(page)
	page.size = SIZE
	page.add_theme_stylebox_override("panel",box(PAPER,20,2))
	source_caption = caption("")
	connection = caption("")
	hint = caption("")
	for item in [source_caption,connection,hint]:
		item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		item.clip_text = true
	heading = caption("教室设置")
	note = caption("")
	project_caption = caption("")
	member_caption = caption("")
	for label in [project_caption,member_caption]:
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_bar = DesktopPopup.add_title_bar(panel,page)
	title_bar.size = Vector2(218,48)
	var keys := ["location","download","recheck","source_prev","source_next","folder_add","folder_next","folder_remove","language","close","filter","summaries","portrait","minus","reset","plus","prev","next",
		"project_prev","project_next","member_prev","member_next"]
	var palette := preload("res://classroom/project_rows.gd").PALETTES
	for part in palette.size():
		outfit_labels.append(caption(""))
		for i in palette[part].size():
			keys.append("uniform/%d/%d"%[part,i])
	for key in keys:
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
		page.add_child(button)
		buttons[key] = button

func caption(value: String) -> Label:
	var item := Label.new()
	item.text = value
	item.add_theme_font_override("font",font)
	item.add_theme_color_override("font_color",INK)
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	page.add_child(item)
	return item

func emit_action(key: String) -> void:
	action.emit(key)

func hit(point: Vector2) -> String:
	if exit_button.has_point(point):
		return "quit"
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
	page.show()
	show_page(SIZE,desired,overlay.window)

func show_page(canvas: Vector2i, extent: Vector2i, root: Window) -> void:
	var middle := panel.position+panel.size/2
	var screen := panel.current_screen if panel.visible else root.current_screen
	panel.content_scale_size = canvas
	panel.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	panel.size = extent
	if panel.visible:
		var area := DisplayServer.screen_get_usable_rect(screen)
		panel.position = (middle-extent/2).clamp(area.position,area.end-extent)
	else:
		DesktopPopup.show_centered(panel,root)

func layout_source(online: bool) -> void:
	var spec: Dictionary = feed.spec()
	source_caption.text = Ui.text("来源 · ")+spec.label
	if spec.get("experimental",false):
		source_caption.text += Ui.text("（实验）")
	place(source_caption,Rect2(55,51,238,33),16,1.)
	for key in ["source_prev","source_next"]:
		var button: Button = buttons[key]
		button.text = "‹" if key == "source_prev" else "›"
		button.disabled = is_demo or feed.catalog.size() < 2
		place(button,Rect2(16 if key == "source_prev" else 298,51,34,33),20,1.)
	connection.text = Ui.text("已连接") if online else feed.offline_text()
	if is_demo:
		connection.text = Ui.text("演示模式 · 未连接真实项目")
	elif online and not feed.warning.is_empty():
		connection.text = Ui.text("已连接 · %s（已测 %s）") % [feed.warning,spec.version]
	place(connection,Rect2(12,85,324,26),14,1.)
	var can_edit: bool = spec.get("folders",false) and not is_demo
	hint.visible = not can_edit
	hint.text = Ui.text(spec.help) if not is_demo else Ui.text("演示模式无需安装其他应用")
	place(hint,Rect2(12,113,324,31),13,1.)
	for key in ["folder_add","folder_next","folder_remove"]:
		buttons[key].visible = can_edit
	if can_edit:
		var count: int = feed.folders.size()
		buttons.folder_add.text = Ui.text("添加目录")
		buttons.folder_add.tooltip_text = Ui.text(spec.help)
		buttons.folder_remove.text = "−"
		buttons.folder_remove.tooltip_text = Ui.text("移除目录")
		buttons.folder_remove.disabled = count == 0
		buttons.folder_next.disabled = count < 2
		var path: String = feed.folders[folder_index%count] if count else ""
		buttons.folder_next.text = ("%d/%d  "%[folder_index%count+1,count]+path.get_file()) if count else Ui.text("暂无目录")
		buttons.folder_next.clip_text = true
		buttons.folder_next.tooltip_text = path
		place(buttons.folder_add,Rect2(16,114,100,32),14,1.)
		place(buttons.folder_next,Rect2(122,114,169,32),14,1.)
		place(buttons.folder_remove,Rect2(298,114,34,32),18,1.)

	layout_installation()

func layout_installation() -> void:
	var path: String = feed.location()
	var url: String = feed.download()
	var details := PackedStringArray()
	for field in ["desktop","cli","runtime"]:
		var value: String = feed.installation.get(field,"")
		if not value.is_empty() and not details.has(value):
			details.append(value)
	buttons.location.visible = not is_demo and not path.is_empty()
	buttons.location.text = Ui.text("显示位置")
	buttons.location.tooltip_text = "\n".join(details)
	buttons.download.visible = not is_demo and not url.is_empty()
	buttons.download.text = Ui.text("修复安装" if feed.needs_repair() else "下载桌面版")
	buttons.download.tooltip_text = url
	buttons.recheck.visible = not is_demo
	buttons.recheck.text = Ui.text("检测中…" if feed.checking else "重新检测")
	var count := 1 + int(buttons.location.visible) + int(buttons.download.visible)
	var width := int((316 - 8*(count-1))/float(count))
	var x := 16
	for key in ["location","download","recheck"]:
		if buttons[key].visible:
			place(buttons[key],Rect2(x,154,width,32),13,1.)
			x += width+8

func layout_options(projects, seat: Dictionary, colors: Array) -> void:
	var available := not seat.is_empty()
	var members: Array = projects.groups[seat.projectId] if available else []
	project_caption.text = Ui.text("项目服装 · ")+str(seat.projectName) if available else Ui.text("暂无项目")
	member_caption.text = "%d/%d  %s · %s"%[members.find(seat)+1,members.size(),seat.agent,seat.workspace] if available else Ui.text("暂无成员")
	place(project_caption,Rect2(55,410,238,34),17,1.)
	place(member_caption,Rect2(55,578,238,33),15,1.)
	for name in ["project","member"]:
		for side in ["prev","next"]:
			var button: Button = buttons[name+"_"+side]
			button.text = "‹" if side == "prev" else "›"
			button.disabled = (projects.groups.size() if name == "project" else members.size()) <= 1
			place(button,Rect2(16 if side == "prev" else 298,410 if name == "project" else 578,34,33),20,1.)
	for part in projects.PALETTES.size():
		var y: int = 453+part*40
		outfit_labels[part].text = Ui.text(projects.PARTS[part])
		place(outfit_labels[part],Rect2(21,y,54,33),15,1.)
		for i in projects.PALETTES[part].size():
			var button: Button = buttons["uniform/%d/%d"%[part,i]]
			var selected: bool = available and colors[part] == i
			var tint := Color(projects.PALETTES[part][i])
			button.disabled = not available
			button.text = "✓" if selected else ""
			button.tooltip_text = Ui.text(projects.CHOICES[part][i])
			for theme in ["font_color","font_hover_color","font_pressed_color"]:
				button.add_theme_color_override(theme,INK if tint.get_luminance()>.51 else Color.WHITE)
			for mode in ["normal","hover","pressed"]:
				var shape := box(tint,16,3 if selected or mode == "hover" else 1)
				shape.border_color = INK if selected else (EDGE if mode == "hover" else Color("cda57b"))
				button.add_theme_stylebox_override(mode,shape)
			place(button,Rect2(69+i*38,y,32,32),16,1.)
	buttons.portrait.text = Ui.text("编辑这位同学的造型  ›")
	buttons.portrait.disabled = not available
	place(buttons.portrait,Rect2(16,623,316,38),16,1.)

func layout_tools(width: int, stride: int, height: int, page_count: int) -> void:
	# Keep controls against the upper right edge as members expand to the left.
	var diameter := floorf(stride*19./136.)
	var y := roundf((roundf(height*.16)-diameter)*.5)
	var x := width-y-2.*diameter-roundf(diameter*.18)
	gear = Rect2(x,y,diameter,diameter)
	exit_button = Rect2(x+diameter+roundf(diameter*.18),y,diameter,diameter)
	pages = Rect2() if page_count == 1 else Rect2(x-diameter*2.48,y,diameter*2.18,diameter)

func refresh(overlay, projects, online: bool, default_blue: bool) -> void:
	var root: Window = overlay.window
	var show_empty: bool = projects.attention_only and projects.project_ids.is_empty() and online
	alert = projects.other_page_attention and online
	var seat: Dictionary = projects.selected() if panel.visible and page.visible else {}
	var colors: Array = projects.outfit(seat.projectId,default_blue) if not seat.is_empty() else []
	var snapshot := [online,is_demo,feed.source,feed.reason,feed.checking,feed.installation,feed.warning,feed.folders,folder_index,Ui.locale,seat.get("id",""),seat.get("workspace",""),seat.get("projectName",""),seat.get("agent",""),colors,
		projects.groups[seat.projectId].map(func(s): return s.id) if not seat.is_empty() else [],root.size,root.position,overlay.last_area,overlay.last_dpi,overlay.logical_height,
		projects.page,projects.page_count,projects.attention_only,summaries,alert,show_empty,projects.project_ids.size(),projects.groups.size()]
	if state == snapshot:
		return
	state = snapshot
	filtered = projects.attention_only
	page_text = "%d/%d"%[projects.page+1,projects.page_count]
	unit = clampf(overlay.seat_height/180.,.75,2.5)
	layout_tools(root.size.x,overlay.desk_width(),overlay.seat_height,projects.page_count)
	empty = Rect2()
	if show_empty:
		empty = Rect2(root.size.x*.06,overlay.header+overlay.seat_height*.61,root.size.x*.88,roundf(unit*29.))
	queue_redraw()
	var s := minf(overlay.panel_scale(1.5),minf(overlay.last_area.size.x/float(SIZE.x),overlay.last_area.size.y/float(SIZE.y)))
	desired = Vector2i((Vector2(SIZE)*s).round())
	if not page.visible:
		return
	if panel.visible and panel.size != desired:
		show_page(SIZE,desired,root)
	panel.title = Ui.text("AI 一小 · 教室设置")
	heading.text = Ui.text("教室设置 · 演示" if is_demo else "教室设置")
	place(heading,Rect2(16,9,202,34),18,1.)
	buttons.language.text = "中文" if Ui.locale == "en" else "English"
	place(buttons.language,Rect2(218,10,74,32),14,1.)
	buttons.close.text = "×"
	place(buttons.close,Rect2(300,10,32,32),19,1.)
	layout_source(online)
	buttons.filter.text = Ui.text("仅显示需关注")+"     "+Ui.text("开" if projects.attention_only else "关")
	buttons.summaries.text = Ui.text("悬停任务摘录")+"     "+Ui.text("开" if summaries else "关")
	for key in ["filter","summaries"]:
		var on: bool = projects.attention_only if key == "filter" else summaries
		buttons[key].add_theme_stylebox_override("normal",box(ALERT if on else Color("ffe6b4"),12))
		place(buttons[key],Rect2(16,197 if key == "filter" else 241,316,36),16,1.)
	buttons.minus.text = "−"
	buttons.reset.text = Ui.text("大小  %d%%")%roundi(overlay.logical_height/1.8)
	buttons.plus.text = "+"
	buttons.minus.disabled = overlay.logical_height <= 90
	buttons.plus.disabled = overlay.logical_height >= 320
	place(buttons.minus,Rect2(16,285,46,33),18,1.)
	place(buttons.reset,Rect2(70,285,208,33),15,1.)
	place(buttons.plus,Rect2(286,285,46,33),18,1.)
	buttons.prev.text = Ui.text("上一页")
	buttons.next.text = Ui.text("下一页")+(" !" if alert else "")
	for key in ["prev","next"]:
		buttons[key].disabled = projects.page_count == 1
		place(buttons[key],Rect2(16 if key == "prev" else 178,326,154,32),14,1.)
	note.text = Ui.text("%d / %d 个项目     第 %d / %d 页")%[projects.project_ids.size(),projects.groups.size(),projects.page+1,projects.page_count]
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place(note,Rect2(12,363,324,29),14,1.)
	layout_options(projects,seat,colors)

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
	var cross := exit_button.get_center()
	draw_circle(cross,radius,Color("ffddc4"),true,-1,true)
	draw_circle(cross,radius,EDGE,false,1.2*unit,true)
	for side in [-1.,1.]:
		var line := Vector2(radius*.38,radius*.38*side)
		draw_line(cross-line,cross+line,INK,2.*unit,true)
	if pages.has_area():
		badge(pages,page_text,alert)
	if empty.has_area():
		badge(empty,Ui.text("暂无待办 · 查看全部"),false)
