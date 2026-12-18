extends "duo.gd"

var frames := PackedInt64Array()
var mode := OS.get_environment("M7_MODE")
var count := int(OS.get_environment("M7_COUNT"))
var epoch := 0
var last_step := -1
const DELAYS := [210,180,250,170,200,430]

func run() -> void:
	Engine.max_fps = 10 if mode == "sleep" else 30
	if mode == "sleep":
		Engine.physics_ticks_per_second = 10
		OS.low_processor_usage_mode_sleep_usec = 100000
	OS.low_processor_usage_mode = mode not in ["write", "freeze"]
	root.transparent_bg = true
	root.mouse_passthrough = true
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 6
	camera.position = Vector3(0,0.83,5)
	root.add_child(camera)
	var model := F.new().build()
	for i in count:
		var seat := model.duplicate() as Node3D
		spawn(seat, i%2 == 0)
		play(seat, "working")
		seat.position = Vector3((i%5-2)*2,1.5-3*floori(i/5.0),0)
		if mode != "write":
			player(seat).pause()
	model.free()
	epoch = Time.get_ticks_usec()
	RenderingServer.frame_post_draw.connect(record)
	await create_timer(2).timeout
	frames.clear()
	print("READY ",root.size.x," ",root.size.y)
	await create_timer(6).timeout
	print("END")
	print("FRAMES ",",".join(Array(frames).map(func(t): return str(t))))
	await create_timer(0.2).timeout
	quit()

func record() -> void:
	frames.append(Time.get_ticks_usec())

func _process(_dt: float) -> bool:
	if mode == "step" and epoch > 0:
		var ms := int((Time.get_ticks_usec()-epoch)/1000.0)%1440
		var step := 0
		while ms >= DELAYS[step]:
			ms -= DELAYS[step]
			step += 1
		if last_step != step:
			last_step = step
			for seat in seats:
				player(seat).seek([1.75,0.0,0.25,0.0,0.25,0.0][step],true)
	return false
