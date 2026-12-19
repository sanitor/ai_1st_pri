extends RefCounted

var row_limit := 1
var projects: RefCounted
var compact := true
var default_blue := false
var outfits := {}
var displayed := {}
var page_size: int:
	get: return row_limit if compact else 2*row_limit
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
	compact = not args.has("--grid")
	default_blue = study.blue
	origin = study.figure.position
	study.overlay.reflow = reflow.bind(study)
	setup_label(study,args)
	study.overlay.layout()

func grow(study, count: int) -> void:
	if study.classmates.size() >= count:
		return
	study.classmates = study.build_class(count,1,count,study.classmates)
	for i in range(bubbles.size(),count):
		var icon = study.bubble if not i else preload("res://status_bubble.gd").new()
		icon.visible = false
		icon.row = i
		if i:
			study.root.add_child(icon)
		bubbles.append(icon)
	label.move_to_front()

func setup_label(study,args) -> void:
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI","Segoe UI"])
	if args.has("--projects"):
		projects = preload("res://project_rows.gd").new()
		projects.setup(study.root,font,"" if replay or audit else "user://orca-appearance.cfg")
	label.add_theme_font_override("font",font)
	label.add_theme_color_override("font_color",Color("fff4da"))
	var style := StyleBoxFlat.new()
	style.bg_color = Color("502c20ee")
	style.set_corner_radius_all(6)
	label.add_theme_stylebox_override("normal",style)
	study.root.add_child(label)

func reflow(study) -> void:
	var overlay = study.overlay
	var anchor := page*page_size
	row_limit = overlay.row_capacity()
	page = floori(float(anchor)/page_size)
	if projects:
		projects.resize(row_limit)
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

func cell_at(index: int) -> Vector2i:
	if projects and index < projects.cells.size():
		return projects.cells[index]
	return Vector2i(floori(float(index)/row_limit),index%row_limit)

func arrange(study) -> void:
	if page*page_size >= rows.size():
		page = 0
	visible_rows = projects.seats if projects else rows.slice(page*page_size,(page+1)*page_size)
	var count := maxi(1,visible_rows.size())
	var overlay = study.overlay
	var height: int = projects.height if projects else mini(row_limit,count)
	overlay.rows = height
	overlay.columns = projects.width if projects else (2 if count > row_limit else 1)
	grow(study,count)
	overlay.place()
	var span: float = study.FRONT_VIEW.z
	var pitch: float = span*overlay.row_step/overlay.seat_height
	var extent := span+(height-1)*pitch
	var depth := 6.*(height-1)*.5
	# Bound the perspective angle at the ends of a tall desktop column.
	var distance: float = study.FRONT_VIEW.w*maxf(1.,height/3.)
	study.camera.position = Vector3(0,study.FRONT_VIEW.y,0)+study.camera.basis.z*distance
	study.camera.near = distance-depth-8.
	study.camera.far = distance+depth+8.
	study.camera.fov = rad_to_deg(2.*atan(extent/(2.*distance)))
	study.ao_material.set_shader_parameter("distance_to_target",distance)
	study.ao_material.set_shader_parameter("clip_planes",Vector2(study.camera.near,study.camera.far))
	study.ao_material.set_shader_parameter("view_height",extent)
	for i in study.classmates.size():
		var student = study.classmates[i][0].head.get_parent()
		student.visible = i < count
		var cell := cell_at(i)
		var col: int = overlay.columns-1-cell.x
		var x: float = (col-(overlay.columns-1)*.5)*span*136./180.
		var y := ((height-1)*.5-cell.y)*pitch
		# Move each lower row toward the camera along its projection ray.
		# Scale by the same factor to preserve the individual character size.
		var factor := 1.+(depth-6.*cell.y)/distance
		var target: Vector3 = origin+study.camera.basis.x*x+study.camera.basis.y*y
		student.scale = Vector3.ONE*factor
		student.position = study.camera.position.lerp(target,factor)
		bubbles[i].row_step = overlay.row_step
		bubbles[i].row = cell.y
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
	if projects:
		var old_cells: Array = projects.cells
		var old_ids := visible_rows.map(func(s): return s.id)
		projects.update(rows)
		visible_rows = projects.seats
		if old_cells != projects.cells or old_ids != visible_rows.map(func(s): return s.id):
			arrange(study)
		return
	if changed:
		arrange(study)
	else:
		visible_rows = rows.slice(page*page_size,(page+1)*page_size)

