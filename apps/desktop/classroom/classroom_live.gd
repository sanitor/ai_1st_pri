extends RefCounted

const Ui := preload("res://classroom/language.gd")

const Portrait := preload("res://render/portrait.gd")
# A desk spans 4.22 units in a 6.78-unit cell. Leave only an antialiased edge.
const RIGHT_SHIFT := .174
const OPEN_DURATION := .22
const CLOSE_DURATION := .18
var close_from := 0.
var spread := 1.
var slide_targets := {}
var slide_time := 0.
var row_limit := 1
var projects: RefCounted
var controls: Node2D
var editor: Control
var compact := true
var default_blue := false
var outfits := {}
var displayed := {}
var page_size: int:
	get: return row_limit if compact else 2*row_limit
var feed := preload("res://classroom/session_feed.gd").new()
var attention := preload("res://classroom/attention.gd").new()
var preview_id := ""
var preview_until := 0
var notice_id := ""
var presented_ids := []
var presented_size := Vector2i.ZERO
var online := false
var rows := []
var page := 0
var visible_rows := []
var poses := {}
var bubbles := []
var origin: Vector3
var label := preload("res://overlay/hover_bubble.gd").new()
var message := ""
var until := 0
var checks := 0
var replay := false
var demo: RefCounted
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
	if args.has("--classroom-demo"):
		demo = preload("res://classroom/classroom_demo.gd").new()
	elif not replay:
		feed.node_path = args[args.find("--orca-node")+1]
	audit = args.has("--orca-check")
	if audit:
		if args.has("--audit-frames"):
			audit_frames = int(args[args.find("--audit-frames")+1])
		RenderingServer.frame_pre_draw.connect(draw_started)
		RenderingServer.frame_post_draw.connect(draw_finished)
	if args.has("--orca-integration"):
		feed.bridge = ProjectSettings.globalize_path("res://tests/orca_fixture.cjs")
		feed.fixture = "offline"
	RenderingServer.frame_post_draw.connect(remember_frame.bind(study))
	start = Time.get_ticks_msec()
	compact = not args.has("--grid")
	default_blue = study.blue
	origin = study.figure.position
	study.overlay.reflow = reflow.bind(study)
	setup_label(study,args)
	study.overlay.layout()
	if demo:
		demo.setup(study,self)

func grow(study, count: int) -> void:
	if study.classmates.size() >= count:
		return
	study.classmates = study.build_class(count,1,count,study.classmates)
	for i in range(bubbles.size(),count):
		var icon = study.bubble if not i else preload("res://render/status_bubble.gd").new()
		icon.visible = false
		icon.row = i
		if i:
			study.root.add_child(icon)
		bubbles.append(icon)

func setup_label(study,args) -> void:
	if not study.manager:
		Ui.locale = "zh" if replay or not feed.fixture.is_empty() else Ui.resolve(null,OS.get_locale_language())
	if args.has("--projects"):
		study.overlay.project_view = true
		projects = preload("res://classroom/project_rows.gd").new()
		projects.setup(study.root,label.heading.get_theme_font("font"),"" if replay or audit or demo else study.room_path)
		if not replay and not study.manager:
			Ui.locale = Ui.resolve(projects.settings.get_value("classroom","language",""),OS.get_locale_language())
		controls = preload("res://classroom/classroom_controls.gd").new()
		if study.manager:
			study.manager.configure(study,self)
		var saved = projects.settings.get_value("classroom","height",180)
		if saved is int:
			study.overlay.logical_height = clampi(saved,90,320)
		study.overlay.restore_dock(projects.settings.get_value("classroom","dock",{}),args.has("--monitor"))
		study.overlay.set_fps(projects.settings.get_value("classroom","fps",30))
		projects.minimized = projects.settings.get_value("classroom","minimized",false) == true
		feed.restore(projects.settings)
		attention.load_source(feed.source,projects.settings)
		label.action.connect(local_action.bind(study))
		controls.summaries = projects.settings.get_value("classroom","hover_excerpts",true) == true
		controls.privacy = projects.settings.get_value("classroom","privacy",false) == true
		controls.feed = feed
		if not study.manager and not replay and not demo and not audit and not args.has("--orca-integration"):
			controls.updates.setup(projects,feed.node_path)
		var tab = projects.settings.get_value("classroom","settings_tab",1)
		controls.tab = tab if tab is int and tab in [0,1,2,3] else 1
		controls.agent = projects.settings.get_value("classroom","agent_tab",false) == true
		controls.expanded = projects.settings.get_value("classroom","appearance_expanded",controls.tab == 2) == true
		controls.setup(study,label.get_theme_font("font"))
		controls.action.connect(control_action.bind(study))
	study.root.title = Ui.text("AI 一小")
	label.gnome_bridge = study.overlay.gnome_bridge
	label.attach(study.root)
	if demo:
		label.answered.connect(answer_demo.bind(study))

func answer_demo(id: String, choice: int, study) -> void:
	if demo and online and controls.summaries:
		demo.answer(study,self,id,choice)

func zoom(study, direction: int) -> void:
	if direction == 0:
		study.overlay.logical_height = 180
	study.overlay.zoom(direction)
	if projects and not projects.save_preference("height",study.overlay.logical_height):
		save_warning()

func save_warning() -> void:
	message = "设置保存失败"
	until = Time.get_ticks_msec()+2400

