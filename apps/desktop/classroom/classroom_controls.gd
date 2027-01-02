extends Node2D

const Ui := preload("res://classroom/language.gd")

# Settings use a separate surface to keep the classroom projection stable.
signal action(key: String)
const INK := Color("583122")
const EDGE := Color("aa612c")
const PAPER := Color("fff4d8")
const ALERT := Color("ffb454")
var font: Font
var updates := preload("res://classroom/updates.gd").new()
var update_label: Label
var board := Rect2()
const SIGN_SIZE := Vector2(110,34)
const HOST_FONT_SIZE := 12
var sign: Texture2D
var host_label: Label
var logo: Texture2D
var minimize := Rect2()
var source_name := ""
var rooms
var room_key := ""
var source_details := ""
var source_list
var drag_area: Control
var tool_areas := []
var hot := ""
var hover_time := 0
const TOOLTIPS := {"minimize":"最小化","restore":"恢复窗口","gear":"设置","quit":"退出"}

var about_icon: TextureRect
const REPO := "https://github.com/sanitor/ai_1st_pri"
const LINKS := {"github":REPO,"releases":REPO+"/releases","issues":REPO+"/issues"}
var gear := Rect2()
var exit_button := Rect2()
var page := Panel.new()
var desired := Vector2i.ZERO
var project_caption: Label
var member_caption: Label
const Uniform := preload("res://render/uniform.gd")
const Preview := preload("res://overlay/uniform_preview.gd")
const Portrait := preload("res://render/portrait.gd")
var study_ref: WeakRef
var mannequin: Preview
var samples: Preview
var preview := TextureRect.new()
var dragging := false
var garment_tab := 0
var style_hint: Label
const SIDE := 208
const SIZE := Vector2i(1104,696)
const DETAIL := Color("fff9ed")
var expanded := false
var detail_title: Label
var cards := []
const TABS := ["来源","应用设置","外观","关于"]
const ACCENT := Color("226957")
# Keep persisted tab IDs stable while showing App Settings first.
const NAV_ORDER := [1,0,2,3]
const Metrics := preload("res://classroom/settings_metrics.gd")
const BODY := Metrics.BODY
const TITLE := Metrics.TITLE
var tab := 1
var app_scroll: ScrollContainer
var app_content: Control
var app_labels := {}
var row_y := 0
const APP_KEYS := ["dock_reset","dock_screen","dock_side","language/zh","language/en","filter","privacy","summaries","questions","minus","reset","plus"]
const SWITCHES := ["filter","privacy","summaries","questions","update_check","update_download"]
var agent := false
var section: Label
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
var privacy := false
var summaries := false:
	get:
		return summaries and not privacy
var alert := false
var minimized := false
var page_text := ""
var unit := 1.
var title_bar: Control
var heading: Label
var note: Label
var gnome_bridge := false

func box(color: Color, radius: int, border := 1) -> StyleBoxFlat:
	var shape := StyleBoxFlat.new()
	shape.bg_color = color
	shape.border_color = EDGE
	shape.set_corner_radius_all(radius)
	shape.set_border_width_all(border)
	return shape

