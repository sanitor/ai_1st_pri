extends RefCounted

func render(study,live,n: int) -> void:
	for i in n:
		live.tick(study,1./30.)
		await RenderingServer.frame_post_draw

func capture(root: Window, panel: Window) -> Image:
	var scene := root.get_texture().get_image()
	var bubble := panel.get_texture().get_image()
	var delta := panel.position-root.position
	var origin := Vector2i(maxi(0,-delta.x),maxi(0,-delta.y))
	var canvas := Image.create(scene.get_width()+origin.x,maxi(origin.y+scene.get_height(),origin.y+delta.y+bubble.get_height()),false,scene.get_format())
	canvas.blit_rect(scene,Rect2i(Vector2i.ZERO,scene.get_size()),origin)
	canvas.blend_rect(bubble,Rect2i(Vector2i.ZERO,bubble.get_size()),origin+delta)
	return canvas

func check_axis(study,live) -> void:
	var size := Vector2(study.root.size)
	var center := Vector2(size.x-(.5-live.RIGHT_SHIFT)*study.overlay.aligned(study.overlay.seat_height*136./180.),(size.y+study.overlay.header)*.5)
	var axis: Vector3 = -study.camera.basis.z
	var projected: Vector2 = study.camera.unproject_position(study.camera.position+axis*100.)
	assert(projected.distance_to(center) < .01)
	var desk: Node3D = study.classmates[0][0].desk
	var right: float = study.camera.unproject_position(desk.to_global(Vector3(2.11,2.586,2.39))).x
	assert(right <= size.x+.5 and size.x-right <= ceilf(study.overlay.desk_width()*.025))
	assert(live.pick_direction(study,center).distance_to(axis) < .00001)

