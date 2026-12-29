extends SceneTree

func _initialize() -> void:
	var projects := preload("res://classroom/project_rows.gd").new()
	var updates := preload("res://classroom/updates.gd").new()
	updates.available = true
	updates.executable = OS.get_cmdline_user_args()[0]
	updates.current = "0.6.0"
	updates.auto_check = false
	# Missing offline receipt must be reaped and must never start an installer.
	updates.version = "0.7.0"
	var online := OS.get_cmdline_user_args().has("--network")
	updates.start("check" if online else "resume")
	var limit := Time.get_ticks_msec()+30000
	while not updates.process.is_empty() and Time.get_ticks_msec()<limit:
		if updates.tick(projects,Time.get_ticks_msec()):
			quit(1)
			return
		OS.delay_msec(16)
	var ok := updates.process.is_empty() and updates.state == ("manual" if online else "idle")
	print("Update process: ",updates.state," ",updates.version)
	updates.shutdown()
	quit(0 if ok else 1)
