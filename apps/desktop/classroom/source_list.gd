extends ScrollContainer

const Ui := preload("res://classroom/language.gd")
const ICONS := {
	"open":"M3 5h18v14H3z M12 8v8 M8 12h8",
	"close":"M3 5h18v14H3z M9 9l6 6 M15 9l-6 6",
	"down":"M6 9l6 6 6-6",
	"right":"M9 6l6 6-6 6",
	"find":"M20 10a8 8 0 1 0-2 8 M20 4v6h-6",
	"quit":"M12 2v10 M6 5a9 9 0 1 0 12 0",
	"back":"M20 12H4 M11 5l-7 7 7 7",
	"host":"M3 4h18v13H3z M12 17v3 M8 20h8",
	"settings":"M10 2h4l.6 2.7 2 .9 2.4-1.3 2.5 3.6-2 2.1v4l2 2.1-2.5 3.6-2.4-1.3-2 .9L14 22h-4l-.6-2.7-2-.9L5 19.7l-2.5-3.6 2-2.1v-4l-2-2.1L5 4.3l2.4 1.3 2-.9z M15.5 12a3.5 3.5 0 1 1-7 0 3.5 3.5 0 1 1 7 0"
}
var content := Control.new()
var expanded := true
var actions := {}
var textures := {}

func _init() -> void:
	position = Vector2(248,86)
	size = Vector2(836,584)
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	add_child(content)

func icon(key: String) -> Texture2D:
	if not textures.has(key):
		var image := Image.new()
		var color := "#ffffff" if key == "open" else ("#a3462d" if key in ["close","quit"] else "#644431")
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24"><path d="%s" fill="none" stroke="%s" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>'%[ICONS[key],color]
		image.load_svg_from_string(svg)
		textures[key] = ImageTexture.create_from_image(image)
	return textures[key]

func action(ui, key: String, glyph: String, tip: String, x: int, y: int, target := "") -> void:
	var btn := Button.new()
	btn.icon = icon(glyph)
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.add_theme_constant_override("icon_max_width",24)
	btn.tooltip_text = Ui.text(tip)
	btn.accessibility_name = (target+" "+btn.tooltip_text).strip_edges()
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var bg := "226957" if glyph == "open" else ("ffe9dc" if glyph == "close" else "f8eddb")
	btn.add_theme_stylebox_override("normal",ui.box(Color(bg),12,0))
	btn.add_theme_stylebox_override("hover",ui.box(Color("338570" if glyph == "open" else "ffd49b"),12,0))
	btn.add_theme_stylebox_override("pressed",ui.box(Color("226957" if glyph == "open" else "ffbf76"),12,0))
	btn.pressed.connect(ui.emit_action.bind("room/"+key))
	content.add_child(btn)
	ui.place(btn,Rect2(x,y,44,44))
	actions[key] = btn

func line(ui, value: String, rect: Rect2, color: Color, px: int) -> void:
	var label := Label.new()
	label.text = value
	label.add_theme_font_override("font",ui.font)
	label.add_theme_color_override("font_color",color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.clip_text = true
	label.tooltip_text = value
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	content.add_child(label)
	ui.place(label,rect,px)

func row(ui, id: String, title: String, y: int, host: bool, multi: bool) -> int:
	var height := 62 if host else 76
	var x := 50 if host else 0
	var mid := y+height/2
	var card := Panel.new()
	card.add_theme_stylebox_override("panel",ui.box(Color("fff4df" if host else "fffefb"),13,0))
	content.add_child(card)
	ui.place(card,Rect2(x,y,810-x,height))
	var logo := TextureRect.new()
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.texture = icon("host") if host else ui.buttons["source/"+id].icon
	content.add_child(logo)
	var side := 22 if host else 32
	ui.place(logo,Rect2(x+20,mid-side/2,side,side))
	var start := x+side+34
	line(ui,title,Rect2(start,y,420-start,height),ui.INK,ui.BODY if host else ui.TITLE)
	var view = ui.rooms.views.get(id)
	var status := "未连接"
	if multi:
		for other in ui.rooms.views.values():
			if other.live.feed.source == id and other.live.online and not other.live.feed.stale:
				view = other
				break
	if view:
		status = "已连接" if view.live.online and not view.live.feed.stale else ("连接中…" if view.live.feed.next_poll == 0 else "重连中")
	var color := Color("237657" if status == "已连接" else ("9b6026" if view else "897565"))
	var dot := Panel.new()
	dot.add_theme_stylebox_override("panel",ui.box(color,5,0))
	content.add_child(dot)
	ui.place(dot,Rect2(445,mid-5,10,10))
	line(ui,Ui.text(status),Rect2(467,y,169,height),color,ui.BODY)
	if not host:
		action(ui,"settings/"+id,"settings","设置",688,mid-22,title)
	if multi:
		action(ui,"find","find","查找主机",632,mid-22)
		actions.find.disabled = ui.rooms.discovering
		action(ui,"expand","down" if expanded else "right","收起主机" if expanded else "展开主机",746,mid-22,title)
	else:
		var verb := "close" if view else "open"
		var tip := "打开教室" if not view else ("关闭教室并退出" if ui.rooms.views.size() == 1 else "关闭教室")
		action(ui,verb+"/"+id,verb,tip,746,mid-22,title)
	return y+height+8

func refresh(ui) -> void:
	show()
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	actions.clear()
	var y := 0
	for spec in ui.rooms.catalog:
		var multi: bool = spec.get("hosts",false)
		y = row(ui,spec.id,spec.label,y,false,multi)
		if multi and expanded:
			for key in ui.rooms.host_keys(spec.id):
				var view = ui.rooms.views.get(key)
				var masked: bool = ui.privacy or (view != null and view.live.controls.privacy)
				var title: String = Ui.text("本机") if key == spec.id else ui.rooms.title(key,masked)
				y = row(ui,key,title,y,true,false)
		y += 6
	if not ui.rooms.notice.is_empty():
		line(ui,ui.rooms.notice,Rect2(12,y,710,44),ui.INK,ui.BODY)
	action(ui,"quit","quit","退出全部",746,y)
	content.custom_minimum_size = Vector2(810,y+50)