func change_source(study, id: String, folders = null) -> void:
	if demo or audit or not feed.catalog.any(func(item): return item.id == id):
		return
	feed.invalidate()
	if editor:
		editor.leave()
		editor.drafts.clear()
	if folders is Array:
		projects.settings.set_value(id,"folders",folders)
	var saved: bool = projects.save_preference("source",id)
	feed.restore(projects.settings)
	attention.load_source(feed.source,projects.settings)
	preview_id = ""
	online = false
	notice_id = ""
	until = 0
	message = ""
	label.clear_content()
	rows = []
	poses.clear()
	outfits.clear()
	displayed.clear()
	presented_ids = []
	projects.selected_id = ""
	projects.page = 0
	projects.collapse()
	projects.update([])
	study.overlay.layout()
	study.overlay.invalidate()
	if not saved:
		save_warning()

func set_folders(study, selected, folders: Array) -> void:
	if study.manager:
		if not study.manager.save_folders(selected.source,folders):
			save_warning()
	else:
		change_source(study,selected.source,folders)

func folder_chosen(ok: bool, paths: PackedStringArray, _filter: int, study, epoch: int, selected = null) -> void:
	if selected == null:
		selected = feed
	if not ok or paths.is_empty() or not is_instance_valid(controls) or controls.source_private():
		return
	if selected != controls.selected_feed() or epoch != selected.generation:
		return
	var path := paths[0].simplify_path()
	var exists: bool = selected.folders.any(func(item): return item == path if OS.get_name() == "Linux" else item.nocasecmp_to(path) == 0)
	if not exists:
		set_folders(study,selected,selected.folders+[path])
		controls.folder_index = maxi(0,selected.folders.size()-1)

func save_dock(overlay) -> void:
	if not projects.save_preference("dock",overlay.preferred):
		save_warning()

func minimize(study, value: bool) -> void:
	var target: String = visible_rows[0].projectId if not visible_rows.is_empty() else ""
	if controls.panel.visible:
		close_settings()
	label.clear_content()
	preview_id = ""
	projects.locked_id = ""
	projects.collapse()
	projects.minimized = value
	study.overlay.layout()
	if not value and target in projects.project_ids:
		projects.page = floori(projects.project_ids.find(target)/float(projects.row_limit))
		projects.rebuild()
		arrange(study)
	if not projects.save_preference("minimized",value):
		save_warning()

