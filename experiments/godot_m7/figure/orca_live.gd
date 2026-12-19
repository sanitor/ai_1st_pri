extends RefCounted

const ROWS := 5
const CAPACITY := 2*ROWS
var compact := false
var default_blue := false
var outfits := {}
var displayed := {}
var page_size: int:
	get: return ROWS if compact else CAPACITY
var node_path: String
var bridge := ProjectSettings.globalize_path("res://orca_bridge.cjs")
var worker := Thread.new()
var next_poll := 0
var pending_focus := ""
var notice_id := ""
var presented_ids := []
var presented_size := Vector2i.ZERO
var fixture := ""
var online := false
var rows := []
var page := 0
var visible_rows := []
var poses := {}
var bubbles := []
var origin: Vector3
var label := Label.new()
var message := ""
var until := 0
var checks := 0
var replay := false
var audit := false
var start := 0
var samples := []
var last_time := 0
var last_draw := 0
var last_end := 0
var last_poll := 0
var last_tick := 0
var last_checks := 0
var audit_frames := 300

func draw_started() -> void:
	last_draw = Time.get_ticks_msec()

func draw_finished() -> void:
	last_end = Time.get_ticks_msec()

func setup(study, args: PackedStringArray) -> void:
	replay = args.has("--orca-replay")
	if not replay:
		node_path = args[args.find("--orca-node")+1]
	audit = args.has("--orca-check")
	if audit:
		if args.has("--audit-frames"):
			audit_frames = int(args[args.find("--audit-frames")+1])
		RenderingServer.frame_pre_draw.connect(draw_started)
		RenderingServer.frame_post_draw.connect(draw_finished)
	if args.has("--orca-integration"):
		bridge = ProjectSettings.globalize_path("res://orca_fixture.cjs")
		fixture = "initial"
	RenderingServer.frame_post_draw.connect(remember_frame.bind(study))
	start = Time.get_ticks_msec()
	compact = args.has("--compact")
	default_blue = study.blue
	origin = study.figure.position
	study.classmates = study.build_class(CAPACITY,2,ROWS)
	for i in CAPACITY:
		var icon = study.bubble if not i else preload("res://status_bubble.gd").new()
		icon.visible = false
		icon.row = i
		if i:
			study.root.add_child(icon)
		bubbles.append(icon)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI","Segoe UI"])
	label.add_theme_font_override("font",font)
	label.add_theme_color_override("font_color",Color("fff4da"))
	var style := StyleBoxFlat.new()
	style.bg_color = Color("502c20ee")
	style.set_corner_radius_all(6)
	label.add_theme_stylebox_override("normal",style)
	study.root.add_child(label)
	arrange(study)

# Only a background thread waits for Node and the local Orca CLI.
func remember_frame(study) -> void:
	presented_size = study.root.size
	presented_ids = visible_rows.map(func(s): return s.id)

func request(id: String, scenario: String) -> Dictionary:
	var output := []
	var args := PackedStringArray([bridge])
	if not scenario.is_empty():
		args.append(scenario)
	if not id.is_empty():
		args.append(id)
	var result := OS.execute(node_path,args,output,false,false)
	if result != 0 or output.is_empty():
		return {}
	var data = JSON.parse_string(output[0])
	return data if data is Dictionary else {}

func shutdown() -> void:
	if worker.is_started():
		worker.wait_to_finish()

func arrange(study) -> void:
	if page*page_size >= rows.size():
		page = 0
	visible_rows = rows.slice(page*page_size,(page+1)*page_size)
	var count := maxi(1,visible_rows.size())
	var overlay = study.overlay
	var height := mini(ROWS,count)
	overlay.rows = height
	overlay.columns = 2 if count > ROWS else 1
	overlay.layout()
	var span: float = study.FRONT_VIEW.z
	study.camera.fov = rad_to_deg(2.*atan(span*height/(2.*study.FRONT_VIEW.w)))
	study.ao_material.set_shader_parameter("view_height",span*height)
	for i in CAPACITY:
		var student = study.classmates[i][0].head.get_parent()
		student.visible = i < count
		var col: int = overlay.columns-1-floori(float(i)/ROWS)
		var x: float = (col-(overlay.columns-1)*.5)*span*136./180.
		var y := ((height-1)*.5-i%ROWS)*span
		student.position = origin+study.camera.basis.x*x+study.camera.basis.y*y
		bubbles[i].row = i%ROWS
		bubbles[i].row_count = height
		bubbles[i].column = col
		bubbles[i].column_count = overlay.columns
		bubbles[i].visible = false
	study.resize_lod()

