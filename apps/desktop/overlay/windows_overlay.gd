extends RefCounted

var window: Window
var managed := false
var target_fps := 30
var monitor := -1
var left := false
var vertical := .5
var preferred := {}
var topology := []
const FOLLOW_DISPLAY := 0
const FPS_OPTIONS := [30,60,FOLLOW_DISPLAY]
var fps := 30
const Preview := preload("res://overlay/dock_preview.gd")
var preview: Preview
var next_preview_placement := 0
var preview_position: Vector2i
var drag_screen := -1
var original_monitor := -1
var last_pointer := Vector2i.ZERO
var dragging := false
var grip := Vector2i.ZERO
var initial_pointer := Vector2i.ZERO
var moved := false
var page_strip := false

var logical_height := 180
var last_area := Rect2i()
var last_dpi := 0
var previous := PackedVector2Array()
var next_layout := 0
var precise := false
var test_distance := -1
var reads := 0
var writes := 0
var layered := false
var check_surface := false
var surface_sum := -1
var point_mode := false
var async_hit := false
var can_async := true
var bubble: Node2D
var last_reveal := 0.
var cached := PackedByteArray()
var queued := 0
var generation := 0
var frame_id := 0
var cached_frame := -1
var ages: Array[int] = []
var delays: Array[int] = []
var completed := 0
var cache_hits := 0
var test_point := Vector2(-1,-1)
var columns := 1
var rows := 1
var reflow: Callable
var seat_height := 180
var row_step := 180
var project_view := false
var header := 0
var linux_wayland := false
var mouse_inside := false
var gnome_bridge := false
var desired_size := Vector2i.ZERO
var desired_position := Vector2i.ZERO
var wm_reapply_budget := 0

static func displays() -> Array:
	var result := []
	for i in DisplayServer.get_screen_count():
		result.append(Rect2i(DisplayServer.screen_get_position(i),DisplayServer.screen_get_size(i)))
	return result

static func match_screen(areas: Array, saved: Dictionary) -> int:
	var rect = saved.get("rect")
	if not rect is Rect2i:
		return -1
	if rect in areas:
		return areas.find(rect)
	var index := -1
	for i in areas.size():
		if areas[i].size == rect.size:
			if index >= 0:
				return -1
			index = i
	return index

func restore_dock(saved: Variant, override_monitor: bool) -> void:
	topology = displays()
	if saved is Dictionary:
		left = saved.get("left") == true
		var y = saved.get("vertical")
		if y is float and is_finite(y):
			vertical = clampf(y,0.,1.)
		if not override_monitor:
			preferred = saved
			monitor = match_screen(topology,preferred)

static func drop_position(areas: Array, pointer: Vector2i, fallback: int) -> int:
	for i in areas.size():
		if areas[i].has_point(pointer):
			return i
	return fallback

func drag_pointer() -> Vector2i:
	if DisplayServer.get_name() == "Wayland" and gnome_bridge:
		# Native Wayland has no global pointer. Query the shell only on press/release.
		var result := []
		if OS.execute("gdbus",["call","--session","--dest","org.aifirstpri.Desktop",
			"--object-path","/org/aifirstpri/Desktop","--method","org.aifirstpri.Desktop.GetPointer"],result) == 0 and not result.is_empty():
			var pair := str(result[0]).strip_edges().trim_prefix("(").trim_suffix(")").split(",")
			if pair.size() == 2:
				return Vector2i(int(pair[0]),int(pair[1]))
		return desired_position+Vector2i(window.get_mouse_position())
	return DisplayServer.mouse_get_position()

func set_fps(value: Variant) -> void:
	# Preserve the high-refresh preference from the earlier five-option build.
	if value is int and value in [90,120]:
		value = FOLLOW_DISPLAY
	fps = value if value is int and value in FPS_OPTIONS else 30
	apply_fps()

static func display_fps(hz: float) -> int:
	return roundi(hz) if is_finite(hz) and hz >= 1. else 60