func control_action(key: String,study) -> void:
	if audit or close_from > 0.:
		return
	if controls.privacy and key in ["summaries","questions","folder_add","folder_next","folder_remove","location"]:
		return
	if key.begins_with("room/") and study.manager:
		controls.room_action(key)
		return
	if key.begins_with("fps/"):
		study.overlay.set_fps(int(key.get_slice("/",1)))
		if not projects.save_preference("fps",study.overlay.fps):
			save_warning()
		return
	if key in ["dock_screen","dock_side","dock_reset"]:
		var overlay = study.overlay
		var areas: Array = overlay.displays()
		if areas.is_empty():
			return
		var current: int = overlay.monitor if overlay.monitor >= 0 and overlay.monitor < areas.size() else DisplayServer.get_primary_screen()
		if key == "dock_reset":
			overlay.monitor = -1
			overlay.left = false
			overlay.vertical = .5
			overlay.preferred = {}
		else:
			overlay.monitor = (current+1)%areas.size() if key == "dock_screen" else current
			if key == "dock_side":
				overlay.left = not overlay.left
			overlay.preferred = {"rect":areas[overlay.monitor],"left":overlay.left,"vertical":overlay.vertical}
		overlay.layout()
		save_dock(overlay)
		return
	if key in ["minimize","restore"]:
		minimize(study,key == "minimize")
		return
	if key in controls.LINKS or key == "licenses":
		var url: String = controls.LINKS.get(key,controls.REPO+"/blob/main/LICENSE")
		if key == "licenses":
			var file := ProjectSettings.globalize_path("res://").path_join("../LICENSE.txt").simplify_path()
			if FileAccess.file_exists(file):
				OS.shell_show_in_file_manager(file)
				return
		if OS.shell_open(url) != OK:
			DisplayServer.clipboard_set(url)
			controls.hint.text = url
		return
	if key.begins_with("update_"):
		if not controls.updates.control(key,study.manager if study.manager else projects):
			save_warning()
		return
	var target_feed = controls.selected_feed()
	if controls.source_private() and (key.begins_with("folder_") or key == "location"):
		return
	if not demo and key in ["location","download","recheck"]:
		if key == "location" and not target_feed.location().is_empty():
			OS.shell_show_in_file_manager(target_feed.location())
		elif key == "download" and not target_feed.download().is_empty():
			OS.shell_open(target_feed.download())
		elif key == "recheck":
			if study.manager:
				study.manager.inspect_source(target_feed.source)
			else:
				target_feed.recheck()
		return
	if key.begins_with("source/") and not demo and not study.manager:
		var id := key.get_slice("/",1)
		if target_feed.source != id:
			change_source(study,id)
			controls.folder_index = 0
		return
	if key.begins_with("folder_") and not demo and target_feed.spec().get("folders",false):
		if key == "folder_add":
			DisplayServer.file_dialog_show(Ui.text("添加项目目录"),"","",false,
				DisplayServer.FILE_DIALOG_MODE_OPEN_DIR,[],folder_chosen.bind(study,target_feed.generation,target_feed))
		elif not target_feed.folders.is_empty():
			var list: Array = target_feed.folders.duplicate()
			controls.folder_index %= list.size()
			if key == "folder_remove":
				list.remove_at(controls.folder_index)
				controls.folder_index = 0
				set_folders(study,target_feed,list)
			else:
				controls.folder_index = (controls.folder_index+1)%list.size()
		return
	if key.begins_with("tab/") or key.begins_with("scope/"):
		var scope := key.begins_with("scope/")
		var tab := 2 if scope else int(key.get_slice("/",1))
		if tab == 2:
			controls.expanded = scope or controls.tab != 2 or not controls.expanded
		if scope:
			controls.agent = key == "scope/1"
		controls.tab = tab
		controls.source_details = ""
		projects.settings.set_value("classroom","appearance_expanded",controls.expanded)
		projects.settings.set_value("classroom","agent_tab",controls.agent)
		if not projects.save_preference("settings_tab",tab):
			save_warning()
		return
	if key.begins_with("cut/") or key.begins_with("piece/"):
		var selected: Dictionary = projects.selected()
		var part := 0 if key.begins_with("cut/") else int(key.get_slice("/",1))
		if not selected.is_empty() and not projects.set_cut(selected.projectId,part,int(key.get_slice("/",2 if part else 1)),default_blue):
			save_warning()
		return
	if key.begins_with("uniform/"):
		var selected: Dictionary = projects.selected()
		var args := key.split("/")
		if not selected.is_empty() and not projects.set_outfit(selected.projectId,int(args[1]),int(args[2]),default_blue):
			save_warning()
		return
	match key:
		"language/zh","language/en":
			Ui.locale = key.get_slice("/",1)
			study.root.title = Ui.text("AI 一小")
			if editor:
				editor.queue_redraw()
			projects.last_size = Vector2i.ZERO
			if demo:
				demo.refresh(study,self)
			if not (study.manager if study.manager else projects).save_preference("language",Ui.locale):
				save_warning()
		"gear","close":
			if controls.panel.visible:
				close_settings()
			elif key == "gear":
				if not demo and not replay:
					feed.recheck()
				if not visible_rows.is_empty():
					projects.selected_id = visible_rows[0].id
				controls.open(study.overlay)
		"project_prev","project_next","member_prev","member_next":
			projects.navigate(key.begins_with("project"),1 if key.ends_with("next") else -1)
		"quit":
			study.quit()
		"minus","plus","reset":
			zoom(study,{"minus":-1,"plus":1,"reset":0}[key])
		"prev","next":
			if projects.turn(false,-1 if key == "prev" else 1):
				projects.selected_id = ""
				arrange(study)
		"questions":
			if not demo and controls.summaries and feed.supports_actions():
				feed.questions = not feed.questions
				if not projects.save_preference(feed.action_key(),feed.questions):
					save_warning()
				feed.invalidate()
				for seat in rows:
					seat.erase("prompt")
					seat.erase("hint")
					seat.erase("artifacts")
				label.clear_content()
		"summaries", "privacy":
			if key == "privacy":
				controls.privacy = not controls.privacy
				if not projects.save_preference("privacy",controls.privacy):
					save_warning()
				projects.last_size = Vector2i.ZERO
				projects.layout(study,online,controls.privacy)
				label.clear_content()
				preview_id = ""
			else:
				controls.summaries = not controls.summaries
				if not projects.save_preference("hover_excerpts",controls.summaries):
					save_warning()
			if not controls.summaries:
				feed.invalidate()
				for seat in rows:
					seat.erase("activity")
					seat.erase("summary")
					seat.erase("conversation")
					seat.erase("summaryRole")
					seat.erase("reply")
					seat.erase("prompt")
					seat.erase("hint")
					seat.erase("artifacts")
				label.clear_content()
			if demo:
				demo.refresh(study,self)
			else:
				feed.next_poll = 0
		"filter":
			projects.attention_only = not projects.attention_only
			projects.selected_id = ""
			projects.page = 0
			projects.update(rows)
			study.overlay.layout()
			if not projects.save_preference("attention_only",projects.attention_only):
				save_warning()

func reflow(study) -> void:
	var overlay = study.overlay
	if projects:
		overlay.page_strip = false
		overlay.header = overlay.header_size()
		overlay.page_strip = not projects.minimized and projects.project_ids.size() > overlay.row_capacity()
		overlay.header = overlay.header_size()
	var anchor := page*page_size
	row_limit = overlay.row_capacity()
	page = floori(float(anchor)/page_size)
	if projects:
		projects.resize(row_limit,overlay.last_area.size.x,overlay.desk_width())
	arrange(study)

# Only a background thread waits for Node and the local Orca CLI.
func remember_frame(study) -> void:
	presented_size = study.root.size
	presented_ids = visible_rows.map(func(s): return s.id)

func shutdown() -> void:
	if is_instance_valid(controls):
		if not controls.rooms:
			controls.updates.shutdown()
		controls.rooms = null
	feed.shutdown()

func cell_at(index: int) -> Vector2i:
	if projects and index < projects.cells.size():
		return projects.cells[index]
	return Vector2i(floori(float(index)/row_limit),index%row_limit)

func start_close(study) -> void:
	# Retain the wide viewport and pinned representative until the last frame.
	if slide_targets.is_empty():
		for i in projects.cells.size():
			if projects.cells[i].x > 0:
				slide_targets[i] = study.classmates[i][0].head.get_parent().transform
	close_from = maxf(spread,.001)
	slide_time = 0.