func setup(study, face: Font) -> void:
	var root: Window = study.root
	gnome_bridge = study.overlay != null and study.overlay.gnome_bridge
	study_ref = weakref(study)
	font = face
	z_index = 8
	root.add_child(self)
	# A one-shot 3D viewport can resolve partially on D3D12. Use the
	# same baked wood texture for every window, including after recreation.
	var plank := Image.load_from_file(ProjectSettings.globalize_path("res://render/class_sign.png"))
	if plank:
		plank.generate_mipmaps()
		sign = ImageTexture.create_from_image(plank)
	host_label = Label.new()
	host_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host_label.add_theme_font_override("font",font)
	host_label.add_theme_color_override("font_color",INK)
	host_label.clip_text = true
	host_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	host_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	host_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(host_label)
	# Keep cursor hints local to this window and leave the settings cursor alone.
	drag_area = Control.new()
	drag_area.mouse_default_cursor_shape = Control.CURSOR_MOVE
	add_child(drag_area)
	for i in 3:
		var area := Control.new()
		area.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		add_child(area)
		tool_areas.append(area)
	if DisplayServer.get_name() != "headless":
		var image := Image.new()
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24"><path d="M12 1L17 6H13.5V10.5H18V7L23 12L18 17V13.5H13.5V18H17L12 23L7 18H10.5V13.5H6V17L1 12L6 7V10.5H10.5V6H7Z" fill="#252525" stroke="white" stroke-width="1.2" stroke-linejoin="round"/></svg>'
		if image.load_svg_from_string(svg) == OK:
			Input.set_custom_mouse_cursor(ImageTexture.create_from_image(image),Input.CURSOR_MOVE,Vector2(12,12))
			tree_exiting.connect(func(): Input.set_custom_mouse_cursor(null,Input.CURSOR_MOVE))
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
	page.add_theme_stylebox_override("panel",box(DETAIL,22,1))
	page.draw.connect(draw_frame)
	detail_title = caption("")
	for i in 2:
		var card := Panel.new()
		card.add_theme_stylebox_override("panel",box(Color("fffefb"),16,0))
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.add_child(card)
		cards.append(card)
	cards[1].add_theme_stylebox_override("panel",box(Color("cce8da"),24,0))
	page.add_child(preview)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.mouse_default_cursor_shape = Control.CURSOR_DRAG
	preview.gui_input.connect(rotate_garment)
	style_hint = caption("")
	style_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	section = caption("")
	section.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	source_caption = caption("")
	connection = caption("")
	hint = caption("")
	for item in [source_caption,connection,hint]:
		item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		item.clip_text = true
	about_icon = TextureRect.new()
	about_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var image := Image.load_from_file(ProjectSettings.globalize_path("res://classroom.svg"))
	if image:
		about_icon.texture = ImageTexture.create_from_image(image)
	page.add_child(about_icon)
	heading = caption("教室设置")
	note = caption("")
	app_scroll = ScrollContainer.new()
	app_content = Control.new()
	app_scroll.position = Vector2(234,72)
	app_scroll.size = Vector2(858,606)
	app_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var bar := app_scroll.get_v_scroll_bar()
	var track := box(Color.TRANSPARENT,4,0)
	track.content_margin_left = 7
	bar.add_theme_stylebox_override("scroll",track)
	for mode in ["grabber","grabber_highlight","grabber_pressed"]:
		var thumb := box(Color("d3bfa1") if mode == "grabber" else Color("b39370"),4,0)
		bar.add_theme_stylebox_override(mode,thumb)
	page.add_child(app_scroll)
	app_scroll.add_child(app_content)
	for title in ["语言","缩放","运行帧率","停靠位置","软件更新","更新频道"]:
		var label := caption("")
		label.reparent(app_content,false)
		app_labels[title] = label
	update_label = caption("")
	update_label.reparent(app_content,false)
	project_caption = caption("")
	member_caption = caption("")
	for label in [project_caption,member_caption]:
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_bar = DesktopPopup.add_title_bar(panel,page)
	title_bar.size = Vector2(SIZE.x-76,65)
	var keys := ["update_check","update_download","update_channel","update_notes","update_now","tab/0","tab/1","tab/2","tab/3","github","releases","issues","licenses","scope/0","scope/1","turn/left","turn/front","turn/right","location","download","recheck","folder_add","folder_next","folder_remove","close",
		"project_prev","project_next","member_prev","member_next"]+APP_KEYS
	if rooms:
		source_list = preload("res://classroom/source_list.gd").new()
		page.add_child(source_list)
		keys.append("room/details")
	for rate in study.overlay.FPS_OPTIONS:
		keys.append("fps/"+str(rate))
	for spec in feed.catalog:
		keys.append("source/"+spec.id)
	var palette := preload("res://classroom/project_rows.gd").PALETTES
	for part in palette.size():
		keys.append("garment/"+str(part))
		for i in Uniform.STYLES[part].size():
			keys.append(piece_key(part,i))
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
		if key in APP_KEYS or key.begins_with("fps/") or key.begins_with("update_"):
			app_content.add_child(button)
		else:
			page.add_child(button)
		if key.begins_with("source/"):
			button.icon = source_icon(key.get_slice("/",1))
			button.add_theme_constant_override("icon_max_width",SOURCE_ICON_SIZE)
			button.add_theme_constant_override("h_separation",10)
		buttons[key] = button
		if key.begins_with("piece/") or key.begins_with("cut/"):
			button.draw.connect(draw_piece.bind(button,int(key.split("/")[-1])))
		if key in SWITCHES:
			button.draw.connect(draw_switch.bind(button))
		if key.begins_with("tab/") or key.begins_with("scope/"):
			button.draw.connect(draw_icon.bind(button,key))

const SOURCE_ICON_SIZE := 26

func source_icon(id: String) -> Texture2D:
	var path := "res://sources/icons/"+id+".png"
	if not FileAccess.file_exists(path):
		return null
	var image := Image.load_from_file(ProjectSettings.globalize_path(path))
	if not image:
		return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func caption(value: String) -> Label:
	var item := Label.new()
	item.text = value
	item.add_theme_font_override("font",font)
	item.add_theme_color_override("font_color",INK)
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	page.add_child(item)
	return item

func emit_action(key: String) -> void:
	if key.begins_with("garment/"):
		garment_tab = int(key.get_slice("/",1))
	elif key.begins_with("turn/"):
		mannequin.turn(0. if key == "turn/front" else mannequin.yaw+(-.55 if key == "turn/left" else .55))
	else:
		action.emit(key)

func hover_tool(key: String, now: int) -> String:
	if hot != key:
		hot = key
		hover_time = now
		queue_redraw()
	if now-hover_time < 320:
		return ""
	if hot == "drag":
		return source_name+" · "+Ui.text("拖动停靠")
	if rooms and hot == "quit" and rooms.views.size() > 1:
		return Ui.text("关闭教室")
	return Ui.text(TOOLTIPS.get(hot,""))

func hit(point: Vector2) -> String:
	if minimize.has_point(point):
		return "restore" if minimized else "minimize"
	if exit_button.has_point(point):
		return "quit"
	if gear.has_point(point):
		return "gear"
	if board.has_point(point) and point.x < minimize.position.x:
		return "drag"
	if pages.has_point(point):
		return "next"
	if empty.has_point(point):
		return "filter"
	return ""

func place(item: Control, rect: Rect2, px := BODY) -> void:
	item.show()
	item.add_theme_font_size_override("font_size",px)
	item.position = rect.position.round()
	item.size = rect.size.round()

func open(overlay) -> void:
	page.show()
	show_page(SIZE,desired,overlay.window)