func apply_fps() -> void:
	var target := fps
	if fps == FOLLOW_DISPLAY:
		var count := DisplayServer.get_screen_count()
		var screen := monitor if monitor >= 0 and monitor < count else DisplayServer.get_primary_screen()
		target = display_fps(DisplayServer.screen_get_refresh_rate(screen)) if count > 0 else 60
	elif dragging:
		target = maxi(60,target)
	target_fps = target
	if not managed and Engine.max_fps != target:
		Engine.max_fps = target

func begin_drag(point: Vector2) -> void:
	grip = Vector2i(point)
	initial_pointer = drag_pointer()
	last_pointer = initial_pointer
	topology = displays()
	original_monitor = monitor
	drag_screen = monitor if monitor >= 0 and monitor < topology.size() else DisplayServer.get_primary_screen()
	next_preview_placement = 0
	dragging = true
	moved = false
	apply_fps()

static func dock_origin(area: Rect2i, extent: Vector2i, on_left: bool, fraction: float) -> Vector2i:
	return Vector2i(area.position.x if on_left else area.end.x-extent.x,
		area.position.y+floori(maxi(0,area.size.y-extent.y)*fraction))

func drag_fraction(pointer: Vector2i) -> float:
	var travel := last_area.size.y-desired_size.y
	if travel <= 0:
		return .5
	var value := clampf(float(pointer.y-grip.y-last_area.position.y)/travel,0.,1.)
	return .5 if absf(value-.5)*travel <= 14.*ui_scale() else value

func drag_tick() -> void:
	# Wayland reports motion relative to the stationary window during the grab.
	var pointer := initial_pointer+Vector2i(window.get_mouse_position())-grip if DisplayServer.get_name() == "Wayland" else DisplayServer.mouse_get_position()
	move_drag(pointer)

func move_drag(pointer: Vector2i) -> void:
	if topology.is_empty() or drag_screen < 0 or drag_screen >= topology.size():
		return
	var wayland := DisplayServer.get_name() == "Wayland"
	if pointer == last_pointer and not (wayland and moved):
		return
	last_pointer = pointer
	if not moved:
		if pointer.distance_to(initial_pointer) < 6.*ui_scale():
			return
		moved = true
		if not preview:
			preview = Preview.new()
			preview.attach(window)
		preview.capture(window,left)
	var target := drop_position(topology,pointer,drag_screen)
	if target != drag_screen and target < DisplayServer.get_screen_count():
		# Only reflow on screen crossings, never on ordinary pointer motion.
		drag_screen = target
		monitor = target
		layout()
	var on_left: bool = pointer.x < topology[drag_screen].get_center().x
	var pos := dock_origin(last_area,desired_size,on_left,drag_fraction(pointer))
	preview.present(Rect2i(pos,desired_size),on_left,ui_scale())
	if wayland and gnome_bridge:
		# Coalesce shell requests, including the last movement before a pause.
		var now := Time.get_ticks_msec()
		if next_preview_placement == 0 or (pos != preview_position and now >= next_preview_placement):
			place_via_gnome(preview,pos,true,true)
			preview_position = pos
			next_preview_placement = now+100
	elif not wayland:
		window.position = pointer-grip

func end_drag(cancel: bool) -> bool:
	if preview:
		preview.clear()
	var pointer := initial_pointer if cancel else drag_pointer()
	var commit := not cancel and (moved or pointer.distance_to(initial_pointer) >= 6.*ui_scale())
	topology = displays()
	if commit and not topology.is_empty():
		monitor = drop_position(topology,pointer,DisplayServer.get_primary_screen())
		left = pointer.x < topology[monitor].get_center().x
		layout()
		vertical = drag_fraction(pointer)
		preferred = {"rect":topology[monitor],"left":left,"vertical":vertical}
	else:
		commit = false
		if monitor != original_monitor:
			monitor = original_monitor
			layout()
	dragging = false
	apply_fps()
	place()
	return commit

func header_size() -> int:
	return aligned((60. if page_strip else 40.)*ui_scale())