func run(study,live,path: String) -> void:
	var projects = live.projects
	var file := "user://m7-replay-%d.cfg"%OS.get_process_id()
	projects.path = file
	study.overlay.test_distance = 256
	var seats := []
	var names := ["Notebook","小课堂","Sketch","Notebook","Lab","Archive"]
	for i in 11:
		var p := i if i < 6 else 1
		var mode = ["write","write","idle","error","done","wait","wait","done","error","write","idle"][i]
		seats.append({"id":str(i),"projectId":"p"+str(p),"projectName":names[p],
			"workspace":"fixture","agent":"demo","mode":mode,"linked":true,"attention":i==6})
	var fixture_count: int = maxi(6,live.row_limit+1)
	for i in range(6,fixture_count):
		var extra: Dictionary = seats[0].duplicate()
		extra.id = "extra"+str(i)
		extra.projectId = "p"+str(i)
		extra.projectName = "Demo "+str(i)
		seats.append(extra)
	live.accept(study,seats)
	await render(study,live,40)
	assert(not projects.pager.visible)
	assert(projects.groups.size() == fixture_count and live.visible_rows[1].id == "6")
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	var hit_y: float = study.overlay.header+study.overlay.row_step+study.overlay.seat_height*.32
	study.overlay.test_point = Vector2(.5,hit_y/study.root.size.y)
	await render(study,live,5)
	var tooltip: Window = live.label.panel
	assert(tooltip.visible and tooltip.position.x+tooltip.size.x == study.root.position.x)
	var sign = projects.signs[1]
	assert(sign.desk is MeshInstance3D and sign.caption.font == live.label.heading.get_theme_font("font"))
	assert(sign.desk.get_instance_shader_parameter("nameplate").x > 1.)
	assert(live.controls.sign.find_children("*","MeshInstance3D",true,false).size() == 1)
	var wood: Image = live.controls.sign.get_texture().get_image()
	assert(wood.get_pixel(0,0).a < .1 and wood.get_pixel(172,68).a > .9)
	assert(absf(wood.get_pixel(80,68).b - wood.get_pixel(275,68).b) < .08)
	assert(live.label.paper.content_margin_top == live.label.paper.content_margin_left)
	var args := OS.get_cmdline_user_args()
	if args.has("--hover-save"):
		var preview := capture(study.root,tooltip)
		var region := Rect2i(0,study.overlay.header+study.overlay.row_step,preview.get_width(),study.overlay.seat_height)
		assert(preview.get_region(region).save_png(args[args.find("--hover-save")+1]) == OK)
	study.overlay.test_point = Vector2(-1,-1)
	var origin: Vector3 = study.camera.position
	check_axis(study,live)
	var main_width: int = study.root.size.x
	var before := study.root.get_texture().get_image().get_region(Rect2i(0,0,main_width,study.overlay.row_step)) as Image
	event.position = Vector2(study.root.size.x*.67,hit_y)
	live.click(study,event)
	assert(projects.expanded == "p1" and live.feed.pending_focus.is_empty())
	await RenderingServer.frame_post_draw
	var offset: int = study.root.size.x-main_width
	var after := study.root.get_texture().get_image().get_region(Rect2i(offset,0,main_width,study.overlay.row_step)) as Image
	check_axis(study,live)
	assert(study.camera.position.is_equal_approx(origin))
	# Compare the same pose before the next animation tick, allowing raster rounding.
	var difference: float = before.compute_image_metrics(after,false).mean
	print("Main column mean pixel difference: ",difference)
	assert(difference < 1.)
	var seam := Vector2(offset+main_width*.5,study.overlay.header+study.overlay.row_step+study.overlay.seat_height*.11)
	assert(live.seat_at(study,seam) == 1)
	if args.has("--axis-save"):
		var pair := Image.create(main_width*2+8,before.get_height(),false,before.get_format())
		pair.blit_rect(before,Rect2i(Vector2i.ZERO,before.get_size()),Vector2i.ZERO)
		pair.blit_rect(after,Rect2i(Vector2i.ZERO,after.get_size()),Vector2i(main_width+8,0))
		assert(pair.save_png(args[args.find("--axis-save")+1]) == OK)
	var strip := Image.create(study.root.size.x,study.overlay.seat_height*3,false,before.get_format())
	var last_x := 0.
	for frame in 7:
		await render(study,live,1)
		check_axis(study,live)
		var member: Node3D = study.classmates[2][0].head.get_parent()
		var x: float = study.camera.unproject_position(member.position).x
		assert(frame == 0 or x < last_x)
		last_x = x
		assert(is_equal_approx(live.bubbles[2].column,4.+live.RIGHT_SHIFT-live.spread))
		if projects.pager.visible:
			var edge: Vector3 = Vector3.UP*projects.pager.HALF.y
			assert(projects.pager.desk == study.classmates[2][0].desk)
			var plate: Vector4 = projects.pager.desk.get_instance_shader_parameter("nameplate")
			var top: Vector3 = member.to_local(projects.pager.to_global(edge))
			assert(top.is_equal_approx(Vector3(0.,plate.z+edge.y*plate.y,projects.pager.FACE_CENTER_Z)))
			assert(top.y <= 2.281)
		if frame == 1:
			event.position = Vector2(main_width*3.5,hit_y)
			live.click(study,event)
			assert(live.feed.pending_focus.is_empty() and not live.slide_targets.is_empty())
		if args.has("--slide-save") and frame in [0,1,6]:
			var band := Rect2i(0,study.overlay.header+study.overlay.row_step,study.root.size.x,study.overlay.seat_height)
			strip.blit_rect(study.root.get_texture().get_image(),band,Vector2i(0,[0,1,6].find(frame)*band.size.y))
	assert(live.slide_targets.is_empty() and projects.pager.visible)
	if args.has("--slide-save"):
		assert(strip.save_png(args[args.find("--slide-save")+1]) == OK)
	await render(study,live,33)
	assert(projects.width == 5 and live.visible_rows.size() == live.row_limit+4)
	assert(live.seat_at(study,Vector2(2,2)) == -1)
	var size := Vector2(study.root.size)
	event.position = Vector2(size.x*.7,hit_y)
	event.ctrl_pressed = true
	live.click(study,event)
	event.ctrl_pressed = false
	event.shift_pressed = true
	live.click(study,event)
	event.shift_pressed = false
	assert(live.feed.pending_focus.is_empty())
	var prefs := ConfigFile.new()
	var result := prefs.load(file)
	assert(result == OK)
	projects.settings = prefs
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	projects.path = ""
	assert(projects.appearance(seats[1],live.default_blue) == [not live.default_blue,not live.default_blue])
	assert(projects.appearance(seats[6],live.default_blue) == [not live.default_blue,live.default_blue])
	assert(projects.appearance(seats[0],live.default_blue) == [live.default_blue,live.default_blue])
	for index in [0,3,4]:
		projects.change(seats[index],false,live.default_blue)
	projects.change(seats[3],true,live.default_blue)
	assert(projects.appearance(seats[0],live.default_blue)[0] == live.default_blue)
	var next := seats.duplicate(true)
	next[6].attention = false
	next[1].attention = true
	next[10].attention = true
	next.reverse()
	live.accept(study,next)
	await render(study,live,15)
	assert(projects.pinned == "6" and live.visible_rows[1].id == "6")
	assert(projects.pager.visible and projects.pager.text == "!  1/2  ›")
	study.overlay.test_point = Vector2(.7,hit_y/size.y)
	await render(study,live,3)
	assert(live.visible_rows[2].projectName == live.label.heading.text)
	assert(live.label.visible and live.label.heading.text == "小课堂" and live.label.header == {"mode":"write","count":"2/6","agent":"demo"})
	var panel: Window = live.label.panel
	assert(panel.visible and not panel.mouse_passthrough and panel.unfocusable)
	assert(not DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH,panel.get_window_id()))
	assert(DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,panel.get_window_id()))
	assert(panel.position.x+panel.size.x == study.root.position.x+roundi(study.root.size.x*.6) and Vector2(study.root.size) == size)
	assert(live.label.links.focus.visible and live.controls.summaries)
	live.label.links.focus.button_down.emit()
	live.visible_rows[2].revision = "updated"
	live.label.links.focus.pressed.emit()
	assert(live.feed.pending_focus.is_empty())
	await render(study,live,2)
	preload("res://tests/bubble_input.gd").click(live.label,live.label.links.focus)
	assert(live.feed.pending_focus == "1" and live.feed.revision == "updated")
	assert(projects.expanded == "p1")
	live.feed.pending_focus = ""
	live.until = 0
	live.label.clear_content()
	live.feed.next_poll = Time.get_ticks_msec()+5000
	live.online = false
	await render(study,live,2)
	assert(projects.pager.text == "1/2  ›" and live.label.text == "已离线，正在重试")
	live.online = true
	await render(study,live,2)
	if capture(study.root,panel).save_png(path) != OK:
		study.quit(1)
		return
	# Long project and agent names must not push a small bubble over its desk edges.
	var original: String = live.visible_rows[2].projectName
	live.visible_rows[2].projectName = "demo-project-with-a-very-long-name".repeat(3)
	live.visible_rows[2].agent = "A long agent name\nwith two lines".repeat(3)
	study.overlay.zoom(-3)
	await render(study,live,4)
	check_axis(study,live)
	assert(live.label.visible and panel.position.x+panel.size.x == study.root.position.x+roundi(study.root.size.x*.6))
	assert(study.overlay.last_area.encloses(Rect2i(panel.position,panel.size)))
	assert(live.label.count.text == "2/6" and live.label.heading.get_line_count() == 1)
	assert(live.label.heading.text == live.visible_rows[2].projectName and live.label.agent.text.length() > 40)
	for i in live.visible_rows.size():
		var cell: Vector2i = projects.cells[i]
		if cell.x == 0:
			var center: Vector2 = projects.signs[cell.y].get_rect().get_center()
			assert(live.seat_at(study,center) == i)
	if args.has("--summary-save"):
		var small := args[args.find("--summary-save")+1].get_basename()+"-small-grid.png"
		assert(study.root.get_texture().get_image().save_png(small) == OK)
	assert(live.label.agent.get_line_count() == 1 and live.label.agent.get_rect().end.x <= live.label.size.x)
	live.visible_rows[2].projectName = original
	live.visible_rows[2].agent = "demo"
	study.overlay.zoom(3)
	await render(study,live,4)
	study.overlay.test_point = Vector2(-1,-1)
	await render(study,live,2)
	assert(not live.label.visible and not panel.visible)
	event.position = projects.pager.get_rect().get_center()
	live.click(study,event)
	await render(study,live,4)
	assert(live.feed.pending_focus.is_empty() and projects.pager.text == "!  2/2  ›")
	await check_narrow(study,live,main_width)
	next.reverse()
	next[1].attention = false
	live.accept(study,next)
	await render(study,live,2)
	assert(projects.pager.text == "2/2  ›")
	event.button_index = MOUSE_BUTTON_MIDDLE
	for expected in [0,1]:
		live.click(study,event)
		await render(study,live,4)
		check_axis(study,live)
		assert(projects.member_page == expected and projects.pinned == "6")
	assert(projects.width == 2 and live.visible_rows[2].id == "10")
	var reduced := next.duplicate()
	reduced.remove_at(9)
	live.accept(study,reduced)
	await render(study,live,4)
	assert(not projects.pager.visible and projects.member_page == 0)
	assert(not projects.turn(true) and projects.pinned == "6")
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = Vector2(main_width*.5,hit_y)
	assert(live.visible_rows[live.seat_at(study,event.position)].id == "10")
	live.click(study,event)
	assert(projects.chosen_leads.p1 == "10" and live.feed.pending_focus.is_empty())
	assert(projects.expanded == "p1" and live.close_from == 1.)
	var close_strip := Image.create(study.root.size.x,study.overlay.seat_height*3,false,before.get_format())
	var close_width: int = study.root.size.x
	for frame in 6:
		var prior: float = live.spread
		await render(study,live,1)
		check_axis(study,live)
		if frame < 5:
			assert(live.spread < prior and study.root.size.x == close_width)
			assert(projects.pinned == "6")
			assert(is_equal_approx(live.bubbles[3].column,4.+live.RIGHT_SHIFT-2.*live.spread))
		if frame == 1:
			event.position = Vector2(main_width*.5,hit_y)
			live.click(study,event)
			assert(live.feed.pending_focus.is_empty())
		if args.has("--close-save") and frame in [0,2,5]:
			var crop := Rect2i(0,study.overlay.header+study.overlay.row_step,study.root.size.x,study.overlay.seat_height)
			var dest := Vector2i(close_width-study.root.size.x,[0,2,5].find(frame)*crop.size.y)
			close_strip.blit_rect(study.root.get_texture().get_image(),crop,dest)
	if args.has("--close-save"):
		assert(close_strip.save_png(args[args.find("--close-save")+1]) == OK)
	assert(projects.expanded == "" and live.visible_rows[1].id == "10")
	await render(study,live,2)
	check_axis(study,live)
	assert(not projects.pager.visible)
	# Interrupt the slide, reopen, and check that no stale motion or faded icons survive.
	for frames in [2,8]:
		event.position = projects.signs[1].get_rect().get_center()
		live.click(study,event)
		await render(study,live,frames)
		assert(live.slide_targets.is_empty() == (frames == 8))
		event.position = projects.signs[1].get_rect().get_center()
		var initial: float = live.spread
		live.click(study,event)
		assert(live.close_from == initial)
		await render(study,live,1)
		assert(live.spread < initial)
		await render(study,live,6)
		check_axis(study,live)
		assert(projects.width == 1 and live.slide_targets.is_empty() and live.feed.pending_focus.is_empty())
		assert(live.bubbles.all(func(icon): return icon.modulate.a == 1.))
	event.button_index = MOUSE_BUTTON_MIDDLE
	live.click(study,event)
	await render(study,live,3)
	assert(projects.page == 1 and live.visible_rows[0].projectId == projects.groups.keys()[live.row_limit])
	await check_controls(study,live,reduced,file,args)
	await check_dock(study,live,args)
	live.accept(study,[])
	await render(study,live,2)
	assert(live.visible_rows.is_empty())
	assert(live.label.text == "暂无会话" and live.label.position.y >= 0)
	await check_sources(study,live)
	print("PASS projects: priority, pinned identity, exact clicks, styles, save/reload, member and project pages")
	study.quit()