func show_page(canvas: Vector2i, extent: Vector2i, root: Window) -> void:
	var middle := panel.position+panel.size/2
	var screen := panel.current_screen if panel.visible else root.current_screen
	panel.content_scale_size = canvas
	# Rasterize small text at the monitor's pixel density.
	panel.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	panel.size = extent
	if panel.visible:
		var area := DisplayServer.screen_get_usable_rect(screen)
		var pos := (middle-extent/2).clamp(area.position,area.end-extent)
		panel.position = pos
		if gnome_bridge:
			preload("res://overlay/windows_overlay.gd").place_via_gnome(panel,pos,true,false)
	else:
		DesktopPopup.show_centered(panel,root,gnome_bridge)

func draw_frame() -> void:
	var sidebar := box(Color("f7ead1"),21,0)
	sidebar.corner_radius_top_right = 0
	sidebar.corner_radius_bottom_right = 0
	page.draw_style_box(sidebar,Rect2(1,1,SIDE-1,SIZE.y-2))
	page.draw_line(Vector2(SIDE,1),Vector2(SIDE,SIZE.y-1),Color("e4d3b9"))
	page.draw_line(Vector2(SIDE,66),Vector2(SIZE.x-1,66),Color("ecdfc9"))

func draw_switch(button: Button) -> void:
	var on: bool = button.get_meta("on",false) == true
	var pos := Vector2(button.size.x-62,button.size.y/2.-12)
	var color := ACCENT if on else Color("c7b8a2")
	button.draw_style_box(box(color if not button.disabled else Color("ded6c8"),12,0),Rect2(pos,Vector2(42,24)))
	button.draw_circle(pos+Vector2(30 if on else 12,12),9,Color.WHITE,true,-1,true)

func draw_icon(button: Button, key: String) -> void:
	var c := Vector2(22,button.size.y*.5)
	button.draw_set_transform(c*.15,0.,Vector2.ONE*.85)
	var ink := button.get_theme_color("font_color")
	match key:
		"tab/0":
			for y in [-5,5]:
				button.draw_line(c+Vector2(-9,y),c+Vector2(9,y),ink,2,true)
				button.draw_circle(c+Vector2(-6,y),3,ink)
		"tab/1":
			for i in 3:
				var y := i*7-7
				button.draw_line(c+Vector2(-9,y),c+Vector2(9,y),ink,1.5,true)
				button.draw_circle(c+Vector2(4 if i == 1 else -4,y),3,ink)
		"tab/3":
			button.draw_circle(c,10,ink,false,1.8,true)
			button.draw_circle(c+Vector2(0,-4),1.5,ink)
			button.draw_line(c,c+Vector2(0,6),ink,2,true)
		"tab/2":
			var arrow := Vector2(190,23)
			var direction := Vector2.DOWN if expanded else Vector2.RIGHT
			var delta := direction.orthogonal()*5
			button.draw_polyline(PackedVector2Array([arrow+delta-direction*2,arrow+direction*3,arrow-delta-direction*2]),ink,2,true)
			button.draw_circle(c,10,ink,false,1.6,true)
			for off in [Vector2(-5,0),Vector2(-2,-5),Vector2(4,-4),Vector2(5,3)]:
				button.draw_circle(c+off,2,ink)
		"scope/0":
			button.draw_polyline(PackedVector2Array([c+Vector2(-10,-6),c+Vector2(-3,-6),c+Vector2(0,-3),c+Vector2(10,-3),c+Vector2(10,8),c+Vector2(-10,8),c+Vector2(-10,-6)]),ink,1.8,true)
		"scope/1":
			button.draw_circle(c+Vector2(0,-5),4,ink,false,1.8,true)
			button.draw_arc(c+Vector2(0,9),8,PI,TAU,20,ink,1.8,true)
	button.draw_set_transform(Vector2.ZERO)

func navigation(key: String, title: String, selected: bool, y: int, indent := 0) -> void:
	var button: Button = buttons[key]
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.text = Ui.text(title)
	for mode in ["normal","hover","pressed"]:
		var style := box(ACCENT if selected else (Color.TRANSPARENT if mode == "normal" else Color("ffdfaa")),12,0)
		style.content_margin_left = 40
		button.add_theme_stylebox_override(mode,style)
		button.add_theme_color_override("font_"+("" if mode == "normal" else mode+"_")+"color",Color.WHITE if selected else INK)
	place(button,Rect2(12+indent,y,184-indent,46))

func room_action(key: String) -> void:
	var id := key.get_slice("/",2)
	match key.get_slice("/",1):
		"find": rooms.discover()
		"expand": source_list.expanded = not source_list.expanded
		"settings","details":
			source_details = id
			folder_index = 0
		"quit": get_tree().quit()
		"open": rooms.open_room.call_deferred(id)
		"close": rooms.close_room.call_deferred(id)
	state = []

func selected_feed():
	return rooms.source_feed(source_details) if rooms and not source_details.is_empty() else feed

func source_private() -> bool:
	return privacy or (rooms != null and rooms.views.has(source_details) and rooms.views[source_details].live.controls.privacy)

