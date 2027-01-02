extends Control

const Ui := preload("res://classroom/language.gd")
var focus_revision := ""
const CAPTIONS := {"focus":"打开会话","read":"我看过了","submit":"提交","prev":"上一位","next":"下一位"}
signal action(id: String, token: String, key: String)
var links := {}
var action_keys := []
var event_token := ""
var pressed_action := []
signal answered(id: String, choice: int)
const PAPER := Color("fff4d8")
const EDGE := Color("a65a28")
var paper := StyleBoxFlat.new()
const MAX_HEIGHT_FRACTION := .70
var tail_y := 0.
var opens_right := false
var pixels := 0
var panel: Window
var heading := Label.new()
var count := Label.new()
var agent := Label.new()
var header := {}
var status_center := Vector2.ZERO
var person_center := Vector2.ZERO
var speaker := Label.new()
var detail_text := ""
var body := RichTextLabel.new()
var entry := TextEdit.new()
var plain_text := RegEx.new()
var documents: Array[Button] = []
var scroll := ScrollContainer.new()
var contents := Control.new()
var choices: Array[Button] = []
var answers := []
var seat_id := ""
var dismissed := ""
var last_pointer := Vector2i.ZERO
var hold_until := 0
var cached_width := 0
var cached_height := 0
var measured_width := 0
var text := ""
var panel_hovered := false
var gnome_bridge := false

# Share native CJK faces across settings, desk signs, bubbles and reply fields.
static func chinese_font(weight: int) -> SystemFont:
	var face := SystemFont.new()
	face.font_names = PackedStringArray(["PingFang SC","Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","Source Han Sans SC","WenQuanYi Micro Hei","Droid Sans Fallback"])
	face.font_weight = weight
	return face

# SystemFont loads the entire PingFang collection for each weight on macOS.
# Resolve faces by family and weight, since TTC ordering can change between releases.
static func chinese_faces() -> Dictionary:
	var faces := {}
	if OS.get_name() == "macOS":
		var path := OS.get_system_font_path("PingFang SC")
		if path.get_extension().to_lower() == "ttc" and FileAccess.file_exists(path):
			var collection := FontFile.new()
			collection.data = FileAccess.get_file_as_bytes(path)
			for index in collection.get_face_count():
				var variant := FontVariation.new()
				variant.base_font = collection
				variant.variation_face_index = index
				if variant.get_font_name() != "PingFang SC":
					continue
				var weight := variant.get_font_weight()
				if weight in [400,500,600]:
					faces[weight] = variant
				if faces.size() == 3:
					break
	for weight in [400,500,600]:
		if not faces.has(weight):
			faces[weight] = chinese_font(weight)
	return faces