func animate_slide(study, dt: float) -> void:
	if slide_targets.is_empty():
		return
	slide_time += dt
	if close_from > 0.:
		var duration := CLOSE_DURATION*sqrt(close_from)
		if slide_time >= duration:
			arrange(study)
			return
		spread = close_from*(1.-smoothstep(0.,duration,slide_time))
	else:
		spread = 1.-pow(1.-minf(slide_time/OPEN_DURATION,1.),3.)
	var progress := spread
	var opacity := smoothstep(.65,1.,progress)
	var camera: Camera3D = study.camera
	for i in slide_targets:
		var dest: Transform3D = slide_targets[i]
		var student: Node3D = study.classmates[i][0].head.get_parent()
		# Separate overlapping desks in depth until their silhouettes clear.
		# Scaling along the view ray preserves each member's apparent size.
		var cell := cell_at(i)
		var center := dest.origin
		center.x = lerpf(origin.x*dest.basis.x.length(),center.x,progress)
		var depth := (camera.position-center).dot(camera.basis.z)
		var scale_factor := 1.+cell.x*6.*(1.-opacity)/depth
		student.transform = Transform3D(dest.basis.scaled(Vector3.ONE*scale_factor),
			camera.position.lerp(center,scale_factor)) if progress < 1. else dest
		student.visible = progress > 0.
		bubbles[i].column = projected_column(study.overlay,cell.x*progress)
		bubbles[i].modulate.a = opacity
		if cell.x == 1 and projects.member_pages > 1:
			projects.pager.follow(student,camera,study.overlay.ui_scale())
			projects.pager.visible = progress > .65
	study.overlay.invalidate()
	if close_from == 0. and slide_time >= OPEN_DURATION:
		slide_targets.clear()

func projected_column(overlay, offset: float) -> float:
	var shift: float = .5-(.5-RIGHT_SHIFT)*overlay.aligned(overlay.seat_height*136./180.)/overlay.desk_width()
	return offset-shift if overlay.left else overlay.columns-1-offset+shift

func arrange(study, slide := false) -> void:
	slide_targets.clear()
	slide_time = 0.
	spread = 0. if slide else 1.
	if close_from > 0.:
		close_from = 0.
		projects.collapse()
		projects.rebuild()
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
	var header_span: float = span*overlay.header/overlay.seat_height
	var extent := span+(height-1)*pitch+header_span
	var depth := 6.*(height-1)*.5
	# Bound the perspective angle at the ends of a tall desktop column.
	var distance: float = study.FRONT_VIEW.w*maxf(1.,height/3.)
	study.camera.position = Vector3(0,study.FRONT_VIEW.y,0)+study.camera.basis.z*distance
	var near_z := distance-depth-8.
	var far_z: float = distance+depth+8.+(6.*projects.MAX_MEMBERS if projects else 0.)
	var cell_width: float = extent*study.root.size.x/(study.root.size.y*overlay.columns)
	if projects:
		# Extend the frustum toward the screen interior. The original desks stay
		# on the optical axis, even when the last member page is narrower.
		var near_scale := near_z/distance
		var shift: float = (.5*(overlay.columns-1)-projected_column(overlay,0.))*cell_width*near_scale
		study.camera.set_frustum(extent*near_scale,Vector2(shift,header_span*.5*near_scale),near_z,far_z)
	else:
		study.camera.set_perspective(rad_to_deg(2.*atan(extent/(2.*distance))),near_z,far_z)
	study.ao_material.set_shader_parameter("distance_to_target",distance)
	study.ao_material.set_shader_parameter("clip_planes",Vector2(study.camera.near,study.camera.far))
	study.ao_material.set_shader_parameter("view_height",extent)
	for i in study.classmates.size():
		var student = study.classmates[i][0].head.get_parent()
		student.visible = i < count
		var cell := cell_at(i)
		var col: int = overlay.columns-1-cell.x
		var x: float = (1. if overlay.left else -1.)*cell.x*cell_width if projects else (col-(overlay.columns-1)*.5)*span*136./180.
		var y := ((height-1)*.5-cell.y)*pitch
		# Move each lower row toward the camera along its projection ray.
		# Scale by the same factor to preserve the individual character size.
		var factor := 1.+(depth-6.*cell.y)/distance
		var target: Vector3 = origin+study.camera.basis.x*x+study.camera.basis.y*y
		student.scale = Vector3.ONE*factor
		student.position = study.camera.position.lerp(target,factor)
		if slide and i < count and cell.x > 0:
			slide_targets[i] = student.transform
		bubbles[i].modulate.a = 1.
		bubbles[i].header = overlay.header
		bubbles[i].row_step = overlay.row_step
		bubbles[i].row = cell.y
		bubbles[i].row_count = height
		bubbles[i].column = projected_column(overlay,cell.x) if projects else col
		bubbles[i].column_count = overlay.columns
		bubbles[i].dock_left = overlay.left
		bubbles[i].visible = false
	if projects:
		projects.layout(study,online,controls.privacy)
		animate_slide(study,0.)
		controls.refresh(overlay,projects,online,default_blue)
	study.resize_lod()