func layout_source(online: bool) -> void:
	var selected = selected_feed()
	var offset := 82 if rooms else 0
	connection.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var spec: Dictionary = selected.spec()
	section.text = Ui.text("选择一个桌面应用")
	place(section,Rect2(256,114,800,36))
	var width: float = 810./selected.catalog.size()
	for i in selected.catalog.size():
		var item: Dictionary = selected.catalog[i]
		var key: String = "source/"+item.id
		segment(key,item.label,item.id == selected.source,Rect2(256+i*width,168,width-10,58))
		var button: Button = buttons[key]
		button.disabled = is_demo
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var group_width := (SOURCE_ICON_SIZE+10 if button.icon else 0)+font.get_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,BODY).x
		for mode in ["normal","hover","pressed","disabled"]:
			button.get_theme_stylebox(mode).content_margin_left = maxf(8.,roundf((button.size.x-group_width)*.5))
	if rooms:
		for item in selected.catalog:
			buttons["source/"+item.id].hide()
		section.hide()
		detail_title.text = Ui.text("来源")+"  /  "+spec.label
		online = rooms.views.has(spec.id) and rooms.views[spec.id].live.online
		segment("room/details","",false,Rect2(256,100,48,48))
		buttons["room/details"].icon = source_list.icon("back")
		buttons["room/details"].icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		buttons["room/details"].add_theme_constant_override("icon_max_width",24)
		buttons["room/details"].tooltip_text = Ui.text("返回来源")
		buttons["room/details"].accessibility_name = Ui.text("返回来源")
	place(cards[0],Rect2(256,254-offset,800,214))
	source_caption.text = spec.label
	if spec.get("experimental",false):
		source_caption.text += Ui.text("（实验）")
	place(source_caption,Rect2(280,276-offset,752,48),TITLE)
	connection.text = Ui.text("已连接") if online else selected.offline_text()
	if is_demo:
		connection.text = Ui.text("演示模式 · 未连接真实项目")
	elif rooms and not rooms.views.has(spec.id):
		connection.text = Ui.text("检测中…") if selected.checking else (selected.offline_text() if not selected.installation.get("issue","").is_empty() else Ui.text("已安装"))
	elif selected.stale:
		connection.text = Ui.text("重连中")
	elif online and not selected.warning.is_empty():
		connection.text = Ui.text("已连接 · %s（已测 %s）") % [selected.warning,spec.version]
	place(connection,Rect2(280,327-offset,752,52))
	var can_edit: bool = spec.get("folders",false) and not is_demo and not source_private()
	connection.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.text = Ui.text(spec.help) if not is_demo else Ui.text("演示模式无需安装其他应用")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	place(hint,Rect2(280,380-offset,752,58))
	for key in ["folder_add","folder_next","folder_remove"]:
		buttons[key].visible = can_edit
	if not can_edit:
		buttons.folder_next.text = ""
		buttons.folder_next.tooltip_text = ""
	else:
		var count: int = selected.folders.size()
		buttons.folder_add.text = Ui.text("添加目录")
		buttons.folder_add.tooltip_text = Ui.text(spec.help)
		buttons.folder_remove.text = "−"
		buttons.folder_remove.tooltip_text = Ui.text("移除目录")
		buttons.folder_remove.disabled = count == 0
		buttons.folder_next.disabled = count < 2
		var path: String = selected.folders[folder_index%count] if count else ""
		buttons.folder_next.text = ("%d/%d  "%[folder_index%count+1,count]+path.get_file()) if count else Ui.text("暂无目录")
		buttons.folder_next.clip_text = true
		buttons.folder_next.tooltip_text = path
		place(buttons.folder_add,Rect2(256,486-offset,156,44))
		place(buttons.folder_next,Rect2(426,486-offset,566,44))
		place(buttons.folder_remove,Rect2(1006,486-offset,50,44))

	layout_installation(selected,offset)

func layout_installation(selected,offset: int) -> void:
	var path: String = selected.location()
	var url: String = selected.download()
	var details := PackedStringArray()
	for field in ["desktop","cli","runtime"]:
		var value: String = selected.installation.get(field,"")
		if not value.is_empty() and not details.has(value):
			details.append(value)
	buttons.location.visible = not source_private() and not is_demo and not path.is_empty()
	buttons.location.text = Ui.text("显示位置")
	buttons.location.tooltip_text = "" if source_private() else "\n".join(details)
	buttons.download.visible = not is_demo and not url.is_empty()
	buttons.download.text = Ui.text("修复安装" if selected.needs_repair() else "下载桌面版")
	buttons.download.tooltip_text = url
	buttons.recheck.visible = not is_demo
	buttons.recheck.text = Ui.text("检测中…" if selected.checking else "重新检测")
	var count := 1 + int(buttons.location.visible) + int(buttons.download.visible)
	var width := int((630 - 8*(count-1))/float(count))
	var x := 341
	for key in ["location","download","recheck"]:
		if buttons[key].visible:
			place(buttons[key],Rect2(x,568-offset,width,48))
			x += width+8

func segment(key: String, title: String, selected: bool, rect: Rect2) -> void:
	var button: Button = buttons[key]
	button.text = Ui.text(title)
	button.add_theme_stylebox_override("normal",box(ACCENT if selected else Color("fffdf6"),12,0))
	button.add_theme_color_override("font_color",Color.WHITE if selected else INK)
	button.add_theme_stylebox_override("hover",box(Color("348570") if selected else Color("ffdfaa"),12,0))
	button.add_theme_color_override("font_hover_color",Color.WHITE if selected else INK)
	place(button,rect)

