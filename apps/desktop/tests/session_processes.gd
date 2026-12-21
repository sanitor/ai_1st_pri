extends SceneTree

# Inspect the live parent. Exiting Godot first would hide unreaped children.
func _initialize() -> void:
	var feed := preload("res://classroom/session_feed.gd").new()
	feed.node_path = OS.get_cmdline_user_args()[0]
	feed.bridge = ProjectSettings.globalize_path("res://tests/orca_fixture.cjs")
	for i in 12:
		var scenario := "initial" if i % 2 == 0 else "offline"
		var reply := feed.request(feed.generation, JSON.stringify({"fixture":scenario}))
		if reply.get("ok") != (scenario == "initial"):
			push_error("Unexpected fixture reply")
			quit(1)
			return
	# An invalidated request must also clean up its child without returning data.
	if not feed.request(feed.generation - 1, "{}").is_empty():
		quit(1)
		return
	OS.delay_msec(200)
	var output := []
	if OS.execute("/bin/ps", ["-axo","ppid=,state="], output) != 0:
		quit(1)
		return
	var zombies := 0
	for line in output[0].split("\n",false):
		var fields = line.split(" ",false)
		if fields.size() == 2 and fields[0].to_int() == OS.get_process_id() and fields[1].begins_with("Z"):
			zombies += 1
	if zombies:
		push_error("Unreaped session processes: %d" % zombies)
		quit(1)
		return
	print("PASS session bridge: no zombies after 12 requests and cancellation")
	quit()