static func probe_gnome_bridge() -> bool:
	if OS.get_name() != "Linux" or DisplayServer.get_name() == "headless":
		return false
	var output := []
	var code := OS.execute("gdbus", [
		"call", "--session",
		"--dest", "org.aifirstpri.Desktop",
		"--object-path", "/org/aifirstpri/Desktop",
		"--method", "org.aifirstpri.Desktop.Ping"
	], output, true)
	return code == 0 and not output.is_empty() and str(output[0]).contains("ok")

static func place_via_gnome(win: Window, pos: Vector2i, above := true, sticky := false) -> void:
	OS.create_process("gdbus", [
		"call", "--session",
		"--dest", "org.aifirstpri.Desktop",
		"--object-path", "/org/aifirstpri/Desktop",
		"--method", "org.aifirstpri.Desktop.PlaceWindow",
		str(OS.get_process_id()), win.title, str(pos.x), str(pos.y),
		"true" if above else "false", "true" if sticky else "false"
	])

func ui_scale() -> float:
	return last_dpi/96. if last_dpi > 0 else 1.

func panel_scale(limit: float) -> float:
	return last_dpi/96. if OS.get_name() == "macOS" else clampf(last_dpi/96.,1.,limit)

func aligned(value: float) -> int:
	var step := DisplayServer.screen_get_max_scale() if OS.get_name() == "macOS" else 1.
	return roundi(roundf(value/step)*step)

func desk_width() -> int:
	return maxi(aligned(114.*ui_scale()) if project_view else 1,aligned(seat_height*136./180.))

func row_capacity() -> int:
	return 1+floori(maxi(0,last_area.size.y-header-seat_height)/float(row_step))

# Godot uses one backing scale across all macOS screens. Physical DPI
# would change the logical seat size on external and scaled displays.
func layout_dpi(screen: int) -> int:
	if OS.get_name() == "macOS":
		return roundi(96. * DisplayServer.screen_get_max_scale())
	if OS.get_name() == "Linux":
		if DisplayServer.get_name() == "Wayland":
			return roundi(96. * maxf(1., DisplayServer.screen_get_scale(screen)))
		var dpi := DisplayServer.screen_get_dpi(screen)
		return dpi if dpi > 0 else 96
	return DisplayServer.screen_get_dpi(screen)

func setup(root: Window, args: PackedStringArray) -> bool:
	if OS.get_name() not in ["Windows","macOS","Linux"]:
		push_error("This window requires Windows, macOS or Linux")
		return false
	window = root
	linux_wayland = OS.get_name() == "Linux" and (
		DisplayServer.get_name() == "Wayland" or
		not OS.get_environment("WAYLAND_DISPLAY").is_empty() or
		OS.get_environment("XDG_SESSION_TYPE") == "wayland")
	var synthetic_run := args.has("--orca-replay") or args.has("--demo-check") or args.has("--orca-integration")
	gnome_bridge = not synthetic_run and probe_gnome_bridge()
	if OS.get_name() == "Linux":
		window.mouse_entered.connect(func(): mouse_inside = true)
		window.mouse_exited.connect(func(): mouse_inside = false)
	layered = args.has("--layered")
	if layered:
		check_surface = args.has("--audit-dir")
		var status := GDExtensionManager.load_extension("res://.godot/native/layered.gdextension")
		if status not in [GDExtensionManager.LOAD_STATUS_OK,GDExtensionManager.LOAD_STATUS_ALREADY_LOADED] or not ClassDB.class_exists("M7Layered"):
			push_error("Build the Windows probe with build_layered.py first")
			return false
	can_async = RenderingServer.get_current_rendering_driver_name() != "d3d12"
	async_hit = args.has("--async-hit") and can_async
	point_mode = args.has("--async-hit") or args.has("--point-hit")
	if args.has("--profile-overlay") and args.has("--students"):
		var count := int(args[args.find("--students")+1])
		columns = mini(5,count)
		rows = ceili(float(count)/columns)
		if count > 1:
			logical_height = 120
	# Keep the project's 30 FPS cap independent of desktop presentation.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED,window.get_window_id())
	if args.has("--profile-overlay"):
		test_distance = 256 if args.has("--far") else 0
		if point_mode and test_distance == 0:
			test_point = Vector2(.5/columns,.32/rows)
	elif args.has("--audit-dir") or args.has("--always-precise"):
		test_distance = 0
	if args.has("--monitor"):
		monitor = int(args[args.find("--monitor")+1])
	var screens := DisplayServer.get_screen_count()
	if monitor < -1 or (screens > 0 and monitor >= screens):
		push_error("Invalid monitor index")
		return false
	window.borderless = true
	window.transparent = true
	window.transparent_bg = true
	window.always_on_top = true
	window.unfocusable = true
	window.min_size = Vector2i.ONE
	layout()
	return true