func piece_key(part: int, index: int) -> String:
	return "cut/"+str(index) if part == 0 else "piece/%d/%d"%[part,index]

func rotate_garment(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
	elif event is InputEventMouseMotion and dragging and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		mannequin.turn(mannequin.yaw+event.relative.x*.014)

func draw_piece(button: Button, i: int) -> void:
	var tile := Rect2(i%3, floori(i/3.), 1, 1)
	var region := Rect2(tile.position*Preview.TILE,tile.size*Preview.TILE)
	var dest := Rect2(15,0,120,120)
	var tint := Color(1,1,1,.26) if button.disabled and not button.get_meta("chosen",false) else Color.WHITE
	button.draw_texture_rect_region(samples.get_texture(),dest,region,tint)
	if button.get_meta("chosen",false):
		button.draw_circle(Vector2(131,18),11,ALERT)
		button.draw_polyline(PackedVector2Array([Vector2(126,18),Vector2(130,22),Vector2(136,14)]),INK,2,true)

func layout_options(projects, seat: Dictionary, colors: Array, cuts: Array, face: Dictionary) -> void:
	if seat.is_empty():
		section.text = Ui.text("暂无成员" if agent else "暂无项目")
		place(section,Rect2(256,300,800,44))
		return
	var members: Array = projects.groups[seat.projectId]
	project_caption.text = projects.project_title(seat,privacy)
	member_caption.text = "%d/%d  %s"%[members.find(seat)+1,members.size(),Ui.text("成员") if privacy else seat.get("conversation",seat.agent)]
	for key in ["project","member"] if agent else ["project"]:
		var x := (234 if key == "project" else 516) if agent else 386
		var width := (268 if key == "project" else 336) if agent else 540
		var label := project_caption if key == "project" else member_caption
		label.tooltip_text = label.text if privacy or key == "project" else label.text+" · "+seat.workspace
		place(label,Rect2(x+42,86,width-84,40))
		for side in ["prev","next"]:
			var button: Button = buttons[key+"_"+side]
			button.text = "‹" if side == "prev" else "›"
			button.disabled = (projects.groups.size() if key == "project" else members.size()) <= 1
			place(button,Rect2(x if side == "prev" else x+width-40,86,40,40))
	if agent:
		return
	if not mannequin:
		mannequin = Preview.new()
		samples = Preview.new()
		page.add_child(mannequin)
		page.add_child(samples)
		mannequin.setup(study_ref.get_ref(),false)
		samples.setup(study_ref.get_ref(),true)
		preview.texture = mannequin.get_texture()
	mannequin.show_student(cuts,colors,face)
	samples.show_options(garment_tab,colors,cuts[0])
	place(cards[1],Rect2(234,148,334,468))
	preview.tooltip_text = Ui.text("左右拖动旋转")
	place(preview,Rect2(234,148,334,410))
	for i in 3:
		var turn: Button = buttons[["turn/left","turn/front","turn/right"][i]]
		turn.text = Ui.text(["‹","正面","›"][i])
		turn.tooltip_text = Ui.text("左右拖动旋转")
		place(turn,Rect2([287,346,466][i],558,110 if i == 1 else 49,40))
		segment("garment/"+str(i),projects.PARTS[i],garment_tab == i,Rect2(598+i*162,148,150,44))
	var part := garment_tab
	var fixed := Uniform.SETS.has(cuts[0])
	var locked := part == 1 and fixed
	for i in Uniform.STYLES[part].size():
		var button: Button = buttons[piece_key(part,i)]
		var active: bool = cuts[part] == i
		button.disabled = locked
		button.set_meta("chosen",active)
		button.text = Ui.text(Uniform.STYLES[part][i])
		button.mouse_default_cursor_shape = Control.CURSOR_ARROW if locked else Control.CURSOR_POINTING_HAND
		for mode in ["normal","hover","pressed","disabled"]:
			var style := box(Color("fff0cd") if active else (Color("f0ebe3") if locked else Color("fffefb")),15,3 if active else 1)
			style.content_margin_top = 103
			style.border_color = ALERT if active or mode == "hover" else Color("e6d4bb")
			button.add_theme_stylebox_override(mode,style)
		place(button,Rect2(598+i%3*162,210+floori(i/3.)*154,150,144))
		button.queue_redraw()
	for i in projects.PALETTES[part].size():
		var button: Button = buttons["uniform/%d/%d"%[part,i]]
		var selected: bool = not locked and colors[part] == i
		var tint := Color(projects.PALETTES[part][i])
		button.disabled = locked
		button.mouse_default_cursor_shape = Control.CURSOR_ARROW if locked else Control.CURSOR_POINTING_HAND
		button.text = "✓" if selected else ""
		button.tooltip_text = Ui.text(projects.CHOICES[part][i])
		for theme in ["font_color","font_hover_color","font_pressed_color"]:
			button.add_theme_color_override(theme,INK if tint.get_luminance()>.51 else Color.WHITE)
		for mode in ["normal","hover","pressed","disabled"]:
			var shape := box(Color("ded8cd") if locked else tint,22,3 if selected or mode == "hover" else 1)
			shape.border_color = INK if selected else (EDGE if mode == "hover" else Color("cda57b"))
			button.add_theme_stylebox_override(mode,shape)
		place(button,Rect2(598+i*71,532,44,44))
	style_hint.text = Ui.text("套装已固定裤型和颜色" if fixed and part != 2 else "同项目的所有成员共用这套服装")
	style_hint.add_theme_color_override("font_color",ACCENT if fixed and part != 2 else INK)
	place(style_hint,Rect2(598,596,474,44))

func fit_host(value: String, width: float, px: int) -> String:
	if font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x <= width:
		return value
	var prefix := value.left(64)
	while not prefix.is_empty() and font.get_string_size(prefix+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > width:
		prefix = prefix.left(-1)
	return prefix+"…"

func layout_tools(width: int, page_count: int, left: bool, single: bool) -> void:
	minimized = single
	pages = Rect2()
	var w := roundf(SIGN_SIZE.x*unit)
	board = Rect2(roundf(2.*unit) if left else width-roundf(2.*unit)-w,roundf(2.*unit),w,roundf(SIGN_SIZE.y*unit))
	var button := Vector2(15,15)*unit
	exit_button = Rect2(board.position+Vector2(board.size.x-17.*unit,2.*unit),button)
	minimize = Rect2(exit_button.position-Vector2(button.x,0),button)
	gear = Rect2(exit_button.position+Vector2(0,button.y),button)
	if drag_area:
		drag_area.position = board.position
		drag_area.size = Vector2(minimize.position.x-board.position.x,board.size.y)
		for i in tool_areas.size():
			var rect: Rect2 = [minimize,exit_button,gear][i]
			tool_areas[i].position = rect.position
			tool_areas[i].size = rect.size
	if not minimized and page_count > 1:
		pages = Rect2(board.get_center().x-27.*unit,board.end.y+2.*unit,54.*unit,20.*unit)

func refresh(overlay, projects, online: bool, default_blue: bool) -> void:
	var root: Window = overlay.window
	var show_empty: bool = not projects.minimized and projects.attention_only and projects.project_ids.is_empty() and online
	alert = projects.other_page_attention and online
	var seat: Dictionary = projects.selected() if tab == 2 and panel.visible and page.visible else {}
	var colors: Array = projects.outfit(seat.projectId,default_blue) if not agent and not seat.is_empty() else []
	var cuts: Array = projects.cuts(seat.projectId,default_blue) if not colors.is_empty() else []
	var face := Portrait.read(projects.settings,seat.id,projects.appearance(seat,default_blue)[1]) if not colors.is_empty() else {}
	var snapshot := [overlay.fps,overlay.left,overlay.monitor,projects.minimized,updates.revision,tab,agent,expanded,garment_tab,cuts,face,seat.get("conversation",""),online,is_demo,feed.source,feed.reason,feed.checking,feed.installation,feed.warning,feed.folders,folder_index,Ui.locale,seat.get("id",""),seat.get("workspace",""),seat.get("projectName",""),seat.get("agent",""),colors,
		projects.groups[seat.projectId].map(func(s): return s.id) if not seat.is_empty() else [],root.size,root.position,overlay.last_area,overlay.last_dpi,overlay.logical_height,
		projects.page,projects.page_count,projects.attention_only,privacy,summaries,feed.questions,alert,show_empty,projects.project_ids.size(),projects.groups.size()]
	if rooms:
		snapshot.append_array([rooms.revision,source_list.expanded,source_details])
		if tab == 0 and not source_details.is_empty():
			var selected = selected_feed()
			snapshot.append_array([selected.checking,selected.reason,selected.installation,selected.folders,selected.warning])
		if tab == 0 and panel.visible:
			for view in rooms.views.values():
				snapshot.append_array([view.live.online,view.live.feed.stale,view.live.projects.minimized,view.overlay.left,view.overlay.monitor,view.live.controls.privacy])
	if state == snapshot:
		return
	state = snapshot
	page_text = "%d/%d"%[projects.page+1,projects.page_count]
	unit = overlay.ui_scale()
	var spec: Dictionary = feed.spec()
	logo = buttons["source/"+spec.id].icon
	var host := ""
	if spec.get("hosts",false):
		host = rooms.title(room_key,privacy) if rooms and room_key.begins_with("orca-") else Ui.text("本机")
		host = host.replace("\n"," ").replace("\r"," ").replace("\t"," ").replace("\u2028"," ").replace("\u2029"," ")
	source_name = spec.label if host.is_empty() else spec.label+" · "+host
	host_label.visible = not host.is_empty()
	layout_tools(root.size.x,projects.page_count,overlay.left,projects.minimized)
	host_label.add_theme_font_size_override("font_size",roundi(HOST_FONT_SIZE*unit))
	host_label.position = (board.position+Vector2(25,0)*unit).round()
	host_label.size = Vector2(floorf(minimize.position.x-host_label.position.x-unit),board.size.y)
	host_label.text = fit_host(host,host_label.size.x-1,roundi(HOST_FONT_SIZE*unit))
	empty = Rect2()
	if show_empty:
		empty = Rect2(root.size.x*.06,overlay.header+overlay.seat_height*.61,root.size.x*.88,roundf(unit*29.))
	queue_redraw()
	var s := minf(overlay.panel_scale(1.5)*Metrics.SCALE,minf((overlay.last_area.size.x-24.)/SIZE.x,(overlay.last_area.size.y-24.)/SIZE.y))
	desired = Vector2i((Vector2(SIZE)*s).round())
	if not page.visible:
		return
	if panel.visible and panel.size != desired:
		show_page(SIZE,desired,root)
	for child in page.get_children():
		if child is Control and child != title_bar and not child.is_in_group("member_editor"):
			child.hide()
	panel.title = Ui.text("AI 一小 · 教室设置")
	heading.text = Ui.text("教室设置 · 演示" if is_demo else "教室设置")
	place(heading,Rect2(23,12,180,42),TITLE)
	section.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail_title.text = Ui.text(TABS[tab] if tab != 2 else ("成员造型" if agent else "项目服装"))
	place(detail_title,Rect2(234,10,730,46),TITLE)
	for child in app_content.get_children():
		child.hide()
	buttons.close.text = "×"
	place(buttons.close,Rect2(SIZE.x-58,14,38,38))
	for index in NAV_ORDER.size():
		var i: int = NAV_ORDER[index]
		navigation("tab/"+str(i),TABS[i],tab == i and (i != 2 or not expanded),86+index*54+(108 if expanded and i == 3 else 0))
	if expanded:
		navigation("scope/0","项目",tab == 2 and not agent,246,20)
		navigation("scope/1","成员",tab == 2 and agent,298,20)
	if tab == 0:
		if rooms and source_details.is_empty():
			source_list.refresh(self)
		else:
			layout_source(online)
	elif tab == 1:
		layout_app(projects,overlay)
	elif tab == 3:
		layout_about()
	else:
		layout_options(projects,seat,colors,cuts,face)

func layout_about() -> void:
	place(about_icon,Rect2(294,118,78,78))
	section.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	section.text = "AI First Pri"
	place(section,Rect2(403,110,600,44),TITLE)
	var version := updates.current
	if version.is_empty() and FileAccess.file_exists("res://VERSION"):
		version = FileAccess.get_file_as_string("res://VERSION").strip_edges()
	var channel := "GitHub · "+updates.channel.capitalize()
	if FileAccess.file_exists("res://microsoft-store"):
		channel = Ui.text("由 Microsoft Store 更新")
	elif FileAccess.file_exists("res://snap-store"):
		channel = Ui.text("由 Snap Store 更新")
	elif version.is_empty():
		channel = Ui.text("源码运行")
	connection.text = ("v"+version if not version.is_empty() else "Dev")+"   ·   "+OS.get_name()+"   ·   "+channel
	connection.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	place(connection,Rect2(403,161,620,36))
	var keys := ["github","releases","issues","licenses"]
	var labels := ["GitHub","发行记录","反馈问题","开源许可"]
	for i in keys.size():
		var button: Button = buttons[keys[i]]
		button.text = Ui.text(labels[i])+"   ↗"
		button.tooltip_text = LINKS.get(keys[i],"")
		place(button,Rect2(282+(i%2)*384,258+floori(i/2.)*83,364,65))
	hint.text = Ui.text("反馈前请移除私人会话、密钥和个人信息。")
	place(hint,Rect2(265,424,780,48))
	note.text = Ui.text("会话在本机处理。主动发送的回复将交给所选客户端。")
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place(note,Rect2(244,506,825,52))

const ROW_WIDTH := 844
const ROW_HEIGHT := 43

func app_row(title: String) -> int:
	var y := row_y
	row_y += ROW_HEIGHT+4
	var label: Label = app_labels[title]
	label.text = Ui.text(title)
	var style := box(Color("fffefb"),12,0)
	style.content_margin_left = 20
	label.add_theme_stylebox_override("normal",style)
	place(label,Rect2(0,y,ROW_WIDTH,ROW_HEIGHT))
	return y+4

func app_switch(key: String, title: String, on: bool, disabled := false) -> void:
	var button: Button = buttons[key]
	button.text = Ui.text(title)
	button.accessibility_name = button.text+" "+Ui.text("开" if on else "关")
	button.disabled = disabled
	button.set_meta("on",on)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for mode in ["normal","hover","pressed","disabled"]:
		var style := box(Color("fffefb") if mode in ["normal","disabled"] else Color("ffebc6"),12,0)
		style.content_margin_left = 20
		button.add_theme_stylebox_override(mode,style)
	place(button,Rect2(0,row_y,ROW_WIDTH,ROW_HEIGHT))
	row_y += ROW_HEIGHT+4
	button.queue_redraw()

func layout_app(projects,overlay) -> void:
	app_scroll.show()
	row_y = 10
	var y := app_row("语言")
	segment("language/zh","中文",Ui.locale == "zh",Rect2(626,y,96,36))
	segment("language/en","English",Ui.locale == "en",Rect2(728,y,96,36))
	y = app_row("缩放")
	buttons.minus.text = "−"
	buttons.reset.text = "%d%%" % roundi(overlay.logical_height/1.8)
	buttons.reset.tooltip_text = Ui.text("恢复默认")
	buttons.plus.text = "+"
	buttons.minus.disabled = overlay.logical_height <= 90
	buttons.plus.disabled = overlay.logical_height >= 320
	place(buttons.minus,Rect2(626,y,44,36))
	place(buttons.reset,Rect2(676,y,98,36))
	place(buttons.plus,Rect2(780,y,44,36))
	y = app_row("运行帧率")
	for i in overlay.FPS_OPTIONS.size():
		var rate: int = overlay.FPS_OPTIONS[i]
		var key := "fps/"+str(rate)
		var follow: bool = rate == overlay.FOLLOW_DISPLAY
		var title := "跟随显示器刷新率" if follow else str(rate)+" FPS"
		segment(key,title,overlay.fps == rate,Rect2(380+i*102,y,240 if follow else 96,36))
		buttons[key].tooltip_text = Ui.text("拖动时临时提升至 60 FPS，松手后恢复。") if rate == 30 else ""
	y = app_row("停靠位置")
	var screen: int = overlay.monitor if overlay.monitor >= 0 else DisplayServer.get_primary_screen()
	buttons.dock_screen.text = Ui.text("显示器 %d")%[screen+1]+"  ↻"
	buttons.dock_screen.disabled = DisplayServer.get_screen_count() < 2
	buttons.dock_side.text = Ui.text("停靠右侧" if overlay.left else "停靠左侧")
	buttons.dock_reset.text = Ui.text("恢复主屏右侧")
	place(buttons.dock_screen,Rect2(326,y,124,36))
	place(buttons.dock_side,Rect2(456,y,122,36))
	place(buttons.dock_reset,Rect2(584,y,240,36))
	row_y += 10
	app_switch("filter","仅显示需关注",projects.attention_only)
	app_switch("privacy","隐私模式",privacy)
	buttons.privacy.tooltip_text = Ui.text("隐藏项目、成员、目录和对话内容，暂停气泡操作")
	app_switch("summaries","悬停任务摘录",summaries,privacy)
	if not is_demo and feed.supports_actions():
		app_switch("questions","气泡操作",feed.questions and summaries,not summaries)
		buttons.questions.tooltip_text = Ui.text("悬停读取当前请求。提交会答题、追加消息或处理一次性授权。请勿输入敏感信息。")
	row_y += 10
	if not updates.store.is_empty():
		y = app_row("软件更新")
		update_label.text = "v"+updates.current+"     "+Ui.text(updates.store)
		update_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		place(update_label,Rect2(324,y,500,36))
	elif updates.available:
		layout_updates()
	app_content.custom_minimum_size = Vector2(ROW_WIDTH,row_y+6)

func layout_updates() -> void:
	var busy := not updates.process.is_empty()
	var y := app_row("软件更新")
	update_label.text = updates.status()
	update_label.tooltip_text = update_label.text
	update_label.clip_text = true
	update_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	update_label.add_theme_color_override("font_color",ACCENT if updates.state == "ready" else INK)
	place(update_label,Rect2(178,y,306,36))
	buttons.update_notes.text = Ui.text("更新内容")
	buttons.update_now.text = updates.action()
	buttons.update_now.disabled = busy
	place(buttons.update_notes,Rect2(500,y,144,36))
	place(buttons.update_now,Rect2(650,y,174,36))
	y = app_row("更新频道")
	buttons.update_channel.text = updates.channel.capitalize()+"  ↻"
	buttons.update_channel.disabled = busy
	place(buttons.update_channel,Rect2(626,y,198,36))
	app_switch("update_check","自动检查",updates.auto_check,busy)
	app_switch("update_download","自动下载",updates.auto_download,busy)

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
	if not board.has_area():
		return
	if sign:
		draw_texture_rect(sign,board,false)
	else:
		draw_style_box(box(Color("ffd28b"),roundi(5*unit),0),board)
	if logo:
		var side := roundf(18*unit)
		var x := board.position.x+4*unit if host_label.visible else (board.position.x+minimize.position.x-side)*.5
		draw_texture_rect(logo,Rect2(Vector2(x,board.get_center().y-side*.5).round(),Vector2.ONE*side),false)
	var center := gear.get_center()
	var mid := minimize.get_center()
	var thick := 1.25*unit
	if minimized:
		var side := (7. if hot == "restore" else 6.)*unit
		var offset := Vector2(1,-1)*unit
		var front := Rect2(mid-offset-Vector2.ONE*side*.5,Vector2.ONE*side)
		var back := front
		back.position += 2.*offset
		var color := ACCENT if hot == "restore" else INK
		draw_polyline(PackedVector2Array([front.position+Vector2(2*unit,0),back.position,
			Vector2(back.end.x,back.position.y),back.end,front.end-Vector2(0,2*unit)]),color,thick,true)
		draw_rect(front,color,false,thick,true)
	else:
		var half_line := Vector2(4.7 if hot == "minimize" else 3.8,0)*unit
		draw_line(mid-half_line,mid+half_line,ACCENT if hot == "minimize" else INK,thick,true)
	var ink := ACCENT if hot == "gear" else INK
	var radius := (5. if hot == "gear" else 4.25)*unit
	for n in 8:
		var v := Vector2.from_angle(n*TAU/8.)*radius
		draw_line(center+v*.63,center+v,ink,thick,true)
	draw_circle(center,radius*.62,ink,false,thick,true)
	if updates.state in ["available","ready","manual"]:
		var dot := center+Vector2(-7,-3)*unit
		draw_circle(dot,2.4*unit,PAPER)
		draw_circle(dot,1.8*unit,ACCENT)
	var cross := exit_button.get_center()
	for side in [-1.,1.]:
		var line := Vector2(1,side)*unit*(3.5 if hot == "quit" else 2.7)
		draw_line(cross-line,cross+line,Color("ba2612") if hot == "quit" else INK,thick,true)
	if pages.has_area():
		badge(pages,page_text,alert)
	if empty.has_area():
		badge(empty,Ui.text("暂无待办 · 查看全部"),false)
