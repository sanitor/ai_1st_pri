extends "res://study.gd"

# Render only the demo viewports. Never read pixels from the user's desktop.
const Desktop := preload("res://tests/readme_desktop.gd")
const Portrait := preload("res://render/portrait.gd")
const OUTPUT := "res://.godot/readme/"
var samples := []
var cursor := Image.new()
var wallpaper: Image

func start() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--classroom-demo") or not args.has("--projects") or args.has("--orca-node"):
		quit(1)
		return
	await super.start()
	playing = false
	Ui.locale = "en"
	root.window_input.disconnect(handle)
	overlay.test_distance = 256
	overlay.seat_height = 222
	overlay.header = 36
	overlay.row_step = 160
	for folder in ["hero","editor","uniform"]:
		DirAccess.make_dir_recursive_absolute(OUTPUT+folder)
	var viewport := SubViewport.new()
	viewport.size = Desktop.SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	viewport.add_child(Desktop.new())
	await settle(3)
	wallpaper = viewport.get_texture().get_image()
	wallpaper.convert(Image.FORMAT_RGBA8)
	viewport.queue_free()
	assert(cursor.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="32" height="38"><path d="M3 3v28l8-7 5 11 6-3-5-11h11Z" fill="#213248" stroke="white" stroke-width="2.5" stroke-linejoin="round"/></svg>') == OK)
	var settings: ConfigFile = live.projects.settings
	settings.clear()
	live.controls.summaries = true
	for i in 5:
		var project: String = ["Atlas","Kite","Kite","Kite","Bloom"][i]
		var id := "sample-%d"%i
		var state: String = ["write","write","done","write","idle"][i]
		var look := Portrait.defaults(false)
		look.hair = [4,0,1,3,5][i]
		look.tint = [1,0,3,2,4][i]
		look.skin = [1,0,2,1,0][i]
		look.cheeks = [1,2,3,1,2][i]
		look.flower = 3 if i == 0 else 0
		look.phones = 4 if i == 3 else 0
		look.glasses = 1 if i == 2 else 0
		settings.set_value("portraits",id,look)
		settings.set_value("uniforms",project,[[2,2,0],[1,0,0],[1,0,0],[1,0,0],[4,1,1]][i])
		samples.append({"id":id,"projectId":project,"projectName":project,"workspace":["maps","web","tests","api","notes"][i],
			"agent":"Codex","mode":state,"linked":true,"attention":state=="done"})
	live.accept(self,samples.duplicate(true))
	live.reflow(self)
	await settle(16)
	if not args.has("--editor-only"):
		await hero()
	if not args.has("--hero-only"):
		await studio()
	print("PASS README recording")
	quit()

func settle(n: int) -> void:
	for frame in n:
		live.tick(self,1./30.)
		await RenderingServer.frame_post_draw

func sign_click() -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = live.projects.signs[1].get_rect().get_center()
	live.click(self,click)

func paste(canvas: Image, window: Window, at: Vector2i) -> void:
	var shot := window.get_texture().get_image()
	if shot.get_format() != canvas.get_format():
		shot.convert(canvas.get_format())
	canvas.blend_rect(shot,Rect2i(Vector2i.ZERO,shot.get_size()),at)

func save_frame(canvas: Image, folder: String, i: int, pointer := Vector2(-100,-100)) -> void:
	canvas.convert(Image.FORMAT_RGBA8)
	if pointer.x >= 0.:
		canvas.blend_rect(cursor,Rect2i(Vector2i.ZERO,cursor.get_size()),Vector2i(pointer)-Vector2i(3,3))
	assert(canvas.save_png(OUTPUT+folder+"/%03d.png"%i) == OK)

func hero() -> void:
	sign_click()
	await settle(38)
	assert(live.projects.expanded == "Kite")
	var desk := Vector2(1001,363)
	var head := Vector2(1034,156)
	var home := Vector2(437,372)
	for i in 144:
		if i == 9 or i == 78:
			samples[0].mode = "wait" if i == 9 else "write"
			samples[0].attention = i == 9
			samples[0].summary = "Use miles or kilometers?"
			live.accept(self,samples.duplicate(true))
		if i in [90,118]:
			sign_click()
		var pointer := home.lerp(head,smoothstep(21.,35.,i))
		pointer = pointer.lerp(desk,smoothstep(70.,87.,i))
		pointer = pointer.lerp(home,smoothstep(120.,140.,i))
		overlay.test_point = (pointer-Vector2(Desktop.SIZE.x-root.size.x,11))/Vector2(root.size) if i >= 34 and i < 71 else Vector2(-1,-1)
		await settle(2)
		var canvas := wallpaper.duplicate() as Image
		var at := Vector2i(Desktop.SIZE.x-root.size.x,11)
		paste(canvas,root,at)
		var tip_panel: Window = live.label.panel
		if tip_panel.visible:
			paste(canvas,tip_panel,at+tip_panel.position-root.position)
		save_frame(canvas,"hero",i,pointer)
	assert(live.projects.expanded == "Kite")

func studio() -> void:
	overlay.test_point = Vector2(-1,-1)
	if live.projects.expanded.is_empty():
		sign_click()
		await settle(26)
	live.control_action("gear",self)
	await settle(4)
	var panel: Window = live.controls.panel
	live.controls.buttons.project_next.pressed.emit()
	await settle(5)
	assert(live.projects.selected().projectId == "Kite")
	for i in 72:
		var keys := {9:"uniform/0/6",19:"uniform/1/2",27:"uniform/2/1",36:"member_next",46:"uniform/0/2",58:"member_next",65:"uniform/0/1"}
		if keys.has(i):
			live.controls.buttons[keys[i]].pressed.emit()
		await settle(2)
		var canvas := Image.create(896,600,false,Image.FORMAT_RGBA8)
		canvas.fill(Color("fff4df"))
		paste(canvas,panel,Vector2i(12,34))
		paste(canvas,root,Vector2i(378,11))
		var target := Vector2(226,525)
		for frame in keys:
			var center: Vector2 = live.controls.buttons[keys[frame]].get_rect().get_center()+Vector2(12,34)
			target = target.lerp(center,smoothstep(frame-7.,frame,i))
		save_frame(canvas,"uniform",i,target)
	live.controls.buttons.portrait.pressed.emit()
	await settle(6)
	var editor = live.editor
	var steps := {8:"hair/4",17:"tint/3",26:"hair/1",34:"tab/1",43:"eyes/1",51:"iris/2",59:"tab/2",66:"mouth/2",73:"cheeks/2",80:"tab/3",88:"glasses/1",96:"group/1",102:"flower/2",110:"group/2",117:"phones/4"}
	var point := Vector2(560,245)
	for i in 156:
		for frame in steps:
			if i <= frame:
				var action: String = steps[frame]
				if editor.hits.has(action):
					var goal: Vector2 = editor.hits[action].get_center()
					point = point.lerp(goal,1./(frame-i+1.))
					if i == frame:
						editor.select(action)
				break
		if i > 119:
			point = point.lerp(Vector2(177,382),smoothstep(119.,127.,i))
			var turn := smoothstep(127.,154.,i)*TAU
			editor.main.rotate_preview(sin(turn)*.94)
			point.x = 177+sin(turn)*67
		await settle(2)
		save_frame(panel.get_texture().get_image(),"editor",i,point)