func check_dock(study,live,args: PackedStringArray) -> void:
	var overlay = study.overlay
	var controls = live.controls
	var projects = live.projects
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	live.control_action("dock_side",study)
	await render(study,live,4)
	assert(overlay.left and controls.board.position.x == roundf(overlay.ui_scale()*2))
	if DisplayServer.get_name() != "Wayland":
		assert(study.root.position.x == overlay.last_area.position.x)
	overlay.test_point = controls.gear.get_center()/Vector2(study.root.size)
	await render(study,live,2)
	controls.hover_time -= 400
	await render(study,live,3)
	assert(live.label.text == "设置" and live.label.opens_right)
	var board: Rect2 = controls.board
	event.position = projects.signs[1].get_rect().get_center()
	overlay.test_point = event.position/Vector2(study.root.size)
	live.click(study,event)
	await render(study,live,12)
	assert(projects.width > 1 and board == controls.board)
	assert(projects.signs[1].get_rect().get_center().x < overlay.desk_width())
	overlay.test_point = Vector2(1.33/overlay.columns,(overlay.header+overlay.row_step+overlay.seat_height*.4)/study.root.size.y)
	await render(study,live,5)
	if DisplayServer.get_name() != "Wayland":
		assert(live.label.panel.position.x == study.root.position.x+2*overlay.desk_width())
	if args.has("--settings-save"):
		var folder := args[args.find("--settings-save")+1].get_base_dir()
		assert(study.root.get_texture().get_image().save_png(folder.path_join("dock-left.png")) == OK)
	overlay.test_point = Vector2(-1,-1)
	event.position = controls.minimize.get_center()
	live.click(study,event)
	await render(study,live,3)
	assert(projects.minimized and live.visible_rows.size() == 1 and controls.board == board)
	assert(overlay.header > 0 and overlay.columns == 1 and projects.expanded.is_empty())
	assert(not controls.pages.has_area() and controls.hit(controls.minimize.get_center()) == "restore")
	assert(controls.hit(controls.exit_button.get_center()) == "quit")
	event.position = controls.board.get_center()
	live.click(study,event)
	assert(overlay.dragging and projects.minimized and Engine.max_fps == 60)
	assert(controls.drag_area.mouse_default_cursor_shape == Control.CURSOR_MOVE)
	var pointer: Vector2i = overlay.last_area.get_center()
	overlay.initial_pointer = pointer-Vector2i(100,0)
	overlay.last_pointer = overlay.initial_pointer
	overlay.move_drag(pointer)
	assert(overlay.preview.visible and overlay.preview.unfocusable and overlay.preview.mouse_passthrough)
	overlay.end_drag(true)
	assert(not overlay.preview.visible and overlay.preview.ghost.texture == null and Engine.max_fps == 30)
	event.position = controls.gear.get_center()
	live.click(study,event)
	await render(study,live,2)
	assert(controls.panel.visible and projects.minimized)
	live.close_settings()
	await render(study,live,2)
	if args.has("--settings-save"):
		var folder := args[args.find("--settings-save")+1].get_base_dir()
		assert(study.root.get_texture().get_image().save_png(folder.path_join("minimized.png")) == OK)
	assert(study.classmates.slice(1).all(func(s): return not s[0].head.get_parent().visible))
	assert(projects.settings.get_value("classroom","minimized"))
	event.position = controls.minimize.get_center()
	live.click(study,event)
	await render(study,live,3)
	assert(not projects.minimized and controls.hit(event.position) == "minimize")
	live.click(study,event)
	await render(study,live,3)
	assert(projects.minimized)
	event.position = projects.signs[0].get_rect().get_center()
	live.click(study,event)
	await render(study,live,3)
	assert(not projects.minimized and controls.board.has_area() and live.feed.pending_focus.is_empty())
	live.control_action("dock_reset",study)
	await render(study,live,2)
	assert(not overlay.left and overlay.monitor == -1)
	print("PASS dock: left edge, hover, expansion, minimize, restore")

