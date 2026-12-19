extends RefCounted

var window: Window
var monitor := -1
var logical_height := 180
var last_area := Rect2i()
var last_dpi := 0
var previous := PackedVector2Array()
var next_layout := 0

func setup(root: Window, args: PackedStringArray) -> bool:
	if OS.get_name() != "Windows":
		push_error("This window probe requires Windows")
		return false
	window = root
	if args.has("--monitor"):
		monitor = int(args[args.find("--monitor")+1])
	if monitor < -1 or monitor >= DisplayServer.get_screen_count():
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

func layout() -> void:
	var screen := monitor
	if screen < 0 or screen >= DisplayServer.get_screen_count():
		screen = DisplayServer.get_primary_screen()
	last_area = DisplayServer.screen_get_usable_rect(screen)
	last_dpi = DisplayServer.screen_get_dpi(screen)
	var scale := last_dpi/96. if last_dpi > 0 else 1.
	var height := mini(roundi(logical_height*scale),last_area.size.y)
	window.size = Vector2i(roundi(height*136./180.),height)
	window.position = Vector2i(last_area.end.x-window.size.x,
		last_area.position.y+floori((last_area.size.y-window.size.y)*.5))
	previous.clear()
	next_layout = Time.get_ticks_msec()+750
	print("OVERLAY screen=",screen," dpi=",last_dpi," area=",last_area," size=",window.size)

func update_region() -> void:
	if Time.get_ticks_msec() >= next_layout:
		var screen := monitor
		if screen < 0 or screen >= DisplayServer.get_screen_count():
			screen = DisplayServer.get_primary_screen()
		if DisplayServer.screen_get_usable_rect(screen) != last_area or DisplayServer.screen_get_dpi(screen) != last_dpi:
			layout()
		next_layout = Time.get_ticks_msec()+750
	var image := window.get_texture().get_image()
	if measuring:
		read_end = Time.get_ticks_usec()
	if image == null or image.get_size() != window.size:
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
	if path.is_empty() or path == previous:
		return
	# Benchmark only. Never delay silhouette updates in the interactive preview.
	if alternate_submit and timings.size()%2 == 1:
		return
	window.mouse_passthrough_polygon = path
	previous = path

func audit(study, folder: String) -> void:
	var handle := DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE)
	for screen in DisplayServer.get_screen_count():
		monitor = screen
		for i in 4:
			logical_height = [90,180,180,180][i]
			layout()
			study.raised_mode = study.Mode.DONE
			study.blend = 1. if i == 2 else 0.
			study.pose(.6)
			for frame in 6:
				await RenderingServer.frame_post_draw
			var name := folder.path_join("%d-%d"%[screen,i])
			var image := window.get_texture().get_image()
			image.save_png(name+".png")
			image.convert(Image.FORMAT_RGBA8)
			var raw := FileAccess.open(name+".rgba",FileAccess.WRITE)
			raw.store_buffer(image.get_data())
			raw.close()
			var record := {"hwnd":handle,"size":[window.size.x,window.size.y],
				"position":[window.position.x,window.position.y],"dpi":last_dpi,
				"transparent":window.transparent,"lod":study.current_lod,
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
	read_end = 0
	scan_end = 0
	update_region()
	var end := Time.get_ticks_usec()
	if measuring and scan_end > 0:
		readback.append(read_end-start)
		scan.append(scan_end-read_end)
		submit.append(end-scan_end)
		timings.append(end-start)

func report(label: String, samples: Array[int]) -> void:
	samples.sort()
	var n := samples.size()
	if n > 0:
		print("%s samples=%d median_us=%d p95_us=%d" % [
			label,n,samples[n>>1],samples[floori(n*.95)]])

func profile(study) -> void:
	var warmup := Time.get_ticks_msec()+3000
	while Time.get_ticks_msec() < warmup:
		await RenderingServer.frame_post_draw
	motion.clear()
	measuring = true
	alternate_submit = OS.get_cmdline_user_args().has("--alternate-submit")
	var start := Time.get_ticks_usec()
	print("PROFILE_PID ",OS.get_process_id())
	while Time.get_ticks_usec()-start < 18000000:
		await RenderingServer.frame_post_draw
	var seconds := (Time.get_ticks_usec()-start)/1e6
	report("MOTION",motion)
	report("READBACK",readback)
	report("SCAN",scan)
	report("SUBMIT",submit)
	report("REGION",timings)
	print("FPS %.2f" % (timings.size()/seconds))
	study.quit()