func _init() -> void:
	var faces := chinese_faces()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var regular := SystemFont.new()
	regular.font_names = PackedStringArray(["Arial","Segoe UI","Ubuntu","Noto Sans","DejaVu Sans","Noto Sans CJK SC"])
	var bold := SystemFont.new()
	bold.font_names = PackedStringArray(["Arial Rounded MT Bold","Arial","Segoe UI","Ubuntu","Noto Sans","DejaVu Sans","Noto Sans CJK SC"])
	bold.font_weight = 700
	regular.fallbacks = [faces[400]]
	bold.fallbacks = [faces[600]]
	var classroom := SystemFont.new()
	classroom.font_weight = 700
	classroom.font_names = PackedStringArray(["Arial Rounded MT","Arial Rounded MT Bold","Comic Sans MS","Segoe UI","Ubuntu","Noto Sans","DejaVu Sans"])
	classroom.fallbacks = [faces[500]]
	add_theme_font_override("font",classroom)
	for label in [heading,count,agent]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.add_theme_font_override("font",bold)
		label.add_theme_color_override("font_color",Color("542c1d"))
		label.add_theme_color_override("font_outline_color",Color("542c1da8"))
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(label)
	body.add_theme_font_override("normal_font",regular)
	body.add_theme_color_override("default_color",Color("542c1d"))
	body.add_theme_color_override("selection_color",Color("b5deca"))
	body.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	body.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.selection_enabled = true
	body.context_menu_enabled = false
	body.bbcode_enabled = false
	body.gui_input.connect(body_input)
	body.focus_mode = Control.FOCUS_ALL
	body.scroll_active = false
	body.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	scroll.add_child(contents)
	speaker.add_theme_font_override("font",bold)
	speaker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contents.add_child(speaker)
	contents.add_child(body)
	entry.hide()
	entry.context_menu_enabled = false
	entry.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	entry.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	entry.scroll_fit_content_height = false
	entry.add_theme_constant_override("line_spacing",0)
	plain_text.compile(r"^[\p{L}\p{N}][\p{L}\p{M}\p{N} .,!?，。？！、；：“”‘’（）()《》_+…-]*$")
	entry.add_theme_font_override("font",regular)
	entry.add_theme_color_override("font_color",Color("542c1d"))
	entry.add_theme_color_override("font_placeholder_color",Color("926b47"))
	entry.add_theme_color_override("caret_color",EDGE)
	var field := StyleBoxFlat.new()
	field.bg_color = Color("fffbef")
	field.border_color = EDGE
	field.border_width_bottom = 1
	field.content_margin_top = 4
	field.content_margin_bottom = 4
	field.content_margin_left = 6
	field.content_margin_right = 6
	for state in ["normal","focus"]:
		entry.add_theme_stylebox_override(state,field)
	entry.gui_input.connect(entry_input)
	entry.text_changed.connect(refresh_entry)
	add_child(entry)
	for key in CAPTIONS:
		var link := Button.new()
		link.focus_mode = Control.FOCUS_NONE
		link.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		link.add_theme_font_override("font",regular)
		for state in ["normal","hover","pressed","disabled"]:
			link.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		link.add_theme_color_override("font_color",EDGE)
		link.add_theme_color_override("font_disabled_color",Color("998975"))
		link.add_theme_color_override("font_hover_color",Color("542c1d"))
		link.add_theme_color_override("font_pressed_color",Color("542c1d"))
		if key == "submit":
			for state in ["normal","hover","pressed","disabled"]:
				var fill := StyleBoxFlat.new()
				fill.bg_color = {"normal":Color("22725e"),"hover":Color("185948"),"pressed":Color("134436"),"disabled":Color.TRANSPARENT}[state]
				fill.set_corner_radius_all(8)
				fill.content_margin_left = 9
				fill.content_margin_right = 9
				link.add_theme_stylebox_override(state,fill)
			for color in ["font_color","font_hover_color","font_pressed_color"]:
				link.add_theme_color_override(color,Color.WHITE)
		if key in ["prev","next"]:
			link.draw.connect(draw_chevron.bind(link,-1 if key == "prev" else 1))
		link.hide()
		link.button_down.connect(arm_action.bind(key))
		link.pressed.connect(on_action.bind(key))
		links[key] = link
		add_child(link)
	paper.bg_color = PAPER
	paper.border_color = EDGE
	paper.shadow_color = Color("632a1644")

func entry_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if panel.unfocusable and OS.get_name() == "Windows":
			focus_control.call_deferred(entry,seat_id,event_token)
		else:
			focus_control(entry,seat_id,event_token)
	if not (event is InputEventKey and event.pressed and event.keycode in [KEY_ENTER,KEY_KP_ENTER]):
		return
	entry.accept_event()
	if not entry.has_focus() or event.echo or entry.has_ime_text() or event.ctrl_pressed or event.meta_pressed or event.shift_pressed:
		return
	if event.alt_pressed:
		if header.get("multiline",true):
			entry.insert_text_at_caret("\n")
		return
	if not entry.text.strip_edges().is_empty():
		arm_action("submit")
		on_action("submit")

# On Windows, changing the focus or passthrough flags of a visible transparent
# window can leave the desktop showing its old surface even as the viewport
# updates. Recreate the native handle only on a flag transition, outside input.
func focus_control(target: Control, id: String, token: String) -> void:
	if not panel.visible or not target.is_visible_in_tree() or id != seat_id or token != event_token:
		return
	if panel.unfocusable:
		if OS.get_name() == "Windows":
			panel.hide()
		panel.unfocusable = false
		if not panel.visible:
			panel.show()
	panel.grab_focus()
	target.grab_focus()