func check_sources(study,live) -> void:
	var controls = live.controls
	var feed = live.feed
	live.control_action("gear",study)
	await render(study,live,2)
	assert(controls.panel.visible and feed.source == "orca")
	controls.buttons["tab/0"].pressed.emit()
	feed.installation = {"desktop":"/Applications/Orca.app","runtime":"/Applications/Orca.app/Contents/Resources/bin/orca"}
	await render(study,live,2)
	assert(controls.buttons.location.visible and not controls.buttons.download.visible)
	assert(controls.buttons.location.tooltip_text.contains("bin/orca"))
	feed.pending_focus = "stale"
	controls.buttons["source/t3code"].pressed.emit()
	await render(study,live,2)
	assert(feed.source == "t3code" and feed.pending_focus.is_empty() and not live.online)
	assert(controls.buttons.folder_add.visible and live.projects.groups.is_empty())
	assert(feed.installation.is_empty() and not controls.buttons.location.visible)
	feed.installation = {"issue":"notFound"}
	feed.reason = "folders"
	await render(study,live,2)
	assert(controls.buttons.download.visible and feed.download() == "https://t3.codes/download")
	assert(controls.connection.text.contains("T3 Code"))
	feed.next_poll = 5000
	feed.probe_after = 60000
	controls.buttons.recheck.pressed.emit()
	assert(feed.next_poll == 0 and feed.probe_after == 0)
	var old: int = feed.generation
	live.folder_chosen(true,["C:/项目 A"],0,study,old)
	live.folder_chosen(true,["C:/项目 A"],0,study,feed.generation)
	live.folder_chosen(true,["C:/项目 B"],0,study,feed.generation)
	await render(study,live,2)
	assert(feed.folders.size() == 2 and controls.buttons.folder_next.text.contains("项目 B"))
	controls.buttons.privacy.pressed.emit()
	feed.installation = {"desktop":"/private/Applications/T3 Code.app"}
	await render(study,live,2)
	assert(not controls.buttons.folder_next.visible and not controls.buttons.location.visible)
	assert(controls.buttons.folder_next.tooltip_text.is_empty() and controls.buttons.location.tooltip_text.is_empty())
	controls.buttons.privacy.pressed.emit()
	await render(study,live,2)
	assert(controls.buttons.folder_next.visible)
	controls.buttons.folder_remove.pressed.emit()
	assert(feed.folders == ["C:/项目 A"])
	controls.buttons["source/thinkrail"].pressed.emit()
	live.folder_chosen(true,["C:/stale"],0,study,old)
	await render(study,live,2)
	assert(feed.source == "thinkrail" and not controls.buttons.folder_add.visible and feed.folders.is_empty())
	controls.buttons["source/codex"].pressed.emit()
	await render(study,live,2)
	assert(feed.source == "codex" and feed.folders.is_empty())
	assert(not controls.buttons.folder_add.visible and controls.source_caption.text.contains("Codex"))
	feed.installation = {"runtime":"C:/test/state_5.sqlite"}
	await render(study,live,2)
	assert(controls.buttons.location.visible and controls.buttons.download.visible)
	assert(feed.location() == "C:/test/state_5.sqlite")
	controls.buttons["source/thinkrail"].pressed.emit()
	controls.buttons["source/t3code"].pressed.emit()
	var restored := preload("res://classroom/session_feed.gd").new()
	restored.restore(live.projects.settings)
	assert(restored.source == "t3code" and restored.folders == ["C:/项目 A"])
	controls.buttons["source/orca"].pressed.emit()
	live.close_settings()
	print("PASS source picker: reset, stale callbacks, directories, preferences")

