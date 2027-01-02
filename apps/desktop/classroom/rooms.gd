extends RefCounted

# The primary viewport owns application lifetime only. Each classroom has
# a native window, its own World3D and a single, immutable source binding.
const View := preload("res://classroom/study_view.gd")
const Ui := preload("res://classroom/language.gd")
const Legacy := "user://orca-appearance.cfg"
var root: Window
var views := {}
var primary_key := ""
var models := {}
var catalog: Array = JSON.parse_string(FileAccess.get_file_as_string("res://sources/catalog.json"))
var hosts := {}
var revision := 0
var path := "user://classrooms/"
var settings := ConfigFile.new()
var updates := preload("res://classroom/updates.gd").new()
var elapsed := {}
var discovery := preload("res://classroom/session_feed.gd").new()
var discovery_end := 0
var discovering := false
var notice := ""
var smoke

static func enabled(args: PackedStringArray) -> bool:
	for flag in ["--orca-check","--orca-integration","--orca-replay","--classroom-demo","--profile-overlay","--audit-dir","--check","--layered"]:
		if args.has(flag):
			return false
	return args.has("--projects") and args.has("--orca-node") and args.has("--overlay")

func valid(key: String) -> bool:
	if key.begins_with("orca-"):
		var digest := key.substr(5)
		return digest.length() == 64 and digest.is_valid_hex_number(false) and digest[0] not in ["-","+"] and digest == digest.to_lower()
	return catalog.any(func(spec): return spec.id == key)

func save_preference(key: String, value: Variant) -> bool:
	settings.set_value("classroom",key,value)
	return settings.save(path+"index.cfg") == OK

func persist() -> void:
	if not save_preference("open",views.keys()):
		notice = Ui.text("无法保存教室设置")
	revision += 1

func start(main: Window, args: PackedStringArray) -> void:
	root = main
	root.borderless = true
	root.transparent = true
	root.transparent_bg = true
	root.unfocusable = true
	if OS.get_name() != "Windows":
		root.mouse_passthrough = true
		root.size = Vector2i.ONE
	root.title = "AI First Pri"
	if args.has("--rooms-test"):
		path = "user://test-rooms-"+str(OS.get_process_id())+"/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	var index := path+"index.cfg"
	if settings.load(index) != OK:
		var old := ConfigFile.new()
		if not args.has("--rooms-test") and old.load(Legacy) == OK:
			var previous = old.get_value("classroom","source","orca")
			if previous is String and valid(previous):
				settings.set_value("classroom","open",[previous])
				if not FileAccess.file_exists(path+previous+".cfg"):
					old.save(path+previous+".cfg")
			if old.has_section_key("t3code","folders"):
				settings.set_value("t3code","folders",old.get_value("t3code","folders"))
			for key in old.get_section_keys("classroom") if old.has_section("classroom") else []:
				if key.begins_with("update_") or key in ["language","privacy","hover_excerpts"]:
					settings.set_value("classroom",key,old.get_value("classroom",key))
	Ui.locale = Ui.resolve(settings.get_value("classroom","language",""),OS.get_locale_language())
	discovery.node_path = args[args.find("--orca-node")+1]
	discovery.scope = "local"
	if not args.has("--rooms-test"):
		updates.setup(self,discovery.node_path)
	var active = settings.get_value("classroom","open",[])
	if active is Array:
		for key in active:
			if key is String and valid(key):
				open_room(key,false)
	if views.is_empty():
		open_room("orca",false)
	persist()
	if args.has("--rooms-test"):
		smoke = load("res://tests/rooms.gd").new()
		smoke.run(self)

func title(key: String, private := false) -> String:
	if key == "orca":
		return "Orca · "+Ui.text("本机")
	if key.begins_with("orca-"):
		var name := str(hosts.get(key.substr(5),""))
		return Ui.text("远端")+" "+key.substr(5,4) if private or name.is_empty() else name
	for spec in catalog:
		if spec.id == key:
			return spec.label
	return ""

func host_keys(source: String) -> Array:
	var result := [source]
	for id in hosts:
		result.append(source+"-"+id)
	for key in views:
		if key not in result and key.begins_with(source+"-"):
			result.append(key)
	return result

# Settings can inspect dependencies and edit folders without starting a room
# or reading any session data from a closed source.
var inspectors := {}

func source_feed(id: String):
	if views.has(id):
		return views[id].live.feed
	if not inspectors.has(id):
		var probe := preload("res://classroom/session_feed.gd").new()
		probe.node_path = discovery.node_path
		probe.source = id
		inspectors[id] = probe
		var cfg := ConfigFile.new()
		if cfg.load(path+id+".cfg") != OK:
			cfg = settings
		var folders = cfg.get_value(id,"folders",[])
		if folders is Array:
			probe.folders = folders.filter(func(f): return f is String and f.is_absolute_path())
		inspect_source(id)
	return inspectors[id]

func inspect_source(id: String) -> void:
	if views.has(id):
		views[id].live.feed.recheck()
		return
	var probe = inspectors[id]
	if not probe.worker.is_started():
		var job := JSON.stringify({"source":id,"inspectOnly":true})
		probe.checking = probe.worker.start(probe.request.bind(probe.generation,job)) == OK

func save_folders(id: String, folders: Array) -> bool:
	if views.has(id):
		var view = views[id]
		view.live.change_source(view,id,folders)
		return true
	var cfg := ConfigFile.new()
	var file := path+id+".cfg"
	if FileAccess.file_exists(file) and cfg.load(file) != OK:
		return false
	cfg.set_value(id,"folders",folders)
	if cfg.save(file) != OK:
		return false
	source_feed(id).folders = folders
	revision += 1
	return true