func refresh_entry() -> void:
	if not entry.visible:
		return
	var value := entry.text.strip_edges()
	if not value.is_empty():
		for button in choices:
			button.set_pressed_no_signal(false)
	var invalid := value.length() > 96 or value in ["Add notes","Type your own answer","Type something."]
	for line in value.split("\n"):
		if line.contains("\t") or (not line.strip_edges().is_empty() and not plain_text.search(line.strip_edges())):
			invalid = true
	var kind: String = header.get("kind","")
	var hint := "最多 96 字，每行以文字或数字开头" if invalid else ("回车发送，当前任务结束后自动执行" if kind == "queue" else "回车发送，Alt + 回车换行")
	if not header.get("multiline",true) and (not invalid or value.contains("\n")):
		if kind != "queue":
			hint = "此问题仅支持单行回答"
		invalid = value.contains("\n")
	entry.tooltip_text = Ui.text(hint)
	entry.add_theme_color_override("font_color",Color("b33422") if invalid else Color("542c1d"))
	if header.get("stale",false):
		entry.tooltip_text = Ui.text("重连中")
	links.submit.disabled = header.get("stale",false) or invalid or (value.is_empty() and checked_indices().is_empty())
	measured_width = 0

# Layout is in desktop points, independent of character zoom.
func fit(width: int, available: int, scale_factor: float) -> void:
	var target := maxi(10,roundi(13.*scale_factor))
	if pixels != target:
		pixels = target
		measured_width = 0
		for label in [heading,count,agent]:
			label.add_theme_constant_override("outline_size",maxi(1,roundi(pixels*.045)))
			label.add_theme_font_size_override("font_size",pixels)
			label.add_theme_constant_override("line_spacing",0)
		speaker.add_theme_font_size_override("font_size",roundi(pixels*.92))
		body.add_theme_font_size_override("normal_font_size",pixels)
		body.add_theme_constant_override("line_separation",0)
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
	if measured_width and cached_width == width and cached_height == available:
		return
	cached_width = width
	cached_height = available
	var inset := paper.content_margin_top
	var inner := maxi(1,width-2*inset)
	var font := heading.get_theme_font("font")
	var project_width := ceili(font.get_multiline_string_size(heading.text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x)+2
	var agent_width := ceili(font.get_string_size(agent.text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x)+2
	var count_width := ceili(font.get_string_size(count.text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x)+2
	var icon := roundi(pixels*1.26)
	var gap := roundi(pixels*.38)
	var navigation: bool = header.get("navigation",false)
	var arrow := roundi(pixels*1.6) if navigation else 0
	var reserved := 2*icon+6*gap+count_width+2*arrow
	measured_width = project_width if header.is_empty() else project_width+reserved+agent_width
	if body.visible:
		var regular := body.get_theme_font("normal_font")
		measured_width = maxi(measured_width,ceili(regular.get_multiline_string_size(detail_text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x)+4)
	var footer := 0
	var action_width := 0
	for footer_key in ["focus","read","submit"]:
		if footer_key not in action_keys:
			continue
		var link: Button = links[footer_key]
		var caption: String = CAPTIONS[footer_key]
		if footer_key == "submit":
			caption = {"follow":"发送","queue":"发送","expand":"查看选项"}.get(header.get("kind",""),caption)
		link.text = Ui.text(caption)
		link.add_theme_font_size_override("font_size",roundi(pixels*.93))
		link.size = link.get_combined_minimum_size()+Vector2(gap,0)
		action_width += ceili(link.size.x)+gap
		footer = maxi(footer,ceili(link.size.y)+gap*2)
	measured_width = maxi(measured_width,action_width)
	if choices.is_empty() and not entry.visible and documents.is_empty() and not detail_text.contains("|"):
		inner = mini(inner,measured_width)
	var title_height := heading.get_line_height()*heading.get_line_count()
	heading.position = Vector2(inset,inset)
	heading.size = Vector2(inner,title_height)
	if not header.is_empty():
		title_height = maxi(maxi(arrow,icon),maxi(title_height,agent.get_line_height()))
		var room := maxi(0,inner-reserved)
		var left := mini(project_width,maxi(roundi(room*.55),room-agent_width))
		status_center = Vector2(inset+icon*.5,inset+title_height*.5)
		heading.position.x += icon+gap
		heading.size = Vector2(left,title_height)
		person_center = Vector2(heading.get_rect().end.x+2*gap+icon*.5,status_center.y)
		agent.position = Vector2(person_center.x+icon*.5+gap,inset)
		agent.size = Vector2(room-left,title_height)
		count.position = Vector2(inset+inner-arrow-count_width,inset)
		count.size = Vector2(count_width,title_height)
		if navigation:
			links.prev.position = Vector2(count.position.x-arrow,inset)
			links.next.position = Vector2(count.get_rect().end.x,inset)
			for link in [links.prev,links.next]:
				link.size = Vector2(arrow,title_height)
	queue_redraw()
	var total := title_height+2*inset
	if body.visible:
		gap = roundi(pixels*.52)
		total += gap
		scroll.position = Vector2(inset,total-inset)
		# Reserve the reply field before capping the scrollable transcript.
		var entry_space := 0
		if entry.visible:
			entry.add_theme_font_size_override("font_size",pixels)
			entry.size.x = inner
			var rows := clampi(entry.get_total_visible_line_count(),1,4)
			entry.size.y = maxf(pixels*2.35,rows*entry.get_line_height()+10)
			entry_space = ceili(entry.size.y)+gap
		var height := layout_content(inner,gap)
		var limit := maxi(pixels*2,available-total-footer-entry_space)
		if height > limit:
			height = layout_content(maxi(1,inner-ceili(scroll.get_v_scroll_bar().get_combined_minimum_size().x)-gap),gap)
		var bar := scroll.get_v_scroll_bar()
		var at_end := bar.visible and bar.value > 0 and bar.value+bar.page >= bar.max_value-1
		contents.custom_minimum_size.y = height
		scroll.size = Vector2(inner,mini(height,limit))
		if at_end and entry.visible and entry.has_focus():
			# Keep the last line visible when the reply field grows.
			scroll.set_deferred("scroll_vertical",maxi(0,height-roundi(scroll.size.y)))
		total += roundi(scroll.size.y)
		if entry.visible:
			entry.position = Vector2(inset,total-inset+gap)
			total += entry_space
	var footer_y := total-inset+roundi(pixels*.38)*2
	var footer_left := inset
	for key in ["focus","read"]:
		if key in action_keys:
			links[key].position = Vector2(footer_left,footer_y)
			footer_left += ceili(links[key].size.x)+roundi(pixels*.38)
	if "submit" in action_keys:
		links.submit.position = Vector2(inset+inner-links.submit.size.x,footer_y)
	size = Vector2(inner+2*inset,total+footer)

# Keep the question and every answer in one scroll region below the heading.
func layout_content(width: int, gap: int) -> int:
	speaker.size.x = width
	body.position.y = speaker.get_minimum_size().y+gap*.4 if speaker.visible else 0.
	body.size.x = width
	body.size.y = body.get_content_height()+2
	var offset := ceili(body.position.y+body.size.y)
	for button in choices:
		button.add_theme_font_size_override("font_size",pixels)
		var style := StyleBoxEmpty.new()
		style.content_margin_left = gap*3
		style.content_margin_top = gap*.5
		style.content_margin_bottom = gap*.5
		for state in ["normal","hover","pressed"]:
			button.add_theme_stylebox_override(state,style)
		offset += gap
		button.position.y = offset
		# Wrapped Button minimum heights update on the next frame. Measure now
		# so subsequent rows never overlap during initial layout or a resize.
		var font := button.get_theme_font("font")
		var flags := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		var lines := font.get_multiline_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,maxi(1,width-gap*3),pixels,-1,flags)
		button.size = Vector2(width,ceili(lines.y)+gap)
		offset += ceili(button.size.y)
	for doc in documents:
		doc.add_theme_font_size_override("font_size",pixels)
		doc.position.y = offset+gap
		doc.size = Vector2(width,pixels*2)
		offset += ceili(doc.size.y)+gap
	return offset

func set_documents(items: Array) -> void:
	for doc in documents:
		contents.remove_child(doc)
		doc.queue_free()
	documents.clear()
	for item in items:
		var doc := Button.new()
		var ext := str(item.name).get_extension().to_lower()
		var caption := "打开图片" if ext in ["png","jpg","jpeg","bmp","webp","gif"] else "打开文件"
		doc.text = Ui.text("图片链接" if item.get("external",false) else caption)+"  "+item.name
		doc.tooltip_text = item.name
		doc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		doc.clip_text = true
		doc.alignment = HORIZONTAL_ALIGNMENT_LEFT
		doc.focus_mode = Control.FOCUS_NONE
		doc.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		doc.add_theme_font_override("font",body.get_theme_font("normal_font"))
		for state in ["normal","hover","pressed"]:
			doc.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		for state in ["font_color","font_hover_color","font_pressed_color"]:
			doc.add_theme_color_override(state,EDGE)
		var key: String = "file/"+item.token
		doc.button_down.connect(arm_action.bind(key))
		doc.pressed.connect(on_action.bind(key))
		contents.add_child(doc)
		documents.append(doc)

# Align the radio indicator with the first line, even for wrapped answers.
func draw_radio(button: Button) -> void:
	var style := button.get_theme_stylebox("normal")
	var line_height := button.get_theme_font("font").get_string_size(button.text.get_slice("\n",0),HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).y
	var center := Vector2(pixels*.52,style.content_margin_top+line_height*.5)
	var ink := body.get_theme_color("default_color")
	var stroke := maxf(1.,pixels*.085)
	if button.toggle_mode and not header.get("single",false):
		var r := pixels*.4
		button.draw_rect(Rect2(center-Vector2.ONE*r,Vector2.ONE*r*2),ink,false,stroke)
		if button.button_pressed:
			button.draw_polyline(PackedVector2Array([center+Vector2(-.57,0)*r,center+Vector2(-.12,.45)*r,center+Vector2(.6,-.48)*r]),ink,stroke,true)
		return
	button.draw_arc(center,pixels*.42,0,TAU,40,ink,stroke*(1.5 if button.is_hovered() else 1.),true)
	if button.is_pressed():
		button.draw_circle(center,pixels*.23,ink,true,-1,true)

func checked_indices() -> Array[int]:
	var result: Array[int] = []
	for i in choices.size():
		if choices[i].toggle_mode and choices[i].button_pressed:
			result.append(i)
	return result

func toggle_option(enabled: bool, button: Button) -> void:
	if enabled and header.get("single",false):
		entry.clear()
		entry.clear_undo_history()
		for other in choices:
			if other != button:
				other.set_pressed_no_signal(false)
	links.submit.disabled = checked_indices().is_empty()

func set_choices(options: Array, multiple := false) -> void:
	links.submit.disabled = true
	for button in choices:
		contents.remove_child(button)
		button.queue_free()
	choices.clear()
	answers = options.duplicate()
	for option in answers:
		var button := Button.new()
		button.text = option
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_font_override("font",body.get_theme_font("normal_font"))
		for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color"]:
			button.add_theme_color_override(state,body.get_theme_color("default_color"))
		button.draw.connect(draw_radio.bind(button))
		button.toggle_mode = multiple
		if multiple:
			button.toggled.connect(toggle_option.bind(button))
		else:
			button.pressed.connect(activate.bind(button))
		choices.append(button)
		contents.add_child(button)

func attach(root: Window) -> void:
	# Only a detailed bubble receives mouse input. Hover and scrolling leave keyboard focus alone.
	panel = Window.new()
	panel.visible = false
	panel.force_native = true
	panel.title = "AI First Pri · Bubble"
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
	panel.mouse_entered.connect(func(): panel_hovered = true)
	panel.mouse_exited.connect(func(): panel_hovered = false)
	panel.close_requested.connect(dismiss)
	panel.window_input.connect(func(event: InputEvent):
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			dismiss()
	)

# A poll between button down and up must not redirect the click.
func arm_action(key: String) -> void:
	pressed_action = [seat_id,event_token,key,focus_revision if key == "focus" else ""]

func on_action(key: String) -> void:
	var armed := pressed_action == [seat_id,event_token,key,focus_revision if key == "focus" else ""]
	pressed_action = []
	if key == "submit" and entry.visible:
		# TextEdit may defer text_changed until after this input event.
		refresh_entry()
		if links.submit.disabled or entry.has_ime_text():
			return
	if armed and panel.visible and key in action_keys:
		action.emit(seat_id,event_token,key)

func draw_chevron(link: Button, direction: int) -> void:
	var center := link.size*.5
	var dx := direction*pixels*.17
	var dy := pixels*.31
	var ink := Color("acaaa1") if link.disabled else (Color("542c1d") if link.is_hovered() else EDGE)
	var points := PackedVector2Array([center+Vector2(-dx,-dy),center+Vector2(dx,0),center+Vector2(-dx,dy)])
	link.draw_polyline(points,ink,maxf(1.5,pixels*.14),true)

func set_actions(keys: Array, token: String, navigation := false) -> void:
	action_keys = keys
	event_token = token
	pressed_action = []
	links.submit.visible = "submit" in keys
	links.focus.visible = "focus" in keys
	links.read.visible = "read" in keys
	for key in ["prev","next"]:
		var link: Button = links[key]
		link.visible = navigation
		link.disabled = key not in keys
		link.mouse_default_cursor_shape = Control.CURSOR_ARROW if link.disabled else Control.CURSOR_POINTING_HAND
		link.accessibility_name = Ui.text(CAPTIONS[key])
		link.queue_redraw()

func activate(button: Button) -> void:
	var index := choices.find(button)
	if panel.visible and index >= 0:
		var id := seat_id
		dismiss()
		answered.emit(id,index)

func body_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		focus_selection.call_deferred()

# Let RichTextLabel handle the platform copy shortcut, only after a selection.
func focus_selection() -> void:
	if panel.visible and not body.get_selected_text().is_empty():
		focus_control(body,seat_id,event_token)

func dismiss() -> void:
	var old := seat_id
	clear_content()
	dismissed = old

# Keep the current student while the pointer crosses the gap or travels
# toward the panel across an expanded row. Stopping releases the lock.
func retain(pointer: Vector2i, now: int) -> bool:
	var prev := last_pointer
	var delta := pointer-prev
	last_pointer = pointer
	if not panel.visible or panel.mouse_passthrough:
		panel_hovered = false
		return false
	var bounds := Rect2i(panel.position,panel.size)
	if panel_hovered or bounds.has_point(pointer) or (entry.visible and entry.has_focus() and panel.has_focus()):
		hold_until = now+180
		return true
	var edge := bounds.position.x if opens_right else bounds.end.x
	var sign_x := -1 if opens_right else 1
	var gap := (prev.x-edge)*sign_x
	if OS.get_name() == "Linux" and pointer.x <= -5000 and gap >= 0 and gap <= 48 and prev.y >= bounds.position.y and prev.y < bounds.end.y:
		hold_until = now+220
		return true
	if delta.x*sign_x < 0 and (pointer.x-edge)*sign_x >= 0 and pointer.y >= bounds.position.y and pointer.y < bounds.end.y:
		hold_until = now+180
	return now < hold_until

func reset_reading() -> void:
	hold_until = 0
	body.deselect()
	body.release_focus()
	entry.release_focus()
	entry.clear()
	entry.clear_undo_history()
	if not panel.unfocusable:
		if OS.get_name() == "Windows":
			panel.hide()
		panel.unfocusable = true
	scroll.scroll_vertical = 0

func clear_content() -> void:
	reset_reading()
	seat_id = ""
	entry.hide()
	set_documents([])
	set_choices([])
	set_actions([],"")
	dismissed = ""
	text = ""
	header = {}
	heading.text = ""
	count.text = ""
	agent.text = ""
	detail_text = ""
	body.clear()
	body.text = ""
	measured_width = 0
	hide()
	panel.hide()

func present(content: String, anchor: Vector2i, area: Rect2i, scale_factor: float, info: Dictionary = {}, detail := "", id := "", options: Array = [], keys: Array = [], token := "") -> void:
	if id != dismissed:
		dismissed = ""
	elif not id.is_empty():
		return
	var room := area.end.x-anchor.x if opens_right else anchor.x-area.position.x
	visible = not content.is_empty() and room >= 100
	if not visible:
		if panel.visible or not seat_id.is_empty():
			clear_content()
		return
	var multiple := "submit" in keys
	var same_input: bool = (seat_id == id and header.get("kind") in ["queue","follow"] and header.has("followKey")
		and header.followKey == info.get("followKey") and info.get("kind") in ["queue","follow"])
	var reset_options: bool = header.get("followKey") != info.get("followKey") or multiple != ("submit" in action_keys) or (multiple and (seat_id != id or event_token != token or detail_text != detail))
	if seat_id != id:
		reset_reading()
		seat_id = id
		measured_width = 0
	var actions_changed: bool = event_token != token or action_keys != keys or header.get("navigation",false) != info.get("navigation",false)
	if actions_changed:
		set_actions(keys,token,info.get("navigation",false))
		measured_width = 0
	var detailed := not detail.is_empty()
	var title := content if info.is_empty() else single_line(content)
	if reset_options or actions_changed or header != info or heading.text != title or detail_text != detail or answers != options:
		if not same_input and (reset_options or detail_text != detail or answers != options):
			reset_reading()
		if header.get("artifacts",[]) != info.get("artifacts",[]):
			set_documents(info.get("artifacts",[]))
		entry.visible = info.get("entry",false)
		var info_kind: String = info.get("kind","")
		entry.placeholder_text = Ui.text("追加一句…" if info_kind == "follow" else ("输入回答…" if options.is_empty() else "或输入其他答案…"))
		if info_kind == "queue":
			entry.placeholder_text = Ui.text("追加一句，稍后发送…")
		elif not info.get("multiline",true):
			entry.placeholder_text = Ui.text("单行回答…")
		if reset_options or answers != options:
			set_choices(options,multiple)
			if info.get("kind") == "expand":
				links.submit.disabled = false
		var passthrough := not detailed and keys.is_empty()
		if panel.mouse_passthrough != passthrough:
			if OS.get_name() == "Windows":
				panel.hide()
			panel.mouse_passthrough = passthrough
		scroll.visible = detailed
		text = content
		header = info
		refresh_entry()
		count.visible = not header.is_empty()
		agent.visible = count.visible
		count.text = header.get("count","")
		agent.text = single_line(header.get("agent",""))
		heading.text = title
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if header.is_empty() else HORIZONTAL_ALIGNMENT_LEFT
		speaker.text = info.get("speaker","")
		speaker.visible = not speaker.text.is_empty()
		speaker.add_theme_color_override("font_color",Color("216958") if speaker.text == Ui.text("AI 回复") else EDGE)
		if detail_text != detail:
			detail_text = detail
			preload("res://overlay/bubble_table.gd").render(body,detail)
		body.visible = detailed
		measured_width = 0
	var inset := ceili(3.*scale_factor)
	var tail := ceili(11.*scale_factor)
	var limit := 240. if header.is_empty() else (440. if detail.length() > 160 else 336.)
	var width := mini(room,roundi(limit*scale_factor))
	fit(width-tail-2*inset,floori(area.size.y*MAX_HEIGHT_FRACTION)-2*inset,scale_factor)
	width = ceili(size.x)+tail+2*inset
	position = Vector2(inset+tail if opens_right else inset,inset)
	var extent := Vector2i(width,ceili(size.y)+2*inset)
	var origin := Vector2i(anchor.x if opens_right else anchor.x-width,clampi(anchor.y-extent.y/2,area.position.y,area.end.y-extent.y))
	# Clamping a tall bubble to the work area must not move its pointer
	# onto a different student.
	var edge := minf(size.y*.5,pixels*1.9)
	var tip := clampf(anchor.y-origin.y-inset,edge,size.y-edge)
	if tail_y != tip:
		tail_y = tip
		queue_redraw()
	var moved := panel.position != origin or not panel.visible
	if panel.size != extent:
		panel.size = extent
	if panel.position != origin:
		panel.position = origin
	if not panel.visible:
		panel.show()
	if gnome_bridge and moved:
		preload("res://overlay/windows_overlay.gd").place_via_gnome(panel,origin,true,true)

func single_line(value: String) -> String:
	return " ".join(value.split("\n",false)).replace("\r"," ").replace("\t"," ").strip_edges()

# Vector marks use the same desktop scale as the header on both platforms.
func draw_header() -> void:
	var r := pixels*.6
	var ink := Color("542c1d")
	var p := person_center
	draw_circle(p-Vector2(0,r*.45),r*.4,ink,true,-1,true)
	draw_arc(p+Vector2(0,r*.82),r*.55,PI,TAU,20,ink,r*.37,true)
	var c := status_center
	var color: Color = {"wait":Color("c46a13"),"write":Color("317bb0"),"done":Color("328259"),
		"error":Color("c84b37"),"idle":Color("8a735d"),"sleep":Color("656394")}.get(header.mode,Color("847f78"))
	draw_circle(c,r,color,true,-1,true)
	var w := r*.18
	match header.mode:
		"wait":
			draw_arc(c-Vector2(0,r*.26),r*.3,PI,TAU+1.28,18,Color.WHITE,w,true)
			draw_line(c+Vector2(r*.09,0),c+Vector2(0,r*.23),Color.WHITE,w,true)
			draw_circle(c+Vector2(0,r*.52),w*.68,Color.WHITE,true,-1,true)
		"write":
			draw_line(c+Vector2(-.34,.34)*r,c+Vector2(.46,-.46)*r,Color.WHITE,r*.36,true)
			draw_colored_polygon(PackedVector2Array([c+Vector2(-.52,.28)*r,c+Vector2(-.28,.52)*r,c+Vector2(-.61,.61)*r]),Color.WHITE)
		"done":
			draw_polyline(PackedVector2Array([c+Vector2(-.55,0)*r,c+Vector2(-.14,.4)*r,c+Vector2(.56,-.4)*r]),Color.WHITE,w*1.3,true)
		"error":
			draw_line(c-Vector2(0,r*.59),c+Vector2(0,r*.18),Color.WHITE,w*1.4,true)
			draw_circle(c+Vector2(0,r*.51),w*.75,Color.WHITE,true,-1,true)
		"idle":
			for x in [-.25,.25]:
				draw_line(c+Vector2(x,-.43)*r,c+Vector2(x,.43)*r,Color.WHITE,w*1.4,true)
		"sleep":
			draw_circle(c,r*.63,Color.WHITE,true,-1,true)
			draw_circle(c+Vector2(.28,-.28)*r,r*.56,color,true,-1,true)
		_:
			draw_line(c-Vector2(r*.52,0),c+Vector2(r*.52,0),Color.WHITE,w,true)

func _draw() -> void:
	draw_style_box(paper,Rect2(Vector2.ZERO,size))
	if not header.is_empty():
		draw_header()
	var direction := -1 if opens_right else 1
	var a := Vector2(paper.border_width_right*.5 if opens_right else size.x-paper.border_width_right*.5,tail_y)
	var reach := maxi(10,roundi(pixels*.8))
	var tip := a+Vector2(direction*reach,1)
	var top := a-Vector2(0,reach*.58)
	var bottom := a+Vector2(0,reach*.58)
	draw_colored_polygon(PackedVector2Array([top,tip,bottom,bottom-Vector2(2*direction,0),top-Vector2(2*direction,0)]),PAPER)
	draw_polyline(PackedVector2Array([top,tip,bottom]),EDGE,paper.border_width_right,true)