func check_controls(study,live,seats: Array,file: String,args: PackedStringArray) -> void:
	var projects = live.projects
	var controls = live.controls
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	assert(controls.pages.has_area() and projects.other_page_attention)
	event.position = controls.pages.get_center()
	live.click(study,event)
	await render(study,live,2)
	assert(projects.page == 0 and not projects.other_page_attention)
	var size: Vector2i = study.root.size
	event.position = controls.gear.get_center()
	live.click(study,event)
	await render(study,live,4)
	assert(controls.panel.visible and not live.label.panel.visible and study.root.size == size)
	var centered: Vector2i = preload("res://overlay/desktop_popup.gd").center(controls.panel,study.root.current_screen)
	assert(controls.panel.position == centered)
	assert(controls.hit(controls.exit_button.get_center()) == "quit")
	assert(not controls.gear.intersects(controls.exit_button))
	var settings_window: int = controls.panel.get_window_id()
	assert(controls.app_scroll.visible and controls.buttons.filter.is_visible_in_tree())
	assert(controls.panel.content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS)
	assert(controls.panel.get_texture().get_image().get_size() == controls.panel.size)
	assert(controls.buttons["tab/1"].position.y < controls.buttons["tab/0"].position.y)
	var density: float = controls.Metrics.SCALE
	assert(Vector2(controls.SIZE)*density == Vector2(828,522))
	assert(controls.buttons.filter.get_theme_font_size("font_size")*density == 12)
	assert(controls.detail_title.get_theme_font_size("font_size")*density == 15)
	await visit(study,live,args,"tab/3","about")
	assert(controls.buttons.github.visible and controls.about_icon.texture != null)
	await visit(study,live,args,"tab/0","source")
	assert(controls.source_caption.visible and not controls.buttons["language/en"].is_visible_in_tree())
	for spec in live.feed.catalog:
		assert(controls.buttons["source/"+spec.id].icon != null)
	await visit(study,live,args,"tab/2","project")
	assert(controls.buttons["cut/0"].visible and controls.buttons["scope/1"].visible)
	var selected: Dictionary = projects.selected()
	for view in ["side","back","angle"]:
		controls.mannequin.turn({"side":-PI*.5,"back":PI,"angle":-.73}[view]-.55)
		await visit(study,live,args,"turn/right",view)
	await visit(study,live,args,"turn/front","front")
	await visit(study,live,args,"garment/1","pants")
	await visit(study,live,args,"piece/1/1","shorts")
	await visit(study,live,args,"garment/2","shoes")
	await visit(study,live,args,"piece/2/3","boots")
	controls.buttons["garment/0"].pressed.emit()
	await render(study,live,3)
	for i in range(2,6):
		await visit(study,live,args,"cut/"+str(i),"style-"+str(i))
	await visit(study,live,args,"garment/1","locked")
	assert(controls.buttons["piece/1/0"].disabled and controls.buttons["piece/1/4"].disabled)
	assert(controls.buttons["uniform/1/1"].disabled and projects.cuts(selected.projectId,true) == [5,4,3])
	controls.buttons["garment/0"].pressed.emit()
	await render(study,live,2)
	await visit(study,live,args,"cut/0","restored")
	assert(projects.cuts(selected.projectId,true) == [0,1,3])
	controls.buttons.project_next.pressed.emit()
	await render(study,live,2)
	assert(projects.selected().projectId != selected.projectId)
	await visit(study,live,args,"scope/1","agent")
	assert(live.editor.visible and not controls.buttons["cut/0"].visible)
	var initial_size: Vector2i = controls.panel.size
	var first_id: String = live.editor.target
	var hair: int = (live.editor.look.hair+1)%6
	live.editor.select("hair/"+str(hair))
	controls.buttons.member_next.pressed.emit()
	var member: Dictionary = projects.selected()
	await render(study,live,3)
	assert(live.editor.target == member.id and member.id != first_id and controls.page.visible)
	assert(live.editor.panel.get_window_id() == settings_window)
	controls.buttons.member_prev.pressed.emit()
	await render(study,live,3)
	assert(live.editor.target == first_id and live.editor.look.hair == hair)
	controls.buttons["tab/1"].pressed.emit()
	await render(study,live,2)
	assert(not live.editor.visible and controls.buttons["scope/1"].visible)
	controls.buttons["scope/1"].pressed.emit()
	await render(study,live,2)
	assert(live.editor.target == first_id and live.editor.look.hair == hair)
	assert(projects.settings.get_value("classroom","appearance_expanded") and projects.settings.get_value("classroom","agent_tab"))
	var back := InputEventMouseButton.new()
	back.position = live.editor.position+live.editor.hits.cancel.get_center()
	back.button_index = MOUSE_BUTTON_LEFT
	back.pressed = true
	controls.panel.push_input(back,true)
	back.pressed = false
	controls.panel.push_input(back,true)
	await render(study,live,2)
	assert(live.editor.look == live.editor.original)
	controls.buttons["tab/2"].pressed.emit()
	await render(study,live,2)
	assert(not controls.buttons["scope/0"].visible and live.editor.visible)
	controls.buttons["tab/2"].pressed.emit()
	await render(study,live,2)
	controls.buttons["scope/0"].pressed.emit()
	await render(study,live,2)
	assert(controls.panel.visible and controls.page.visible and not live.editor.visible)
	assert(controls.panel.get_window_id() == settings_window and controls.panel.size == initial_size)
	controls.buttons.project_prev.pressed.emit()
	await render(study,live,2)
	var motion := InputEventMouseMotion.new()
	motion.position = controls.heading.get_rect().get_center()
	controls.panel.push_input(motion,true)
	assert(controls.panel.gui_get_hovered_control() == controls.title_bar)
	motion.position = controls.buttons.close.get_rect().get_center()
	controls.panel.push_input(motion,true)
	assert(controls.panel.gui_get_hovered_control() == controls.buttons.close)
	# Simulate a staged release without starting a network worker in replay.
	controls.updates.current = "0.7.0"
	controls.updates.state = "ready"
	controls.updates.version = "0.8.0"
	controls.updates.available = true
	await visit(study,live,args,"tab/1","app")
	assert(controls.buttons.questions.text == "气泡操作" and controls.buttons.questions.get_meta("on"))
	assert(controls.buttons.summaries.get_meta("on"))
	assert(controls.buttons.update_now.visible and controls.buttons.update_now.text == "重启更新")
	assert(not controls.buttons.has("next") and not controls.buttons.has("prev"))
	# Current options fit. Exercise overflow with a shorter detail viewport.
	assert(not controls.app_scroll.get_v_scroll_bar().visible)
	var full_height: float = controls.app_scroll.size.y
	controls.app_scroll.size.y -= 56
	await render(study,live,2)
	var wheel := InputEventMouseButton.new()
	wheel.position = controls.buttons.filter.get_global_rect().get_center()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	controls.panel.push_input(wheel,true)
	await render(study,live,2)
	assert(controls.app_scroll.scroll_vertical > 0)
	assert(controls.buttons.update_download.get_global_rect().end.y <= controls.app_scroll.get_rect().end.y)
	wheel.pressed = false
	controls.panel.push_input(wheel,true)
	motion.position = controls.buttons.update_download.get_global_rect().get_center()
	controls.panel.push_input(motion,true)
	assert(controls.panel.gui_get_hovered_control() == controls.buttons.update_download)
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = controls.buttons.update_download.get_global_rect().get_center()
		controls.panel.push_input(click,true)
		await render(study,live,1)
	assert(not controls.updates.auto_download)
	controls.app_scroll.size.y = full_height
	controls.buttons.update_check.pressed.emit()
	controls.buttons.update_channel.pressed.emit()
	assert(controls.updates.channel == "stable" and controls.updates.version.is_empty())
	assert(not projects.settings.get_value("classroom","update_check"))
	controls.updates.available = false
	controls.updates.revision += 1
	await render(study,live,3)
	assert(controls.buttons.filter.visible and not controls.buttons.project_next.visible)
	var moved := centered+Vector2i(30,18)
	controls.panel.position = moved
	assert(controls.app_scroll.scroll_vertical == 0)
	assert(projects.page == 0)
	projects.path = file
	controls.buttons.filter.pressed.emit()
	await render(study,live,4)
	assert(projects.attention_only and projects.project_ids == ["p1"])
	assert(projects.groups["p1"].size() == 5 and live.visible_rows[0].id == "10")
	assert(projects.selected().id == "10")
	controls.buttons["tab/2"].pressed.emit()
	controls.buttons["scope/0"].pressed.emit()
	await render(study,live,2)
	controls.buttons["cut/1"].pressed.emit()
	for key in ["uniform/0/2","uniform/1/2","uniform/2/1"]:
		controls.buttons[key].pressed.emit()
	await render(study,live,3)
	assert(projects.outfit("p1",true) == [2,2,1])
	assert(study.classmates[0][0].shirt.material_override.get_shader_parameter("shirt_color").is_equal_approx(live.Portrait.ink("c15c45")))
	assert(study.classmates[0][0].blouse.visible)
	assert(not controls.pages.has_area())
	assert(study.root.size.x == size.x and study.overlay.rows == 1)
	if args.has("--settings-save"):
		var left := controls.panel.get_texture().get_image() as Image
		var right := study.root.get_texture().get_image() as Image
		var preview := Image.create(left.get_width()+6+right.get_width(),maxi(left.get_height(),right.get_height()),false,left.get_format())
		preview.blit_rect(left,Rect2i(Vector2i.ZERO,left.get_size()),Vector2i.ZERO)
		preview.blit_rect(right,Rect2i(Vector2i.ZERO,right.get_size()),Vector2i(left.get_width()+6,0))
		assert(preview.save_png(args[args.find("--settings-save")+1]) == OK)
	controls.buttons["tab/1"].pressed.emit()
	await render(study,live,2)
	assert(not controls.app_scroll.get_v_scroll_bar().visible)
	for down in [true,false]:
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = down
		press.position = controls.buttons.minus.get_global_rect().get_center()
		controls.panel.push_input(press,true)
		await render(study,live,1)
	await render(study,live,2)
	assert(study.overlay.logical_height == 150 and controls.panel.position == moved)
	var saved := ConfigFile.new()
	assert(saved.load(file) == OK and saved.get_value("classroom","height") == 150)
	assert(saved.get_value("classroom","attention_only") and saved.has_section("projects"))
	assert(saved.get_value("uniforms","p1") == [2,2,1])
	var current: String = projects.selected().id
	controls.buttons["language/en"].pressed.emit()
	await render(study,live,2)
	assert(controls.heading.text == "Classroom" and controls.app_labels["语言"].text == "Language")
	assert(controls.buttons.filter.text == "Needs attention only" and controls.buttons.filter.get_meta("on"))
	assert(saved.get_value("projects","p1") == true)
	assert(saved.get_value("classroom","settings_tab") == 1)
	await visit(study,live,args,"tab/2","project-en")
	assert(controls.project_caption.text == "小课堂" and projects.selected().id == current)
	await visit(study,live,args,"tab/1","app-en")
	assert(study.overlay.FPS_OPTIONS == [30,60,0])
	for rate in [60,0,30]:
		controls.buttons["fps/"+str(rate)].pressed.emit()
		if rate == 0:
			var screen: int = study.overlay.monitor if study.overlay.monitor >= 0 else DisplayServer.get_primary_screen()
			assert(Engine.max_fps == study.overlay.display_fps(DisplayServer.screen_get_refresh_rate(screen)))
		else:
			assert(Engine.max_fps == rate)
		assert(saved.load(file) == OK and saved.get_value("classroom","fps") == rate)
	assert(saved.load(file) == OK and saved.get_value("classroom","language") == "en")
	controls.buttons["language/zh"].pressed.emit()
	await render(study,live,2)
	assert(controls.heading.text == "教室设置" and controls.app_labels["语言"].text == "语言")
	projects.path = ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	controls.buttons.reset.pressed.emit()
	controls.buttons.close.pressed.emit()
	await render(study,live,3)
	assert(study.overlay.logical_height == 180 and not controls.panel.visible)
	controls.open(study.overlay)
	assert(controls.panel.position == centered)
	controls.panel.hide()
	await check_summary(study,live,seats,args)
	event.position = projects.signs[0].get_rect().get_center()
	live.click(study,event)
	await render(study,live,8)
	assert(projects.width == 5 and live.visible_rows.size() == 5)
	for i in 5:
		var student: Dictionary = study.classmates[i][0]
		assert(student.shirt.material_override.get_shader_parameter("shirt_color").is_equal_approx(live.Portrait.ink("c15c45")))
		assert(student.body.material_override.get_shader_parameter("shoe_color").is_equal_approx(live.Portrait.ink("e9cf9c")))
	for top in [4,5]:
		assert(projects.set_cut("p1",0,top,true))
		await render(study,live,3)
		for i in 5:
			var body: MeshInstance3D = study.classmates[i][0].body
			var cut: Vector3i = body.material_override.get_shader_parameter("uniform_cut")
			assert(cut.x == top and cut.y == top-1 and body.get_node("NeckTrim").visible)
		if args.has("--settings-save"):
			var directory := args[args.find("--settings-save")+1].get_base_dir()
			assert(study.root.get_texture().get_image().save_png(directory.path_join("class-%d.png"%top)) == OK)
	assert(projects.set_cut("p1",0,1,true))
	var quiet := seats.duplicate(true)
	for seat in quiet:
		seat.attention = false
	live.accept(study,quiet)
	await render(study,live,3)
	assert(projects.expanded.is_empty() and live.visible_rows.is_empty())
	assert(controls.empty.has_area() and not live.label.panel.visible)
	assert(not study.classmates[0][0].head.get_parent().visible)
	live.accept(study,seats)
	await render(study,live,2)
	assert(live.visible_rows.size() == 1 and not controls.empty.has_area())
	live.accept(study,quiet)
	await render(study,live,2)
	event.position = controls.empty.get_center()
	live.click(study,event)
	await render(study,live,3)
	assert(not projects.attention_only and projects.project_ids == projects.groups.keys())
	assert(study.root.size == size and live.feed.pending_focus.is_empty())
	print("PASS controls: scroll, source icons, language, project pages, attention filter, group membership, restore, zoom and preferences")