func zoom(direction: int) -> void:
	logical_height = clampi(logical_height+direction*30,90,320)
	layout()

func invalidate() -> void:
	generation += 1
	cached.clear()
	cached_frame = -1

func layout() -> void:
	if fps == FOLLOW_DISPLAY:
		apply_fps()
	invalidate()
	var screens := DisplayServer.get_screen_count()
	if screens <= 0:
		last_area = Rect2i(0,0,1920,1080)
		last_dpi = 96
	else:
		var screen := monitor
		if screen < 0 or screen >= screens:
			screen = DisplayServer.get_primary_screen()
		last_area = DisplayServer.screen_get_usable_rect(screen)
		if last_area.size.x <= 0 or last_area.size.y <= 0:
			last_area = Rect2i(DisplayServer.screen_get_position(screen),DisplayServer.screen_get_size(screen))
		if last_area.size.x <= 0 or last_area.size.y <= 0:
			last_area = Rect2i(0,0,1920,1080)
		last_dpi = layout_dpi(screen)
	var scale := ui_scale()
	seat_height = clampi(roundi(logical_height*scale),1,maxi(1,last_area.size.y))
	if project_view:
		# Even at maximum zoom, leave space for one additional project member.
		seat_height = mini(seat_height,maxi(1,floori(floori(last_area.size.x*.5)*180./136.)))
		seat_height = mini(seat_height,maxi(1,floori(last_area.size.y/1.16)))
		header = header_size()
		seat_height = mini(seat_height,maxi(1,last_area.size.y-header))
	# Match the visible head-to-shoe overlap in the Flutter classroom,
	# accounting for transparent padding in the 3D viewport.
	row_step = maxi(1,aligned(seat_height*.72)) if reflow.is_valid() else seat_height
	if project_view:
		# At small zoom, keep the next student's hair below the fixed-height sign.
		var board_height := preload("res://render/desk_sign.gd").HEIGHT*scale
		row_step = maxi(row_step,aligned(seat_height*.62+board_height))
	if reflow.is_valid():
		reflow.call()
	else:
		place()

func place() -> void:
	invalidate()
	var height := mini(seat_height,floori(last_area.size.y/float(rows)))
	var total := height*rows
	if reflow.is_valid():
		height = seat_height
		total = header+height+(rows-1)*row_step
	var width := desk_width() if reflow.is_valid() else aligned(height*136./180.)
	desired_size = Vector2i(width*columns,total)
	window.size = desired_size
	if dragging:
		return
	desired_position = dock_origin(last_area,desired_size,left,vertical)
	window.position = desired_position
	wm_reapply_budget = 6 if OS.get_name() == "Linux" else 0
	if gnome_bridge:
		place_via_gnome(window,desired_position,true,true)
	next_layout = Time.get_ticks_msec()+750
	print("OVERLAY screen=",window.current_screen," dpi=",last_dpi," area=",last_area," size=",window.size)

func local_pointer() -> Vector2i:
	# Tests substitute a local pointer without moving the system cursor.
	var scale := maxf(last_dpi/96.,1.)
	if test_point.x >= 0.:
		return Vector2i((test_point*Vector2(window.size)).round())
	if test_distance >= 0:
		return Vector2i(-roundi(test_distance*scale),0)
	if linux_wayland:
		if not mouse_inside:
			return Vector2i(-10000,-10000)
		return Vector2i(window.get_mouse_position().round())
	return DisplayServer.mouse_get_position()-window.position