var pick_meshes := {}

func cell_index(col: int, row: int) -> int:
	if row < 0:
		return -1
	if projects:
		return projects.cells.find(Vector2i(col,row))
	var index := col*row_limit+row
	return index if index < visible_rows.size() else -1

func front_covers(study, index: int, pos: Vector2) -> bool:
	var icon: Node2D = bubbles[index]
	if icon.visible and (icon.to_local(pos)/Vector2(18.,16.)).length_squared() <= 1.:
		return true
	var ray: Vector3 = study.camera.project_ray_origin(pos)
	var direction: Vector3 = study.camera.project_ray_normal(pos)
	for part in ["hair","buns","flower","head","eyes"]:
		var node: MeshInstance3D = study.classmates[index][0][part]
		if not node.visible:
			continue
		if not pick_meshes.has(node.mesh):
			pick_meshes[node.mesh] = node.mesh.generate_triangle_mesh()
		var inv := node.global_transform.affine_inverse()
		if not pick_meshes[node.mesh].intersect_ray(inv*ray,(inv.basis*direction).normalized()).is_empty():
			return true
	return false

func seat_at(study, pos: Vector2) -> int:
	var size: Vector2 = study.root.size
	if not Rect2(Vector2.ZERO,size).has_point(pos):
		return -1
	var col: int = study.overlay.columns-1-floori(pos.x*study.overlay.columns/size.x)
	var step: int = study.overlay.row_step
	var row := mini(study.overlay.rows-1,floori(pos.y/step))
	var front := cell_index(col,row)
	if row > 0 and pos.y < (row-1)*step+study.overlay.seat_height:
		var back := cell_index(col,row-1)
		if back >= 0 and (front < 0 or not front_covers(study,front,pos)):
			return back
	return front

func click(study, event: InputEventMouseButton) -> void:
	if audit:
		return
	if projects and event.button_index == MOUSE_BUTTON_MIDDLE:
		if projects.turn(not event.ctrl_pressed):
			arrange(study)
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
	if projects or seat.linked or event.shift_pressed:
		var frame: Image = study.root.get_texture().get_image()
		if not frame or frame.get_size() != presented_size or frame.get_pixelv(Vector2i(event.position)).a8 < 32:
			return
		if projects:
			if event.shift_pressed or event.ctrl_pressed:
				if not projects.change(seat,event.ctrl_pressed,default_blue):
					message = "外观保存失败"
					until = Time.get_ticks_msec()+2400
				study.overlay.invalidate()
				return
			if projects.toggle(index,event.position):
				arrange(study)
				return
			if not seat.linked:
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
	if projects:
		projects.layout(study.root.size,study.overlay.row_step,online)
	var hovered := seat_at(study,study.overlay.local_pointer())
	var size: Vector2 = study.root.size
	var height: float = study.overlay.seat_height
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
		if projects:
			text = projects.hover_text(seat,status)
		else:
			text = "%d/%d  %s  %s  %s" % [page*page_size+hovered+1,rows.size(),status,seat.workspace,seat.agent]
	label.visible = not text.is_empty()
	if label.visible:
		if label.text != text:
			label.text = text
		var font_size := maxi(10,roundi(height*(.054 if projects else .064)))
		if label.get_theme_font_size("font_size") != font_size:
			label.add_theme_font_size_override("font_size",font_size)
		var index := maxi(0,hovered)
		var width: float = size.x/study.overlay.columns
		var cell := cell_at(index)
		var col: int = study.overlay.columns-1-cell.x
		label.size = Vector2(width,0)
		var top: float = study.overlay.row_step*cell.y+height*.64
		if projects and projects.signs[cell.y].visible:
			# Keep the nameplate and member pager accessible below the hover label.
			top = projects.signs[cell.y].position.y-label.size.y-2
		label.position = Vector2(col*width,top)
	for i in maxi(1,visible_rows.size()):
		var seat = visible_rows[i] if i < visible_rows.size() else {"id":"","mode":"idle"}
		if not poses.has(seat.id):
			poses[seat.id] = [i*.43,0.,0.,study.Mode.WAIT]
		var state = poses[seat.id]
		study.use_student(study.classmates[i])
		var blue: bool = outfits.get(seat.id,default_blue)
		var look: Array = projects.appearance(seat,default_blue) if projects and seat.id != "" else [blue,blue]
		if displayed.get(i) != look:
			study.dress(look[1])
			study.set_uniform(look[0])
			displayed[i] = look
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