func accept(study, incoming: Array) -> void:
	# Keep surviving seats in order even if the CLI returns a different order.
	var by_id := {}
	for entry in incoming:
		by_id[entry.id] = entry
	var ordered := []
	for old in rows:
		if by_id.has(old.id):
			ordered.append(by_id[old.id])
			by_id.erase(old.id)
		else:
			poses.erase(old.id)
			outfits.erase(old.id)
	ordered.append_array(by_id.values())
	var changed := rows.size() != ordered.size()
	if not changed and rows.map(func(s): return s.id) != ordered.map(func(s): return s.id):
		study.overlay.invalidate()
	rows = ordered
	online = true
	if changed:
		arrange(study)
	else:
		visible_rows = rows.slice(page*page_size,(page+1)*page_size)

func seat_at(study, pos: Vector2) -> int:
	var size: Vector2 = study.root.size
	if not Rect2(Vector2.ZERO,size).has_point(pos):
		return -1
	var from_right: int = study.overlay.columns-1-floori(pos.x*study.overlay.columns/size.x)
	var index: int = from_right*ROWS+floori(pos.y*study.overlay.rows/size.y)
	return index if index < visible_rows.size() else -1

func click(study, event: InputEventMouseButton) -> void:
	if audit:
		return
	if event.button_index == MOUSE_BUTTON_MIDDLE and event.ctrl_pressed:
		var anchor := page*page_size+maxi(0,seat_at(study,event.position))
		compact = not compact
		page = floori(float(anchor)/page_size)
		arrange(study)
		return
	if event.button_index == MOUSE_BUTTON_MIDDLE and rows.size() > page_size:
		page = (page+1)%ceili(float(rows.size())/page_size)
		arrange(study)
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	var index := seat_at(study,event.position)
	if index < 0 or not online or not pending_focus.is_empty():
		return
	var seat: Dictionary = visible_rows[index]
	# The pointer can move between two async samples. Check the exact
	# button-down pixel and refuse a seat reassigned since the last draw.
	if presented_size != study.root.size or index >= presented_ids.size() or presented_ids[index] != seat.id:
		return
	if seat.linked or event.shift_pressed:
		var frame: Image = study.root.get_texture().get_image()
		if not frame or frame.get_size() != presented_size or frame.get_pixelv(Vector2i(event.position)).a8 < 32:
			return
		if event.shift_pressed:
			outfits[seat.id] = not outfits.get(seat.id,default_blue)
			study.overlay.invalidate()
			return
		notice_id = seat.id
		pending_focus = seat.id
		message = "正在定位…"
		until = Time.get_ticks_msec()+3000

func poll(study, now: int) -> void:
	if worker.is_started():
		if worker.is_alive():
			return
		var data: Dictionary = worker.wait_to_finish()
		if not pending_focus.is_empty() and focusing:
			pending_focus = ""
			focusing = false
			message = "已定位" if data.get("ok") else "定位失败"
			until = now+2400
			next_poll = now
		elif data.get("ok") and data.get("seats") is Array:
			accept(study,data.seats)
			checks += 1
			next_poll = now+2500
		else:
			online = false
			until = 0
			pending_focus = ""
			next_poll = now+5000
	if now >= next_poll or not pending_focus.is_empty():
		if not pending_focus.is_empty() and not rows.any(func(s): return s.id == pending_focus and s.linked):
			message = "会话已变更"
			until = now+2400
			pending_focus = ""
			return
		focusing = not pending_focus.is_empty()
		if worker.start(request.bind(pending_focus,fixture)) != OK:
			online = false
			until = 0
			pending_focus = ""
			next_poll = now+5000

