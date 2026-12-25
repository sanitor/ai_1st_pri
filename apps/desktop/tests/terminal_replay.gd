extends SceneTree

# Standalone test driver. No terminal handle or transport enters the Godot process.
var answer := -1
var selected: Array[int] = []

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(2)
		return
	var request: Dictionary = JSON.parse_string(args[0])
	var bubble := preload("res://overlay/hover_bubble.gd").new()
	bubble.attach(root)
	bubble.answered.connect(func(id: String, choice: int):
		if id == "fixture":
			answer = choice
	)
	var multiple := bool(request.get("multiple",false))
	bubble.action.connect(func(id: String, token: String, key: String):
		if id == "fixture" and token == "fixture" and key == "submit":
			selected = bubble.checked_indices()
	)
	var area := DisplayServer.screen_get_usable_rect()
	var info := {"mode":"wait","agent":request.client,"count":"1/1","single":request.get("single",false)}
	bubble.present("Export",area.end-Vector2i(140,area.size.y/2),area,2.,info,
		request.question,"fixture",request.options,["submit"] if multiple else [],"fixture")
	for i in range(5):
		await process_frame
	if multiple and request.has("click"):
		if not bubble.links.submit.disabled:
			quit(4)
			return
		for index in request.click:
			preload("res://tests/bubble_input.gd").click(bubble,bubble.choices[int(index)])
		await process_frame
	if request.has("capture"):
		await RenderingServer.frame_post_draw
		if bubble.panel.get_texture().get_image().save_png(request.capture) != OK:
			quit(3)
			return
	if request.has("click"):
		var target: Button = bubble.links.submit if multiple else bubble.choices[int(request.click)]
		preload("res://tests/bubble_input.gd").click(bubble,target)
	while answer < 0 and selected.is_empty() and bubble.panel.visible:
		await process_frame
	if multiple:
		print("FIXTURE_MULTI=",JSON.stringify(selected))
		quit(1 if selected.is_empty() else 0)
		return
	if answer >= 0:
		print("FIXTURE_CHOICE=",answer)
	quit(0 if answer >= 0 else 1)