func open_room(key: String, save := true) -> void:
	if not valid(key) or views.has(key):
		return
	# On Windows use the main presentation surface for the first classroom.
	if inspectors.has(key):
		inspectors[key].shutdown()
		inspectors.erase(key)
	var win := root
	if OS.get_name() == "Windows" and primary_key.is_empty():
		primary_key = key
		root.mouse_passthrough = false
		root.size = Vector2i(136,180)
	else:
		win = Window.new()
		win.visible = false
		win.force_native = true
		win.own_world_3d = true
		win.borderless = true
		win.transparent = true
		win.transparent_bg = true
		win.always_on_top = true
		win.unfocusable = true
		win.initial_position = Window.WINDOW_INITIAL_POSITION_ABSOLUTE
		win.size = Vector2i(136,180)
		root.add_child(win)
		win.close_requested.connect(close_room.bind(key),CONNECT_DEFERRED)
		win.show()
	var view := View.new()
	view.root = win
	view.manager = self
	view.room_key = key
	view.room_path = path+key+".cfg"
	views[key] = view
	elapsed[key] = 0.
	view.start()
	if win != root and OS.get_name() == "Windows":
		# Godot can present an empty DirectComposition surface when the
		# first mouse passthrough transition follows native window creation.
		# Recreate after layout with the initial hit policy already applied.
		win.hide()
		win.mouse_passthrough = true
		win.show()
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED,win.get_window_id())
	win.title = "AI First Pri · "+title(key,true)
	if save:
		persist()

func available_dock(key: String) -> Dictionary:
	var best := {}
	var distance := -1.
	for y in [.5,.02,.98,.25,.75]:
		for left in [false,true]:
			var separation := 2.
			for other in views:
				if other == key:
					continue
				var other_overlay = views[other].overlay
				if other_overlay.left == left:
					separation = minf(separation,absf(other_overlay.vertical-y))
			if separation > distance:
				best = {"left":left,"vertical":y}
				distance = separation
	return best

func configure(view, live) -> void:
	var key: String = view.room_key
	var cfg: ConfigFile = live.projects.settings
	var source: String = "orca" if key.begins_with("orca-") else key
	if not cfg.has_section_key("classroom","source"):
		cfg.set_value("classroom","dock",available_dock(key))
		if source == "t3code" and not cfg.has_section_key("t3code","folders") and settings.has_section_key("t3code","folders"):
			cfg.set_value("t3code","folders",settings.get_value("t3code","folders"))
		cfg.set_value("classroom","privacy",settings.get_value("classroom","privacy",false))
		cfg.set_value("classroom","hover_excerpts",settings.get_value("classroom","hover_excerpts",true))
	cfg.set_value("classroom","source",source)
	if cfg.save(view.room_path) != OK:
		notice = Ui.text("无法保存教室设置")
	if source == "orca":
		live.feed.scope = "local" if key == "orca" else key.substr(5)
	live.controls.updates = updates
	live.controls.rooms = self
	live.controls.room_key = key

func close_room(key: String) -> void:
	if not views.has(key):
		return
	if views.size() == 1:
		root.get_tree().quit()
		return
	var view = views[key]
	views.erase(key)
	elapsed.erase(key)
	view.shutdown()
	if key == primary_key:
		primary_key = ""
		if root.window_input.is_connected(view.handle):
			root.window_input.disconnect(view.handle)
		for child in root.get_children():
			if not views.values().any(func(other): return other.root == child):
				child.queue_free()
		root.mouse_passthrough = true
		root.size = Vector2i.ONE
	else:
		view.root.hide()
		view.root.queue_free()
	persist()

func discover() -> void:
	discovering = true
	discovery_end = Time.get_ticks_msec()+26000
	discovery.recheck()
	notice = Ui.text("正在查找主机…")
	revision += 1

func tick(dt: float) -> void:
	var now := Time.get_ticks_msec()
	for probe in inspectors.values():
		if probe.worker.is_started() and not probe.worker.is_alive():
			var reply: Dictionary = probe.worker.wait_to_finish()
			probe.installation = reply.get("installation",{"issue":"unknown"})
			probe.checking = false
			revision += 1
	if discovering:
		var result := discovery.poll(now,[],false)
		if not result.is_empty() or now > discovery_end:
			discovering = false
			if result.has("seats"):
				hosts = discovery.hosts
				notice = Ui.text("未发现已配对主机") if hosts.is_empty() else ""
			else:
				notice = discovery.offline_text()
			revision += 1
	if updates.tick(self,now):
		root.get_tree().quit()
		return
	var cap := 1
	for key in views:
		var view = views[key]
		var fps: int = view.overlay.target_fps
		cap = maxi(cap,fps)
		elapsed[key] += dt
		if elapsed[key] >= .95/fps:
			view.advance_view(elapsed[key])
			elapsed[key] = 0.
		var feed = view.live.feed
		if (key == "orca" or (key.begins_with("orca-") and not views.has("orca"))) and not discovering and view.live.online and not feed.stale and hosts != feed.hosts:
			hosts = feed.hosts
			revision += 1
	if Engine.max_fps != cap:
		Engine.max_fps = cap

func shutdown() -> void:
	for probe in inspectors.values():
		probe.shutdown()
	discovery.shutdown()
	updates.shutdown()
	for view in views.values():
		view.shutdown()
	views.clear()
	models.clear()