func check_summary(study,live,seats: Array,args: PackedStringArray) -> void:
	var details := seats.duplicate(true)
	var excerpt := "已调整桌牌和气泡的位置。展开与收起测试通过，尚未验证多屏切换。"
	for seat in details:
		seat.reply = excerpt
		seat.summary = "修改布局"
		if seat.attention:
			seat.mode = "wait"
	var controls = live.controls
	assert(controls.summaries and live.feed.questions)
	controls.buttons.summaries.pressed.emit()
	assert(not controls.summaries and live.feed.questions)
	assert(not live.projects.settings.get_value("classroom","hover_excerpts"))
	live.until = 0
	study.overlay.test_point = Vector2(.5,.33)
	controls.buttons.summaries.pressed.emit()
	live.accept(study,details.duplicate(true))
	await render(study,live,5)
	var panel: Window = live.label.panel
	controls.buttons.privacy.pressed.emit()
	assert(controls.privacy and not controls.summaries and not panel.visible)
	assert(live.projects.settings.get_value("classroom","privacy"))
	assert(live.projects.settings.get_value("classroom","hover_excerpts"))
	live.accept(study,details.duplicate(true))
	await render(study,live,5)
	var visible: Dictionary = live.visible_rows[0]
	var masked: String = live.projects.project_title(visible,true)
	assert(live.projects.signs[0].text.contains(masked) and masked != visible.projectName)
	assert(live.label.heading.text.begins_with("项目 ") and live.label.agent.text.begins_with("成员 "))
	assert(live.label.body.text.is_empty() and live.label.action_keys.is_empty())
	assert(live.rows.all(func(row): return not row.has("reply") and not row.has("summary")))
	controls.buttons.privacy.pressed.emit()
	assert(not controls.privacy and controls.summaries)
	live.accept(study,details.duplicate(true))
	await render(study,live,5)
	assert(live.label.heading.get_line_count() == 1 and live.label.body.visible)
	var pixels := panel.get_texture().get_image() as Image
	var ink := 0
	for y in range(roundi(pixels.get_height()*.5),pixels.get_height()-12):
		for x in range(32,pixels.get_width()-42):
			var color := pixels.get_pixel(x,y)
			if color.a > .9 and color.r < .55:
				ink += 1
	assert(ink > 30,"The detail portion of the bubble was blank")
	assert(panel.visible and live.label.heading.text == live.label.text and live.label.body.text == excerpt)
	assert(not live.label.text.contains("修改布局"))
	assert(live.projects.settings.get_value("classroom","hover_excerpts"))
	assert(panel.position.x+panel.size.x <= study.root.position.x)
	assert(study.overlay.last_area.encloses(Rect2i(panel.position,panel.size)))
	if args.has("--summary-save"):
		assert(capture(study.root,panel).save_png(args[args.find("--summary-save")+1]) == OK)
	var compact_size := panel.size
	var regular_px: int = live.label.pixels
	var original: int = study.overlay.logical_height
	var sign = live.projects.signs[0]
	for zoom in [90,120,180,320,original]:
		study.overlay.logical_height = zoom
		study.overlay.layout()
		await render(study,live,4)
		var rect: Rect2 = sign.get_rect()
		var density: float = study.overlay.ui_scale()
		assert(panel.visible and panel.size == compact_size and live.label.pixels == regular_px)
		assert(absf(rect.size.y/density-sign.HEIGHT) < 1.)
		assert(rect.position.x >= 0 and rect.end.x <= study.root.size.x)
		assert(live.seat_at(study,rect.get_center()) == 0)
		if args.has("--summary-save"):
			var path := args[args.find("--summary-save")+1].get_basename()+"-%d.png"%zoom
			assert(study.root.get_texture().get_image().save_png(path) == OK)
	for seat in details:
		seat.reply = excerpt.repeat(16)+"最后一行。"
	live.accept(study,details.duplicate(true))
	await render(study,live,4)
	assert(live.label.body.get_line_count() > 10 and panel.size.y > compact_size.y)
	assert(live.label.body.text.ends_with("最后一行。"))
	if args.has("--summary-save"):
		var target := args[args.find("--summary-save")+1].get_basename()+"-long.png"
		assert(panel.get_texture().get_image().save_png(target) == OK)
	assert(study.overlay.last_area.encloses(Rect2i(panel.position,panel.size)))
	for seat in details:
		seat.reply = excerpt.repeat(100)
	live.accept(study,details.duplicate(true))
	await render(study,live,4)
	assert(live.label.body.get_content_height() > live.label.scroll.size.y)
	assert(panel.size.y <= floori(study.overlay.last_area.size.y*.70))
	assert(study.overlay.last_area.encloses(Rect2i(panel.position,panel.size)))
	assert(not panel.mouse_passthrough and panel.unfocusable)
	var bubble = live.label
	var input := preload("res://tests/bubble_input.gd")
	var current: String = bubble.seat_id
	var title: Vector2 = bubble.heading.position
	assert(bubble.retain(panel.position+panel.size/2,Time.get_ticks_msec()))
	input.click(bubble,bubble.scroll,MOUSE_BUTTON_WHEEL_DOWN)
	await render(study,live,2)
	assert(bubble.scroll.scroll_vertical > 0 and bubble.heading.position == title and panel.unfocusable)
	bubble.scroll.scroll_vertical = 0
	await render(study,live,2)
	input.select_first_words(bubble)
	await render(study,live,2)
	var selected: String = bubble.body.get_selected_text()
	assert(not selected.is_empty() and excerpt.contains(selected))
	assert(not panel.unfocusable and panel.gui_get_focus_owner() == bubble.body)
	assert(bubble.seat_id == current and panel.visible)
	study.overlay.test_point = Vector2(2,2)
	await study.root.get_tree().create_timer(.25).timeout
	await render(study,live,2)
	assert(not panel.visible and panel.unfocusable)
	study.overlay.test_point = Vector2(.5,.33)
	for seat in details:
		seat.erase("reply")
	live.accept(study,details.duplicate(true))
	await render(study,live,3)
	assert(live.label.heading.get_line_count() == 1 and live.label.body.text == "修改布局" and panel.size.y <= compact_size.y)
	if OS.get_name() in ["macOS","Windows","Linux"]:
		assert(live.feed.questions and live.feed.source == "orca")
		controls.buttons.questions.pressed.emit()
		assert(not live.feed.questions and not live.projects.settings.get_value("classroom","orca_terminal_questions"))
		controls.buttons.questions.pressed.emit()
		assert(live.projects.settings.get_value("classroom","orca_terminal_questions"))
		for multiple in [false,true]:
			var test_rows := details.duplicate(true)
			var token := ("multiple" if multiple else "single").sha256_text()
			for s in test_rows:
				s.attention = true
				s.mode = "wait"
				s.eventId = token
				s.prompt = {"question":"选择格式","options":["PNG","JPG"],"multiple":multiple,"token":token}
			bubble.clear_content()
			live.accept(study,test_rows)
			await render(study,live,4)
			assert(bubble.choices.size() == 2 and bubble.links.submit.disabled)
			input.click(bubble,bubble.choices[0])
			input.click(bubble,bubble.choices[1])
			var expected := [0,1] if multiple else [1]
			assert(bubble.checked_indices() == expected and live.feed.pending_answer.is_empty())
			await render(study,live,2)
			var target: String = bubble.seat_id
			input.click(bubble,bubble.links.submit)
			assert(live.feed.pending_answer == {"id":target,"token":token,"indices":expected})
			assert(live.feed.pending_focus.is_empty())
			live.feed.pending_answer = {}
		# A visible async question goes directly to radio choices. An
		# unrelated agent update must not reset the selection.
		var timed := details.duplicate(true)
		for s in timed:
			s.mode = "wait"
			s.attention = true
			s.eventId = "timed".sha256_text()
			s.prompt = {"kind":"queued","question":"选择导出格式","options":["图片 PNG","文档 PDF","稍后决定"],"multiple":false,"token":"timed"}
		bubble.clear_content()
		live.accept(study,timed.duplicate(true))
		await render(study,live,4)
		assert(bubble.choices.size() == 3 and bubble.links.submit.text == "提交" and bubble.links.submit.disabled)
		input.click(bubble,bubble.choices[1])
		for s in timed:
			s.reply = "仍在工作"
		live.accept(study,timed.duplicate(true))
		await render(study,live,3)
		assert(bubble.checked_indices() == [1] and live.feed.pending_answer.is_empty())
		var timed_target: String = bubble.seat_id
		input.click(bubble,bubble.links.submit)
		assert(live.feed.pending_answer == {"id":timed_target,"indices":[1],"token":"timed"})
		live.feed.pending_answer = {}
		var queued := details.duplicate(true)
		for s in queued:
			s.mode = "wait"
			s.attention = true
			s.eventId = "queue".sha256_text()
			s.prompt = {"kind":"expand","question":"选择格式","options":[],"multiple":false,"token":"view"}
		bubble.clear_content()
		live.accept(study,queued)
		await render(study,live,4)
		assert(bubble.links.submit.text == "查看选项" and not bubble.links.submit.disabled)
		input.click(bubble,bubble.links.submit)
		assert(live.feed.pending_answer.expand and bubble.panel.visible and bubble.links.submit.disabled)
		live.feed.pending_answer = {}
		for s in queued:
			s.prompt = {"kind":"queued","question":"选择格式","options":["图片 PNG","文档 PDF"],"multiple":false,"token":"expanded"}
		live.accept(study,queued)
		await render(study,live,4)
		assert(bubble.choices.size() == 2 and bubble.links.submit.disabled and not bubble.entry.visible)
		input.click(bubble,bubble.choices[1])
		input.click(bubble,bubble.links.submit)
		assert(live.feed.pending_answer.indices == [1])
		live.feed.pending_answer = {}
		var rich := details.duplicate(true)
		for s in rich:
			s.mode = "done"
			s.attention = true
			s.conversation = "新版封面导出"
			s.reply = "两种尺寸都已导出。\n\n| 版本 | 尺寸 | 状态 |\n| --- | ---: | --- |\n| 横屏 | 1920 × 1080 | 完成 |\n| 竖屏 | 1080 × 1920 | 完成 |\n\n请选择要发布的版本。"
			s.artifacts = [{"name":"docs/封面.png","token":"image"},{"name":"example.org · cover.jpg","token":"web","external":true}]
		bubble.clear_content()
		live.accept(study,rich)
		await render(study,live,5)
		assert(bubble.agent.text == "新版封面导出" and bubble.speaker.text == "AI 回复")
		assert(bubble.documents.size() == 2 and "图片链接" in bubble.documents[1].text)
		assert("竖屏" in bubble.body.get_parsed_text() and "---" not in bubble.body.get_parsed_text())
		if args.has("--summary-save"):
			var rich_path := args[args.find("--summary-save")+1].get_basename()+"-table.png"
			assert(panel.get_texture().get_image().save_png(rich_path) == OK)
		for s in rich:
			s.erase("reply")
			s.erase("artifacts")
			s.summaryRole = "user"
		live.accept(study,rich)
		await render(study,live,3)
		assert(bubble.speaker.text == "你" and bubble.body.text == "修改布局")
		var finished := details.duplicate(true)
		for s in finished:
			s.mode = "done"
			s.attention = true
			s.reply = "新版封面已完成"
			s.artifacts = [{"name":"docs/cover.png","token":"file-one"}]
			s.prompt = {"kind":"follow","question":"","options":[],"multiple":false,"token":"turn-one"}
		bubble.clear_content()
		live.accept(study,finished)
		await render(study,live,4)
		assert(bubble.entry.visible and bubble.documents.size() == 1 and bubble.links.read.visible)
		assert(bubble.links.focus.visible and bubble.links.focus.get_rect().end.x <= bubble.links.read.position.x)
		assert(not bubble.links.read.get_rect().intersects(bubble.links.submit.get_rect()))
		assert(bubble.documents[0].get_global_rect().end.y < bubble.entry.global_position.y)
		var long_reply := finished.duplicate(true)
		for s in long_reply:
			s.reply = excerpt.repeat(90)+"最后一行。"
		live.accept(study,long_reply)
		await render(study,live,4)
		var fixed_y: float = bubble.entry.global_position.y
		assert(bubble.scroll.get_v_scroll_bar().visible)
		assert(bubble.scroll.get_global_rect().end.y < fixed_y)
		bubble.scroll.scroll_vertical = 999999
		await render(study,live,3)
		assert(bubble.scroll.scroll_vertical > 0 and bubble.entry.global_position.y == fixed_y)
		assert(bubble.entry.get_global_rect().end.y < bubble.links.submit.global_position.y)
		assert(bubble.documents[0].get_global_rect().end.y <= bubble.scroll.get_global_rect().end.y+1)
		input.click(bubble,bubble.entry)
		bubble.entry.insert_text_at_caret("继续")
		input.enter(bubble,true)
		bubble.entry.insert_text_at_caret("第二行")
		await render(study,live,4)
		assert(bubble.entry.get_global_rect().end.y < bubble.links.submit.global_position.y)
		assert(bubble.documents[0].get_global_rect().end.y <= bubble.scroll.get_global_rect().end.y+1)
		assert(panel.size.y <= floori(study.overlay.last_area.size.y*.70))
		if args.has("--summary-save"):
			var long_path := args[args.find("--summary-save")+1].get_basename()+"-long-follow.png"
			assert(panel.get_texture().get_image().save_png(long_path) == OK)
		input.enter(bubble)
		assert(live.feed.pending_answer.get("text") == "继续\n第二行")
		live.feed.pending_answer = {}
		bubble.clear_content()
		live.accept(study,finished)
		await render(study,live,4)
		input.click(bubble,bubble.entry)
		input.enter(bubble)
		assert(live.feed.pending_answer.is_empty() and bubble.entry.text.is_empty())
		bubble.entry.insert_text_at_caret("继续推进")
		await render(study,live,2)
		assert(not panel.unfocusable and not bubble.links.submit.disabled)
		input.enter(bubble,false,true)
		input.enter(bubble,true)
		assert(live.feed.pending_answer.is_empty() and bubble.entry.text == "继续推进\n")
		bubble.entry.insert_text_at_caret("保留透明背景")
		await render(study,live,3)
		assert(bubble.entry.text == "继续推进\n保留透明背景")
		if args.has("--summary-save"):
			var preview_path := args[args.find("--summary-save")+1].get_basename()+"-follow.png"
			assert(panel.get_texture().get_image().save_png(preview_path) == OK)
		var follow_id: String = bubble.seat_id
		input.enter(bubble)
		assert(live.feed.pending_answer == {"id":follow_id,"token":"turn-one","indices":[],"text":"继续推进\n保留透明背景"})
		live.feed.pending_answer = {}
		bubble.clear_content()
		await render(study,live,3)
		assert(bubble.entry.text.is_empty() and bubble.links.submit.disabled)
		input.click(bubble,bubble.documents[0])
		assert(live.feed.pending_answer == {"id":follow_id,"token":"file-one","file":true})
		live.feed.pending_answer = {}
		bubble.clear_content()
		await render(study,live,3)
		input.click(bubble,bubble.links.read)
		assert(live.attention.marks.has(follow_id))
		# An idle project only appears when the attention filter is off.
		live.projects.attention_only = false
		for s in finished:
			s.mode = "idle"
			s.attention = false
			s.prompt.token = "turn-two"
		bubble.clear_content()
		live.accept(study,finished)
		await render(study,live,4)
		assert(bubble.entry.visible and not bubble.links.read.visible)
		input.click(bubble,bubble.entry)
		bubble.entry.insert_text_at_caret("继续")
		bubble.entry.text_changed.emit()
		input.click(bubble,bubble.links.submit)
		assert(live.feed.pending_answer.get("text") == "继续")
		live.feed.pending_answer = {}
		live.projects.attention_only = true
		var approval := details.duplicate(true)
		for s in approval:
			s.mode = "wait"
			s.attention = true
			s.prompt = {"kind":"create","question":"project/notes.txt\n\n今天更新了封面。","options":["Allow once","Reject"],"multiple":false,"token":"file-create"}
		bubble.clear_content()
		live.accept(study,approval)
		await render(study,live,4)
		assert(not bubble.entry.visible and bubble.documents.is_empty() and bubble.links.submit.disabled)
		assert(bubble.choices.size() == 2 and not bubble.links.read.visible)
		input.click(bubble,bubble.choices[1])
		assert(live.feed.pending_answer.is_empty())
		bubble.links.submit.button_down.emit()
		for s in approval:
			s.prompt.token = "new-create"
		live.accept(study,approval)
		await render(study,live,3)
		bubble.links.submit.pressed.emit()
		assert(live.feed.pending_answer.is_empty() and bubble.links.submit.disabled)
		if args.has("--summary-save"):
			var permission_path := args[args.find("--summary-save")+1].get_basename()+"-permission.png"
			assert(panel.get_texture().get_image().save_png(permission_path) == OK)
		controls.buttons.questions.pressed.emit()
		assert(not live.feed.questions and live.rows.all(func(s): return not s.has("prompt")))
		print("PASS Orca actions: single, multiple, explicit submit, clearing")
	for seat in details:
		seat.reply = excerpt
	controls.buttons.summaries.pressed.emit()
	assert(not live.projects.settings.get_value("classroom","hover_excerpts"))
	assert(not panel.visible and live.label.text.is_empty())
	assert(live.rows.all(func(s): return not s.has("summary") and not s.has("reply")))
	live.accept(study,details)
	await render(study,live,3)
	assert(not live.label.text.contains(excerpt) and live.label.heading.get_line_count() == 1 and live.label.body.text.is_empty())
	assert(live.rows.all(func(s): return not s.has("summary") and not s.has("reply")))
	study.overlay.test_point = Vector2(-1,-1)
	print("PASS local excerpt: default on, placement, immediate clear and stale poll discard")

