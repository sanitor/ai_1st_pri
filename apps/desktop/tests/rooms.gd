extends RefCounted

# Opt-in live Windows smoke test. Use the regular app arguments plus
# --rooms-test. Only read snapshots, never focus or submit to a terminal.
func run(rooms) -> void:
	var tree: SceneTree = rooms.root.get_tree()
	print("ROOMS test started")
	var local = rooms.views.orca
	var deadline := Time.get_ticks_msec()+22000
	while rooms.hosts.is_empty() and Time.get_ticks_msec() < deadline:
		await tree.process_frame
	if rooms.hosts.is_empty():
		push_error("Expected a paired Orca host")
		tree.quit(1)
		return
	var peer: String = rooms.hosts.keys()[0]
	var id := "orca-"+peer
	var panel = local.live.controls
	panel.tab = 0
	panel.privacy = true
	panel.open(local.overlay)
	await tree.create_timer(.35).timeout
	if OS.get_cmdline_user_args().has("--rooms-screenshot"):
		panel.panel.get_texture().get_image().save_png("res://.godot/test-rooms.png")
	var list = panel.source_list
	if not list.actions.has("open/"+id) or not list.actions.has("close/orca") or not list.actions.has("open/thinkrail"):
		push_error("Expected paired host on the management page")
		tree.quit(1)
		return
	list.actions.expand.pressed.emit()
	await tree.create_timer(.2).timeout
	assert(not list.actions.has("open/"+id))
	list.actions.expand.pressed.emit()
	await tree.create_timer(.2).timeout
	list.actions["settings/t3code"].pressed.emit()
	await tree.create_timer(.45).timeout
	assert(panel.selected_feed().source == "t3code" and rooms.views.size() == 1)
	panel.buttons["room/details"].pressed.emit()
	await tree.create_timer(.2).timeout
	list.actions["open/"+id].pressed.emit()
	await tree.create_timer(.45).timeout
	if not rooms.views.has(id):
		push_error("Open action failed")
		tree.quit(1)
		return
	rooms.open_room(id)
	var remote = rooms.views[id]
	assert(list.actions.has("close/"+id))
	remote.live.close_settings()
	local.live.close_settings()
	print("ROOMS windows ",local.root.get_window_id()," ",remote.root.get_window_id()," dock ",local.overlay.left," ",remote.overlay.left," worlds ",local.root.find_world_3d()," ",remote.root.find_world_3d())
	if rooms.views.size() != 2 or local.root.get_window_id() == remote.root.get_window_id() or local.root.find_world_3d() == remote.root.find_world_3d() or remote.overlay.left == local.overlay.left:
		push_error("Window isolation failed")
		tree.quit(1)
		return
	while not remote.live.online and Time.get_ticks_msec() < deadline:
		await tree.process_frame
	print("ROOMS local=",local.live.rows.size()," remote=",remote.live.rows.size()," polls=",local.live.checks,"/",remote.live.checks)
	if not remote.live.online or not local.live.online or remote.live.feed.scope != peer:
		push_error("Room snapshots unavailable")
		tree.quit(1)
		return
	for row in remote.live.rows:
		if local.live.rows.any(func(s): return s.id == row.id):
			push_error("Cross-room session")
			tree.quit(1)
			return
	if OS.get_name() == "Windows":
		# A resize can complete before the new plaque texture is available.
		var visible := false
		for attempt in 12:
			await tree.create_timer(.15).timeout
			await RenderingServer.frame_post_draw
			if plaque_visible(local) and plaque_visible(remote):
				visible = true
				break
		if not visible:
			push_error("Native room plaque is missing")
			tree.quit(1)
			return
	if OS.get_cmdline_user_args().has("--rooms-screenshot"):
		save_sign(local,"local")
		save_sign(remote,"remote")
	var controls = remote.live.controls
	var host_px := roundi(controls.HOST_FONT_SIZE*controls.unit)
	var long_name: String = controls.fit_host("MacMini-Development-Workstation",controls.host_label.size.x-1,host_px)
	assert(long_name.ends_with("…"))
	assert(controls.font.get_string_size(long_name,HORIZONTAL_ALIGNMENT_LEFT,-1,host_px).x < controls.host_label.size.x)
	if OS.get_cmdline_user_args().has("--rooms-screenshot"):
		var old_name: String = controls.host_label.text
		controls.host_label.text = long_name
		await tree.create_timer(.2).timeout
		save_sign(remote,"long")
		controls.host_label.text = old_name
	var initial_width: float = remote.live.controls.board.size.x
	remote.live.minimize(remote,true)
	remote.live.zoom(remote,-1)
	await tree.create_timer(.4).timeout
	assert(remote.live.controls.board.size.x == initial_width)
	var height: int = remote.overlay.logical_height
	rooms.close_room(id)
	await tree.create_timer(.25).timeout
	rooms.open_room(id)
	var restored = rooms.views[id]
	if not restored.live.projects.minimized or restored.overlay.logical_height != height or local.live.projects.minimized or local.overlay.logical_height == height:
		push_error("Room preference isolation failed")
		tree.quit(1)
		return
	rooms.open_room("t3code")
	var other = rooms.views.t3code
	if other.live.feed.source != "t3code" or other.live.feed.scope != "" or not other.live.feed.folders.is_empty():
		push_error("Unexpected room source")
		tree.quit(1)
		return
	await tree.create_timer(.3).timeout
	assert(not other.live.controls.host_label.visible and other.live.controls.logo != null)
	if OS.get_cmdline_user_args().has("--rooms-screenshot"):
		save_sign(other,"single")
	var saved := ConfigFile.new()
	if saved.load(rooms.path+"index.cfg") != OK or saved.get_value("classroom","open",[]) != ["orca",id,"t3code"]:
		push_error("Room list was not persisted")
		tree.quit(1)
		return
	panel.open(local.overlay)
	await tree.create_timer(.3).timeout
	list.actions["close/t3code"].pressed.emit()
	await tree.create_timer(.3).timeout
	assert(not rooms.views.has("t3code") and list.actions.has("open/t3code"))
	local.live.close_settings()
	rooms.close_room("orca")
	await tree.create_timer(.5).timeout
	if rooms.views.size() == 1 and restored.root.visible:
		print("PASS rooms: management, isolated native windows, live host routing, minimize, zoom, reopen, close first")
		tree.quit()
	else:
		tree.quit(1)


# Check only the opaque pixels of our signs. Never store desktop images.
func save_sign(view, name: String) -> void:
	var rect := Rect2i(view.live.controls.board)
	view.root.get_texture().get_image().get_region(rect).save_png("res://.godot/sign-"+name+".png")

func plaque_visible(view) -> bool:
	var win: Window = view.root
	var rect := Rect2i(view.live.controls.board)
	var area := Rect2i(win.position+rect.position,rect.size)
	var screen := DisplayServer.screen_get_image_rect(area)
	var expected := win.get_texture().get_image().get_region(rect)
	var n := 0
	var matches := 0
	for y in range(0,rect.size.y,2):
		for x in range(0,rect.size.x,2):
			var c := expected.get_pixel(x,y)
			if c.a < .99:
				continue
			n += 1
			var d := screen.get_pixel(x,y)-c
			if absf(d.r)+absf(d.g)+absf(d.b)<.15:
				matches += 1
	print("ROOMS visible plaque ",matches,"/",n)
	return n > rect.get_area()*.22 and matches >= n*.9