func accept(study, incoming: Array) -> void:
	# Keep surviving seats in order even if the CLI returns a different order.
	var by_id := {}
	for entry in incoming:
		# A poll started before the user disabled excerpts may finish later.
		if not controls or not controls.summaries or not entry.linked:
			entry.erase("activity")
			entry.erase("summary")
			entry.erase("conversation")
			entry.erase("summaryRole")
			entry.erase("reply")
			entry.erase("prompt")
		if not controls or not controls.summaries or not entry.linked or (not replay and entry.id != feed.hover_target):
			entry.erase("artifacts")
			entry.erase("hint")
		var queue_prompt: bool = entry.mode == "write" and entry.get("prompt",{}).get("kind") == "queue"
		if entry.has("prompt") and (not feed.questions or (entry.mode not in ["wait","done","idle"] and not queue_prompt)
				or (not replay and entry.id != feed.hover_target)
				or feed.attempted.get(entry.id) == entry.prompt.token):
			entry.erase("prompt")
		by_id[entry.id] = entry
	var ordered := []
	for old in rows:
		if by_id.has(old.id):
			ordered.append(by_id[old.id])
			by_id.erase(old.id)
		else:
			feed.attempted.erase(old.id)
			poses.erase(old.id)
			outfits.erase(old.id)
	ordered.append_array(by_id.values())
	var changed := rows.size() != ordered.size()
	if not changed and rows.map(func(s): return s.id) != ordered.map(func(s): return s.id):
		study.overlay.invalidate()
	rows = ordered
	if editor and editor.visible and not rows.any(func(s): return s.id == editor.target):
		editor.leave()
	online = true
	if projects:
		if not replay and not audit and not projects.initialize_styles(rows):
			save_warning()
		attention.observe(rows)
		refresh_attention(study)
		return
	if changed:
		arrange(study)
	else:
		visible_rows = rows.slice(page*page_size,(page+1)*page_size)

func refresh_attention(study) -> void:
	attention.apply(rows)
	if not attention.save(projects.settings,projects.path):
		save_warning()
	var old_cells: Array = projects.cells
	var old_ids := visible_rows.map(func(s): return s.id)
	projects.event_order = attention.events
	projects.locked_id = label.seat_id if projects.minimized and label.panel.visible else ""
	var old_count: int = projects.project_ids.size()
	projects.update(rows)
	if old_count != projects.project_ids.size():
		study.overlay.layout()
		return
	visible_rows = projects.seats
	if old_cells != projects.cells or old_ids != visible_rows.map(func(s): return s.id):
		arrange(study)

func local_action(id: String, token: String, key: String, study) -> void:
	if not online or feed.stale or id != label.seat_id or not feed.pending_focus.is_empty() or not feed.pending_answer.is_empty():
		return
	if controls.privacy:
		return
	if key == "focus":
		for seat in visible_rows:
			if seat.id == id and seat.linked and seat.get("canFocus",true) and seat.get("revision","") == label.focus_revision:
				focus_seat(seat)
				break
		return
	if not controls.summaries:
		return
	var event: String = attention.events.get(id,{}).get("token","")
	if token.get_slice("/",0) != event:
		return
	if key.begins_with("file/") or (key == "submit" and feed.questions):
		var index := rows.find_custom(func(s): return s.id == id and s.linked)
		if index < 0:
			return
		if key.begins_with("file/"):
			var file_id := key.get_slice("/",1)
			if not rows[index].get("artifacts",[]).any(func(item): return item.token == file_id):
				return
			feed.pending_answer = {"id":id,"token":file_id,"file":true}
			message = "正在打开文件…"
		else:
			if not rows[index].has("prompt"):
				return
			var prompt: Dictionary = rows[index].prompt
			var indices := label.checked_indices()
			var value := label.entry.text.strip_edges() if label.entry.visible else ""
			if token != event+"/"+prompt.token or feed.attempted.get(id) == prompt.token:
				return
			if prompt.get("kind") != "expand" and value.is_empty() and (indices.is_empty() or (not prompt.multiple and indices.size() != 1)):
				return
			feed.pending_answer = {"id":id,"token":prompt.token,"indices":indices}
			if prompt.get("kind") == "expand":
				feed.pending_answer.expand = true
				notice_id = id
				label.links.submit.disabled = true
				return
			if not value.is_empty():
				feed.pending_answer.text = value
			message = "正在提交…"
		notice_id = id
		label.dismiss()
		return
	if key not in attention.actions(id):
		return
	if key in ["prev","next"]:
		var target := attention.adjacent(id,-1 if key == "prev" else 1)
		var index := rows.find_custom(func(s): return s.id == target)
		if index < 0:
			return
		var seat: Dictionary = rows[index]
		if seat.projectId not in projects.project_ids or close_from > 0.:
			return
		if projects.minimized:
			projects.locked_id = ""
			projects.delegate_id = target
			projects.rebuild()
		else:
			projects.show_waiting(seat)
		arrange(study)
		preview_id = target
		preview_until = Time.get_ticks_msec()+2500
	elif key == "read" and attention.mark_read(id,event):
		preview_id = ""
		label.dismiss()
		refresh_attention(study)

var pick_meshes := {}

func cell_index(col: int, row: int) -> int:
	if row < 0:
		return -1
	if projects:
		return projects.cells.find(Vector2i(col,row))
	var index := col*row_limit+row
	return index if index < visible_rows.size() else -1

func pick_direction(study, pos: Vector2) -> Vector3:
	if not projects:
		return study.camera.project_ray_normal(pos)
	# Godot 4.5 project_ray_normal ignores the off-axis frustum offset.
	var ndc := pos/Vector2(study.root.size)*2.-Vector2.ONE
	var local: Vector4 = study.camera.get_camera_projection().inverse()*Vector4(ndc.x,-ndc.y,-1.,1.)
	return (study.camera.global_basis*Vector3(local.x,local.y,local.z)).normalized()

