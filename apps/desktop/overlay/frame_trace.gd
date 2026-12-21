extends RefCounted

var begin := 0
var pre := 0
var post := 0
var done := 0
var vp: RID
var active := false
var rows := []

func process_start() -> void:
	var now := Time.get_ticks_usec()
	if active and done >= post and post >= pre and pre >= begin and begin > 0:
		rows.append([now-begin,pre-begin,post-pre,done-post,now-done,
			roundi(RenderingServer.viewport_get_measured_render_time_cpu(vp)*1000.),
			roundi(RenderingServer.viewport_get_measured_render_time_gpu(vp)*1000.)])
	begin = now

func before_draw() -> void:
	pre = Time.get_ticks_usec()

func run(study, path: String) -> void:
	vp = study.root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp,true)
	RenderingServer.frame_pre_draw.connect(before_draw)
	study.process_frame.connect(process_start)
	var file := FileAccess.open(path,FileAccess.WRITE)
	if not file:
		study.quit(1)
		return
	file.store_line("round,cap,frame_us,process_to_predraw_us,draw_us,region_us,after_region_us,viewport_cpu_us,viewport_gpu_us")
	var args := OS.get_cmdline_user_args()
	var fixed := args.has("--trace-seconds")
	var seconds := int(args[args.find("--trace-seconds")+1]) if fixed else 4
	var limits := [30] if fixed else [30,60,0,30]
	for index in limits.size():
		var cap: int = limits[index]
		Engine.max_fps = cap
		var until := Time.get_ticks_usec()+1500000
		while Time.get_ticks_usec() < until:
			await RenderingServer.frame_post_draw
		rows.clear()
		await study.process_frame
		active = true
		var start := begin
		var cycle := args.has("--cycle")
		while begin-start < seconds*1000000:
			if cycle:
				var phase := floori((begin-start)/2000000.)%3
				study.overlay.test_distance = 256
				study.overlay.test_point = [Vector2(-1,-1),Vector2(.5/study.overlay.columns,.32/study.overlay.rows),Vector2(.01,.01)][phase]
			await RenderingServer.frame_post_draw
		active = false
		var duration := begin-start
		print("TRACE ",index," cap=",cap," fps=",snappedf(rows.size()*1e6/duration,.01)," vsync=",DisplayServer.window_get_vsync_mode())
		for row in rows:
			file.store_line("%d,%d,%d,%d,%d,%d,%d,%d,%d"%([index,cap]+row))
		file.flush()
	file.close()
	print("TRACE reads=",study.overlay.reads," cached=",study.overlay.cache_hits," switches=",study.overlay.writes)
	study.quit()