func receive(data: PackedByteArray, token: int, size: Vector2i, source: int, start: int) -> void:
	queued -= 1
	if generation != token or size != window.size or source <= cached_frame:
		return
	if data.size() != size.x*size.y*4:
		push_error("Unexpected viewport byte size")
		async_hit = false
		return
	cached = data
	cached_frame = source
	completed += 1
	if measuring:
		delays.append(Time.get_ticks_usec()-start)

func request_pixels() -> void:
	if queued >= 5:
		return
	var rd := RenderingServer.get_rendering_device()
	var tex := RenderingServer.texture_get_rd_texture(window.get_texture().get_rid())
	if not tex.is_valid() or rd == null:
		async_hit = false
		return
	var fmt := rd.texture_get_format(tex)
	if fmt.width != window.size.x or fmt.height != window.size.y:
		return
	if fmt.format not in [RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM,RenderingDevice.DATA_FORMAT_R8G8B8A8_SRGB,RenderingDevice.DATA_FORMAT_B8G8R8A8_UNORM,RenderingDevice.DATA_FORMAT_B8G8R8A8_SRGB]:
		print("Unsupported format ",fmt.format)
		async_hit = false
		return
	var callback := receive.bind(generation,window.size,frame_id,Time.get_ticks_usec())
	if rd.texture_get_data_async(tex,0,callback) != OK:
		async_hit = false
		return
	queued += 1
	reads += 1

func update_region() -> void:
	frame_id += 1
	if dragging:
		window.mouse_passthrough = false
		if not layered:
			return
	if not dragging and wm_reapply_budget > 0 and desired_size.x > 0 and desired_size.y > 0:
		if window.size != desired_size or (DisplayServer.get_name() != "Wayland" and window.position != desired_position):
			window.size = desired_size
			if DisplayServer.get_name() != "Wayland":
				window.position = desired_position
			if gnome_bridge:
				place_via_gnome(window,desired_position,true,true)
			wm_reapply_budget -= 1
	if not dragging and Time.get_ticks_msec() >= next_layout:
		if fps == FOLLOW_DISPLAY:
			apply_fps()
		var current := displays()
		if project_view and current != topology and not current.is_empty():
			topology = current
			monitor = match_screen(topology,preferred)
			layout()
		var screens := DisplayServer.get_screen_count()
		if screens > 0:
			var screen := monitor
			if screen < 0 or screen >= screens:
				screen = DisplayServer.get_primary_screen()
			var usable := DisplayServer.screen_get_usable_rect(screen)
			if usable.size.x > 0 and usable.size.y > 0 and (usable != last_area or layout_dpi(screen) != last_dpi):
				layout()
		next_layout = Time.get_ticks_msec()+750
	if layered:
		var frame := window.get_texture().get_image()
		if frame == null or frame.get_size() != window.size:
			return
		reads += 1
		if measuring:
			read_end = Time.get_ticks_usec()
		frame.convert(Image.FORMAT_RGBA8)
		var pixels := frame.get_data()
		if measuring:
			scan_end = Time.get_ticks_usec()
		var handle := DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,window.get_window_id())
		var code: int = ClassDB.class_call_static("M7Layered","present",handle,window.size.x,window.size.y,pixels,int(check_surface))
		surface_sum = -1-code
		if code > 0:
			push_error("UpdateLayeredWindow failed: %d" % code)
			window.get_tree().quit(1)
		writes += 1
		return
	var pointer := local_pointer()
	var margin := 0 if point_mode else roundi((144 if precise else 96)*maxf(last_dpi/96.,1.))
	var synthetic := test_point.x >= 0. or test_distance >= 0
	var persistent_polygon := linux_wayland and not point_mode and not synthetic
	if not persistent_polygon and not Rect2i(Vector2i.ZERO,window.size).grow(margin).has_point(pointer):
		if precise or not window.mouse_passthrough:
			invalidate()
			window.mouse_passthrough = true
			if not previous.is_empty():
				window.mouse_passthrough_polygon = PackedVector2Array()
			previous.clear()
			precise = false
		return
	if point_mode and async_hit:
		# The cursor can move over the cached image, but a popping bubble
		# changes coverage at the same coordinate. Discard pre-change frames.
		var reveal: float = bubble.reveal if bubble.visible else 0.
		if reveal != last_reveal:
			invalidate()
			last_reveal = reveal
		request_pixels()
		if async_hit and not cached.is_empty() and frame_id-cached_frame <= 6:
			cache_hits += 1
			if measuring:
				read_end = Time.get_ticks_usec()
				ages.append(frame_id-cached_frame)
			var alpha := cached[4*(pointer.y*window.size.x+pointer.x)+3]
			apply_hit(alpha < 32)
			return
	reads += 1
	var image := window.get_texture().get_image()
	if measuring:
		read_end = Time.get_ticks_usec()
	if image == null or image.get_size() != window.size:
		return
	if point_mode:
		# Reading the viewport still synchronizes with the GPU. Only the
		# current pointer sample is examined, without clipping the window.
		apply_hit(image.get_pixelv(pointer).a8 < 32)
		return
	# Godot 4.5 stores BitMap rows contiguously, least significant bit first.
	# Skip eight identical pixels at once, including across unaligned rows.
	var mask := BitMap.new()
	mask.create_from_image_alpha(image,31.5/255.)
	var bits: PackedByteArray = mask.get("data")["data"]
	var path := PackedVector2Array()
	var width := image.get_width()
	# Closed rectangles with retraced connectors preserve holes and islands.
	for y in image.get_height():
		var x := 0
		var row := y*width
		while x < width:
			while x < width:
				var i := row+x
				var byte := bits[i>>3]
				if byte == 0:
					x += 8-(i&7)
				elif byte & (1<<(i&7)):
					break
				else:
					x += 1
			var left := x
			while x < width:
				var i := row+x
				var byte := bits[i>>3]
				if byte == 255:
					x = mini(width,x+8-(i&7))
				elif byte & (1<<(i&7)):
					x += 1
				else:
					break
			if x > left:
				path.append(Vector2(0,y))
				path.append(Vector2(left,y))
				path.append(Vector2(x,y))
				path.append(Vector2(x,y+1))
				path.append(Vector2(left,y+1))
				path.append(Vector2(left,y))
				path.append(Vector2(0,y))
	if measuring:
		scan_end = Time.get_ticks_usec()
	if path == previous and precise:
		return
	# Benchmark only. Never delay silhouette updates in the interactive preview.
	if alternate_submit and timings.size()%2 == 1:
		return
	if path != previous:
		window.mouse_passthrough_polygon = path
		writes += 1
	if not precise or path.is_empty() != previous.is_empty():
		window.mouse_passthrough = path.is_empty()
	precise = true
	previous = path