func front_covers(study, index: int, pos: Vector2) -> bool:
	var icon: Node2D = bubbles[index]
	if icon.visible and (icon.to_local(pos)/Vector2(18.,16.)).length_squared() <= 1.:
		return true
	var ray: Vector3 = study.camera.project_ray_origin(pos)
	var direction := pick_direction(study,pos)
	var nodes: Dictionary = study.classmates[index][0]
	var surfaces := [nodes.hair,nodes.buns,nodes.flower,nodes.head,nodes.eyes]
	surfaces.append_array(nodes.head.get_children())
	for node: MeshInstance3D in surfaces:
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
	if study.overlay.left:
		col = study.overlay.columns-1-col
	var step: int = study.overlay.row_step
	var y: float = pos.y-study.overlay.header
	if y < 0.:
		return -1
	var row := mini(study.overlay.rows-1,floori(y/step))
	var front := cell_index(col,row)
	if row > 0 and y < (row-1)*step+study.overlay.seat_height:
		var back := cell_index(col,row-1)
		if back >= 0 and (front < 0 or not front_covers(study,front,pos)):
			return back
	return front

func edit_portrait(study, index: int) -> void:
	if not projects or index < 0 or index >= visible_rows.size() or not slide_targets.is_empty() or audit:
		return
	projects.selected_id = visible_rows[index].id
	label.clear_content()
	control_action("scope/1",study)
	controls.open(study.overlay)
	controls.refresh(study.overlay,projects,online,default_blue)
	sync_editor(study)

func close_settings() -> void:
	controls.panel.hide()
	if editor:
		editor.leave()
		editor.drafts.clear()

func sync_editor(study) -> void:
	var seat: Dictionary = projects.selected() if controls.panel.visible and controls.tab == 2 and controls.agent else {}
	if editor and editor.visible:
		if editor.target == seat.get("id",""):
			return
		editor.leave()
	if seat.is_empty() or audit:
		return
	if not editor:
		editor = preload("res://overlay/portrait_editor.gd").new()
		editor.setup(study,label.get_theme_font("font"),controls)
		editor.saved.connect(save_portrait)
		editor.closed.connect(close_settings)
	var blue: bool = projects.appearance(seat,default_blue)[1]
	editor.open(seat.id,Portrait.read(projects.settings,seat.id,blue),blue)

func save_portrait(id: String, look: Dictionary) -> void:
	if not rows.any(func(seat): return seat.id == id):
		return
	projects.settings.set_value("portraits",id,look)
	if not projects.path.is_empty() and projects.settings.save(projects.path) != OK:
		save_warning()
	displayed.clear()

func click(study, event: InputEventMouseButton) -> void:
	if audit or close_from > 0.:
		return
	if controls and event.button_index == MOUSE_BUTTON_LEFT:
		var key: String = controls.hit(event.position)
		if key == "drag":
			if DisplayServer.get_name() != "Wayland" or study.overlay.gnome_bridge:
				label.clear_content()
				study.overlay.begin_drag(event.position)
			else:
				study.root.start_drag()
			return
		if not key.is_empty():
			control_action(key,study)
			return
		if controls.panel.visible:
			close_settings()
		if projects.minimized and seat_at(study,event.position) >= 0:
			minimize(study,false)
			return
	if projects and projects.minimized:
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
	if event.button_index != MOUSE_BUTTON_LEFT and not (projects and event.button_index == MOUSE_BUTTON_RIGHT):
		return
	var index := seat_at(study,event.position)
	if slide_targets.has(index) or index < 0 or not online or not feed.pending_focus.is_empty() or not feed.pending_answer.is_empty():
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
			if event.button_index == MOUSE_BUTTON_RIGHT:
				edit_portrait(study,index)
				return
			if event.shift_pressed or event.ctrl_pressed:
				if not projects.change(seat,event.ctrl_pressed,default_blue):
					message = "外观保存失败"
					until = Time.get_ticks_msec()+2400
				study.overlay.invalidate()
				return
			if demo and event.alt_pressed:
				demo.cycle(study,self,seat.id)
				return
			var expanding: bool = projects.expanded != seat.projectId
			preview_id = ""
			label.clear_content()
			if projects.toggle(index,event.position):
				arrange(study,expanding)
			elif not expanding:
				projects.choose(seat)
				start_close(study)
			return
		if event.shift_pressed:
			outfits[seat.id] = not outfits.get(seat.id,default_blue)
			study.overlay.invalidate()
			return
		focus_seat(seat)

func focus_seat(seat: Dictionary) -> void:
	label.dismiss()
	notice_id = seat.id
	if not seat.get("canFocus",true):
		message = "会话没有可用链接"
		until = Time.get_ticks_msec()+2400
		return
	feed.pending_focus = seat.id
	feed.revision = seat.get("revision","")
	message = "正在定位…"
	until = Time.get_ticks_msec()+3000

func poll(study, now: int) -> void:
	var result := feed.poll(now,rows,controls != null and controls.summaries)
	if result.has("seats"):
		accept(study,result.seats)
		checks += 1
	elif result.has("stale"):
		for row in rows:
			row.stale = true
			row.canFocus = false
			for field in ["prompt","artifacts","hint"]:
				row.erase(field)
	elif result.has("failure"):
		if not feed.scope.is_empty():
			label.clear_content()
		attention.disconnect_source()
		preview_id = ""
		online = false
		until = 0
	elif result.has("imageUrl"):
		var url: String = result.imageUrl
		message = "已打开图片链接" if url.begins_with("https://") and OS.shell_open(url) == OK else "无法打开文件"
		until = now+2400
	elif result.has("file"):
		var path: String = result.file
		message = "已打开文件" if path.is_absolute_path() and OS.shell_open(path) == OK else "无法打开文件"
		until = now+2400
	elif result.has("expanded"):
		if not result.expanded:
			message = "无法展开选项，请查看原会话"
			until = now+2400
	elif result.has("answered"):
		for seat in rows:
			if seat.id == notice_id:
				seat.erase("prompt")
		message = "已发送" if result.answered else "未确认提交，请查看原会话"
		until = now+2400
	elif result.has("changed"):
		message = "会话已变更"
		until = now+2400
	elif result.has("focus"):
		var reply: Dictionary = result.focus
		message = "已定位" if reply.get("ok") else "定位失败"
		if reply.get("ok") and reply.has("url") and OS.shell_open(reply.url) == OK:
			message = "已打开会话链接"
		elif reply.get("ok") and reply.has("clipboardText"):
			DisplayServer.clipboard_set(reply.clipboardText)
			message = "已复制恢复命令"
		elif reply.has("url"):
			message = "定位失败"
		elif reply.get("background"):
			message = "请查看应用窗口" if reply.get("windowOnly") else "已定位，请查看应用窗口"
		elif reply.get("windowOnly"):
			message = "已打开应用，请选择会话"
		elif reply.get("revealed",true) == false:
			message = "标签已切换，请打开 Orca"
		until = now+2400