var focusing := false

func tick(study, dt: float) -> void:
	var now := Time.get_ticks_msec()
	if not replay:
		poll(study,now)
	var poll_time := Time.get_ticks_msec()-now
	var hovered := seat_at(study,study.overlay.local_pointer())
	var size: Vector2 = study.root.size
	var height: float = size.y/study.overlay.rows
	var text := ""
	if not online:
		text = "连接中…" if next_poll == 0 else "已离线"
	elif rows.is_empty():
		text = "暂无会话"
	elif now < until or not pending_focus.is_empty():
		text = message
		hovered = visible_rows.find_custom(func(s): return s.id == notice_id)
	elif hovered >= 0:
		var seat = visible_rows[hovered]
		var status := "未连接"
		if seat.linked:
			status = {"write":"工作中","wait":"等待","error":"中断","done":"完成","idle":"空闲"}[seat.mode]
		text = "%d/%d  %s  %s  %s" % [page*page_size+hovered+1,rows.size(),status,seat.workspace,seat.agent]
	label.visible = not text.is_empty()
	if label.visible:
		if label.text != text:
			label.text = text
		var font_size := maxi(10,roundi(height*.064))
		if label.get_theme_font_size("font_size") != font_size:
			label.add_theme_font_size_override("font_size",font_size)
		var index := maxi(0,hovered)
		var width: float = size.x/study.overlay.columns
		var col: int = study.overlay.columns-1-floori(float(index)/ROWS)
		label.size = Vector2(width,0)
		label.position = Vector2(col*width,height*(index%ROWS+.67))
	for i in maxi(1,visible_rows.size()):
		var seat = visible_rows[i] if i < visible_rows.size() else {"id":"","mode":"idle"}
		if not poses.has(seat.id):
			poses[seat.id] = [i*.43,0.,0.,study.Mode.WAIT]
		var state = poses[seat.id]
		study.use_student(study.classmates[i])
		var blue: bool = outfits.get(seat.id,default_blue)
		if displayed.get(i) != blue:
			study.dress(blue)
			displayed[i] = blue
		study.bubble = bubbles[i]
		study.phase = state[0]
		study.blend = state[1]
		study.write_time = state[2]
		study.raised_mode = state[3]
		study.target_mode = {"write":study.Mode.WRITE,"idle":study.Mode.IDLE,"wait":study.Mode.WAIT,
			"done":study.Mode.DONE,"error":study.Mode.ERROR}[seat.mode]
		var reveal: float = study.bubble.reveal if study.bubble.visible else 0.
		study.advance(dt)
		if reveal != (study.bubble.reveal if study.bubble.visible else 0.):
			study.overlay.invalidate()
		poses[seat.id] = [study.phase,study.blend,study.write_time,study.raised_mode]
	if audit:
		if checks > 0 and last_time > 0:
			samples.append(now-last_time)
			if now-last_time > 50 or last_checks != checks or samples.size() <= 3:
				print("LIVE frame=",samples.size()," ms=",now-last_time," poll=",last_poll,
					" tick=",last_tick," draw=",last_end-last_draw," tail=",now-last_end,
					" snapshot=",last_checks)
		if checks > 0:
			last_time = now
			last_poll = poll_time
			last_tick = Time.get_ticks_msec()-now
			last_checks = checks
		if checks >= 2 and samples.size() >= audit_frames:
			var ordered := samples.duplicate()
			ordered.sort()
			print("LIVE samples=",samples.size()," first_ms=",samples[0]," p99_ms=",ordered[ceili(.99*ordered.size())-1],
				" over50ms=",samples.filter(func(t): return t > 50).size())
			print("ORCA snapshots=",checks," seats=",rows.size()," linked=",rows.filter(func(s): return s.linked).size(),
				" modes=",rows.map(func(s): return s.mode)," fps=",snappedf(samples.size()*1000./samples.reduce(func(a,b):return a+b),.01)," max_ms=",samples.max())
			study.quit()
		elif now-start > 45000+audit_frames*40:
			push_error("Live Orca snapshot check timed out")
			study.quit(1)