func apply_hit(passthrough: bool) -> void:
	if measuring:
		scan_end = Time.get_ticks_usec()
	if window.mouse_passthrough != passthrough:
		window.mouse_passthrough = passthrough
		writes += 1
	precise = true

func audit(study, folder: String) -> void:
	var handle := DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,window.get_window_id())
	for screen in DisplayServer.get_screen_count():
		monitor = screen
		var probes := [Vector2(.03,.04),Vector2(.5,.32),Vector2(.5,.62),
			Vector2(.25,.8),Vector2(.31,.79),Vector2(.194,.13),Vector2(.194,.13)]
		probes.append_array(probes.duplicate())
		probes.append_array([Vector2(.5,.32),Vector2(1.5,.32),Vector2(.5,.32)])
		for i in (4 if layered else 8+probes.size()):
			async_hit = i >= 15 and can_async
			var hits_before := cache_hits
			var done_before := completed
			point_mode = i >= 8
			test_point = probes[i-8] if point_mode else Vector2(-1,-1)
			test_distance = [0,0,0,0,256,120,80,120][i] if not point_mode else -1
			if i == 8:
				window.mouse_passthrough_polygon = PackedVector2Array()
				previous.clear()
			var before := reads
			logical_height = 90 if i in [0,22,23,24] else 180
			if i <= 15 or i == 22:
				layout()
			study.raised_mode = study.Mode.DONE
			study.blend = 1. if i in [2,13,20] else 0.
			study.pose(.6)
			var states := []
			for frame in 8:
				await RenderingServer.frame_post_draw
				states.append(not window.mouse_passthrough)
			var name := folder.path_join("%d-%d"%[screen,i])
			var image := window.get_texture().get_image()
			image.save_png(name+".png")
			image.convert(Image.FORMAT_RGBA8)
			var raw := FileAccess.open(name+".rgba",FileAccess.WRITE)
			raw.store_buffer(image.get_data())
			raw.close()
			var record := {"can_async":can_async,"surface":surface_sum,"layered":layered,"states":states,"cached":cache_hits-hits_before,
				"callbacks":completed-done_before,"hwnd":handle,"size":[window.size.x,window.size.y],
				"position":[window.position.x,window.position.y],"dpi":last_dpi,
				"transparent":window.transparent,"lod":study.current_lod,
				"pointer":[local_pointer().x,local_pointer().y],"precise":precise,"passthrough":window.mouse_passthrough,"reads":reads-before,
				"points":previous.size(),"screens":DisplayServer.get_screen_count()}
			var file := FileAccess.open(name+".tmp",FileAccess.WRITE)
			file.store_string(JSON.stringify(record))
			file.close()
			DirAccess.rename_absolute(name+".tmp",name+".json")
			var timeout := Time.get_ticks_msec()+10000
			while not FileAccess.file_exists(name+".ack"):
				if Time.get_ticks_msec()>timeout:
					study.quit(1)
					return
				await RenderingServer.frame_post_draw
	study.quit()