func tick(study, dt: float) -> void:
	var now := Time.get_ticks_msec()
	if study.overlay.dragging:
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			if study.overlay.end_drag(false):
				save_dock(study.overlay)
		else:
			study.overlay.drag_tick()
		return
	if projects and projects.minimized and not projects.locked_id.is_empty() and (not label.panel.visible or label.seat_id != projects.locked_id):
		projects.locked_id = ""
		projects.rebuild()
		arrange(study)
	if not replay and not demo:
		poll(study,now)
	var poll_time := Time.get_ticks_msec()-now
	if projects:
		if not study.manager and controls.updates.tick(projects,now):
			study.quit()
			return
		projects.layout(study,online,controls.privacy)
		animate_slide(study,dt)
		controls.refresh(study.overlay,projects,online,default_blue)
		sync_editor(study)
	var pointer: Vector2 = study.overlay.local_pointer()
	var hovered := seat_at(study,pointer)
	var filtered_empty: bool = projects != null and projects.attention_only and visible_rows.is_empty() and online
	var tool: String = controls.hit(pointer) if controls else ""
	var tip: String = controls.hover_tool(tool,now) if controls else ""
	if not tool.is_empty():
		hovered = -1
	if slide_targets.has(hovered):
		hovered = -1
	var size: Vector2 = study.root.size
	var height: float = study.overlay.seat_height
	var hold := label.retain(study.root.position+Vector2i(pointer),now)
	if hold and online and not label.seat_id.is_empty() and (preview_id.is_empty() or preview_id == label.seat_id):
		var target := visible_rows.find_custom(func(s): return s.id == label.seat_id)
		if target >= 0 and not slide_targets.has(target):
			hovered = target
		else:
			label.clear_content()
	if not preview_id.is_empty():
		if now >= preview_until or not online or controls.panel.visible or not controls.summaries or preview_id not in attention.queue or (hold and label.seat_id == preview_id):
			preview_id = ""
		else:
			hovered = visible_rows.find_custom(func(s): return s.id == preview_id)
	var id := ""
	var keys := []
	var token := ""
	var options := []
	var question_target := ""
	var text := ""
	var header := {}
	var detail := ""
	var speaker := ""
	if filtered_empty:
		text = ""
	elif not online:
		text = feed.offline_text()
	elif rows.is_empty():
		text = Ui.text("暂无会话")
	elif now < until or not feed.pending_focus.is_empty() or (not feed.pending_answer.is_empty() and not feed.pending_answer.has("expand")):
		text = Ui.text(message)
		hovered = visible_rows.find_custom(func(s): return s.id == notice_id)
	elif hovered >= 0:
		var seat = visible_rows[hovered]
		text = seat.get("projectName",seat.workspace)
		var total := 1
		var pending := int(seat.get("attention",false))
		if projects:
			total = projects.groups[seat.projectId].size()
			pending = projects.attention_counts.get(seat.projectId,0)
			if controls.summaries and seat.linked:
				id = seat.id
				if demo and seat.mode == "wait":
					options = demo.options()
				detail = seat.get("reply","")
				if not detail.is_empty():
					speaker = "AI 回复"
				elif not seat.get("activity","").is_empty():
					detail = Ui.text(seat.activity)
					speaker = "当前在做"
				else:
					detail = seat.get("summary","")
					if not detail.is_empty():
						speaker = "你" if seat.get("summaryRole") == "user" else "任务摘要"
				if attention.events.has(id):
					keys = attention.actions(id)
					token = attention.events[id].token
				if not demo and not controls.panel.visible:
					question_target = id
					for item in seat.get("artifacts",[]):
						keys.append("file/"+item.token)
					if feed.questions and seat.has("prompt"):
						var prompt: Dictionary = seat.prompt
						token += "/"+prompt.token
						options = prompt.options
						match prompt.get("kind","question"):
							"follow":
								if detail.is_empty():
									detail = Ui.text("可以继续这段会话")
							"queue":
								if detail.is_empty():
									detail = Ui.text("消息会排到当前任务结束后发送")
							"create":
								speaker = "请求确认"
								detail = Ui.text("允许新建这个文件吗？")+"\n"+prompt.question
								options = [Ui.text("仅允许这一次"),Ui.text("拒绝")]
							_:
								speaker = "AI 提问"
								detail = prompt.question + (Ui.text("（可多选）") if prompt.multiple else "")
						keys.append("submit")
					elif feed.questions and seat.has("hint"):
						var hint := Ui.text("缺少等待钩子或唯一可写终端，请回原会话" if seat.hint == "hook" else "请回原会话处理当前请求")
						detail = hint if detail.is_empty() else detail+"\n\n"+hint
			if not controls.privacy and not demo and seat.linked and seat.get("canFocus",true):
				id = seat.id
				label.focus_revision = seat.get("revision","")
				keys.append("focus")
		elif seat.has("projectId"):
			total = 0
			pending = 0
			for member in rows:
				if member.get("projectId") == seat.projectId:
					total += 1
					pending += int(member.get("attention",false))
		header = {"mode":seat.mode if seat.linked else "unlinked","count":"%d/%d"%[pending,total],"agent":seat.agent}
		if controls and controls.privacy:
			text = projects.project_title(seat,true)
			header.agent = Ui.text("成员")+" %02d"%(projects.groups[seat.projectId].find(seat)+1)
		elif controls and controls.summaries and seat.linked:
			header.agent = seat.get("conversation",seat.agent)
		if study.manager and not controls.privacy and feed.scope == "local":
			text = Ui.text("本机")+" · "+text
		if seat.get("stale",false) and not controls.privacy:
			text = ("Reconnecting... " if Ui.locale == "en" else "重连中... ")+text
		if not speaker.is_empty():
			header.speaker = Ui.text(speaker)
		if speaker == "AI 回复" and question_target == id and not id.is_empty() and seat.has("artifacts"):
			header.artifacts = seat.artifacts
		if "submit" in keys:
			var prompt_kind: String = seat.prompt.get("kind","question")
			header.single = not seat.prompt.multiple
			header.kind = prompt_kind
			header.entry = seat.prompt.get("custom",false) or prompt_kind in ["input","follow","queue"]
			header.multiline = seat.prompt.get("multiline",true)
			if prompt_kind in ["follow","queue"] and seat.has("followKey"):
				header.followKey = seat.followKey
		# During a transient peer failure keep a visible draft bound to the
		# same session. No submit action or old token survives the failure.
		if seat.get("stale",false) and not id.is_empty() and id == label.seat_id and question_target == id and feed.questions and not controls.privacy and seat.has("followKey") and seat.followKey == label.header.get("followKey"):
			header.followKey = seat.followKey
			header.kind = label.header.get("kind","")
			header.entry = true
			header.stale = true
			header.multiline = label.header.get("multiline",true)
		if seat.mode == "wait" and id in attention.queue:
			header.navigation = true
			header.count = "%d/%d"%[attention.queue.find(id)+1,attention.queue.size()]
	if not replay and feed.pending_answer.is_empty():
		if feed.hover_target != question_target:
			for row in rows:
				row.erase("prompt")
				row.erase("artifacts")
				row.erase("hint")
		feed.hover(question_target,now)
	var cell := cell_at(maxi(0,hovered))
	var x := roundi((study.overlay.columns-1-cell.x)*size.x/study.overlay.columns)
	label.opens_right = study.overlay.left
	if label.opens_right:
		x = roundi((cell.x+1)*size.x/study.overlay.columns)
	var y := roundi(study.overlay.header+study.overlay.row_step*cell.y+height*.38)
	if not tip.is_empty() and not hold and preview_id.is_empty():
		x = roundi(controls.board.end.x if label.opens_right else controls.board.position.x)
		y = roundi(pointer.y)
		text = tip
		header = {}
		detail = ""
		id = ""
		options = []
		keys = []
		token = ""
	if controls and (controls.panel.visible or (projects.minimized and visible_rows.is_empty() and tip.is_empty())):
		text = ""
	label.present(text,study.root.position+Vector2i(x,y),study.overlay.last_area,study.overlay.ui_scale(),header,detail,id,options,keys,token)
	if visible_rows.is_empty():
		study.classmates[0][0].head.get_parent().visible = not filtered_empty and not (projects and projects.minimized)
		if projects and projects.minimized:
			bubbles[0].hide()
			return
		if filtered_empty:
			bubbles[0].hide()
	for i in maxi(1,visible_rows.size()):
		var seat = visible_rows[i] if i < visible_rows.size() else {"id":"","mode":"idle"}
		if not poses.has(seat.id):
			poses[seat.id] = [i*.43,0.,0.,study.Mode.WAIT]
		var state = poses[seat.id]
		study.use_student(study.classmates[i])
		var blue: bool = outfits.get(seat.id,default_blue)
		var look: Array = projects.appearance(seat,default_blue) if projects and seat.id != "" else [blue,blue]
		if projects:
			look.append(seat.id)
			look.append(projects.outfit(seat.get("projectId",""),default_blue))
			look.append(projects.cuts(seat.get("projectId",""),default_blue))
		if displayed.get(i) != look:
			study.dress(look[1])
			study.set_uniform(look[0])
			if projects:
				projects.Uniform.apply(study.parts,look[4],look[3])
				Portrait.apply(study.parts,Portrait.read(projects.settings,seat.id,look[1]))
			displayed[i] = look
		study.bubble = bubbles[i]
		study.motion_seed = hash(seat.id) & 0x7fffffff
		study.phase = state[0]
		study.blend = state[1]
		study.write_time = state[2]
		study.raised_mode = state[3]
		study.target_mode = {"write":study.Mode.WRITE,"idle":study.Mode.IDLE,"wait":study.Mode.WAIT,
			"done":study.Mode.DONE,"error":study.Mode.ERROR,"sleep":study.Mode.SLEEP}[seat.mode]
		if not online or not seat.get("linked",true):
			study.target_mode = study.Mode.SLEEP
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