func check_narrow(study,live,desk_width: int) -> void:
	var projects = live.projects
	var area: Rect2i = study.overlay.last_area
	var right := area.end.x
	for slots in [2,1,4]:
		var width: int = (slots+1)*desk_width+100
		study.overlay.last_area = Rect2i(right-width,area.position.y,width,area.size.y)
		live.reflow(study)
		# place() rearms the real monitor poll. Keep slow frames from replacing
		# the simulated work area before the assertions. Restoring it below rearms polling.
		study.overlay.next_layout = Time.get_ticks_msec()+300000
		await render(study,live,2)
		assert(projects.member_slots == slots and projects.pinned == "6")
		assert(live.visible_rows[2].id == "10")
		assert(study.root.position.x+study.root.size.x == right)
		assert(study.root.size.x <= width and study.overlay.desk_width() == desk_width)
		assert(projects.turn(true))
		live.arrange(study)
		study.overlay.next_layout = Time.get_ticks_msec()+300000
		await render(study,live,2)
		assert(projects.width == slots+1 and projects.member_page == 0)
		check_axis(study,live)
		assert(study.root.position.x == study.overlay.last_area.position.x+100)
		for n in projects.member_pages-1:
			projects.turn(true)
		live.arrange(study)
	study.overlay.last_area = area
	live.reflow(study)
	await render(study,live,2)
	assert(projects.member_page == 1 and projects.width == 2)
	print("PASS narrow layouts: 2, 1 and 4 members, page anchor, optical axis and desktop edge")

func visit(study, live, args: PackedStringArray, key: String, name: String) -> void:
	var controls = live.controls
	assert(controls.buttons[key].visible)
	controls.buttons[key].pressed.emit()
	await render(study,live,4)
	if args.has("--settings-save"):
		var folder := args[args.find("--settings-save")+1].get_base_dir()
		var image := controls.panel.get_texture().get_image() as Image
		assert(image.save_png(folder.path_join("settings-"+name+".png")) == OK)