var trace: RefCounted
var motion: Array[int] = []
var timings: Array[int] = []
var readback: Array[int] = []
var scan: Array[int] = []
var submit: Array[int] = []
var measuring := false
var alternate_submit := false
var read_end := 0
var scan_end := 0

func measure_region() -> void:
	var start := Time.get_ticks_usec()
	if trace:
		trace.post = start
	read_end = 0
	scan_end = 0
	update_region()
	var end := Time.get_ticks_usec()
	if trace:
		trace.done = end
	if measuring:
		timings.append(end-start)
	if measuring and scan_end > 0:
		readback.append(read_end-start)
		scan.append(scan_end-read_end)
		submit.append(end-scan_end)

func report(label: String, samples: Array[int]) -> void:
	samples.sort()
	var n := samples.size()
	if n > 0:
		print("%s samples=%d median_us=%d p95_us=%d" % [
			label,n,samples[n>>1],samples[floori(n*.95)]])

func profile(study) -> void:
	var options := OS.get_cmdline_user_args()
	if options.has("--trace"):
		trace = preload("res://overlay/frame_trace.gd").new()
		await trace.run(study,options[options.find("--trace")+1])
		return
	var warmup := Time.get_ticks_msec()+3000
	while Time.get_ticks_msec() < warmup:
		await RenderingServer.frame_post_draw
	var args := OS.get_cmdline_user_args()
	if args.has("--profile-save"):
		var capture := window.get_texture().get_image()
		assert(capture.save_png(args[args.find("--profile-save")+1]) == OK)
	print("STUDENTS ",study.classmates.size() if not study.classmates.is_empty() else 1," lod=",study.current_lod)
	motion.clear()
	reads = 0
	writes = 0
	measuring = true
	alternate_submit = OS.get_cmdline_user_args().has("--alternate-submit")
	var start := Time.get_ticks_usec()
	print("PROFILE_PID ",OS.get_process_id())
	while Time.get_ticks_usec()-start < 18000000:
		await RenderingServer.frame_post_draw
	var seconds := (Time.get_ticks_usec()-start)/1e6
	report("MOTION",motion)
	report("REQUEST" if async_hit else "READBACK",readback)
	report("CALLBACK",delays)
	if ages.size():
		ages.sort()
		print("ASYNC samples=",ages.size()," median_frames=",ages[ages.size()>>1]," p95_frames=",ages[floori(ages.size()*.95)])
	report("SCAN",scan)
	report("SUBMIT",submit)
	report("REGION",timings)
	print("FPS %.2f reads=%d writes=%d" % [timings.size()/seconds,reads,writes])
	study.quit()
