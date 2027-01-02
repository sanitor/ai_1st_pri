extends "res://classroom/study_view.gd"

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
	# Keep the sample framing fixed when the OS briefly resizes the menu bar.
	overlay.next_layout = Time.get_ticks_msec()+300000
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
		look.pin = 1 if i == 0 else 0
		look.pin_color = 2
		look.headset = 2 if i == 3 else 0
		look.cup_color = 3
		look.glasses = 1 if i == 2 else 0
		settings.set_value("portraits",id,look)
		settings.set_value("uniforms",project,[[2,2,0],[1,0,0],[1,0,0],[1,0,0],[4,1,1]][i])
		samples.append({"id":id,"projectId":project,"projectName":project,"workspace":["maps","web","tests","api","notes"][i],
			"agent":"Codex","mode":state,"linked":true,"attention":state=="done"})
	if args.has("--slow-film"):
		await slow_film()
		print("PASS slow film")
		quit()
		return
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
	var shot := live.controls.Metrics.capture_canvas(window) as Image if window == live.controls.panel else window.get_texture().get_image()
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
		# In editor-only recordings there is no pointer interaction to film.
		# Set up the row directly before capturing the settings panel.
		var sign: Rect2 = live.projects.signs[1].get_rect()
		if not live.projects.toggle(1,sign.get_center()):
			quit(1)
			return
		live.arrange(self)
		await settle(26)
	assert(live.projects.expanded == "Kite")
	overlay.row_step = 206
	live.reflow(self)
	await settle(6)
	live.control_action("gear",self)
	await settle(4)
	var panel: Window = live.controls.panel
	live.control_action("tab/2",self)
	live.control_action("scope/0",self)
	await settle(3)
	live.controls.buttons.project_next.pressed.emit()
	await settle(5)
	assert(live.projects.selected().projectId == "Kite")
	for i in 72:
		var keys := {9:"uniform/0/6",14:"garment/1",19:"uniform/1/2",23:"garment/2",27:"uniform/2/1",32:"garment/0",36:"cut/0",46:"uniform/0/2",58:"cut/1",65:"uniform/0/1"}
		if keys.has(i):
			live.controls.buttons[keys[i]].pressed.emit()
		await settle(2)
		var canvas := Image.create(1664,728,false,Image.FORMAT_RGBA8)
		canvas.fill(Color("fff4df"))
		paste(canvas,panel,Vector2i(16,16))
		paste(canvas,root,Vector2i(1140,11))
		var target := Vector2(226,525)
		for frame in keys:
			var center: Vector2 = live.controls.buttons[keys[frame]].get_rect().get_center()+Vector2(16,16)
			target = target.lerp(center,smoothstep(frame-7.,frame,i))
		save_frame(canvas,"uniform",i,target)
	live.control_action("scope/1",self)
	await settle(6)
	var editor = live.editor
	var steps := {7:"page/1",14:"hair/8",21:"tint/3",28:"page/2",35:"hair/17",
		42:"tab/1",49:"eyes/1",56:"iris/2",63:"tab/2",70:"mouth/2",77:"tab/3",
		84:"glasses/1",91:"group/1",98:"pin/1",105:"pin_color/1",112:"group/2",119:"headset/2"}
	var point := Vector2(560,245)
	for i in 156:
		for frame in steps:
			if i <= frame:
				var action: String = steps[frame]
				if editor.hits.has(action):
					var goal: Vector2 = editor.position+editor.hits[action].get_center()
					point = point.lerp(goal,1./(frame-i+1.))
					if i == frame:
						editor.select(action)
				break
		if i > 119:
			point = point.lerp(editor.position+Vector2(177,382),smoothstep(119.,127.,i))
			var turn := smoothstep(127.,154.,i)*TAU
			editor.main.rotate_preview(sin(turn)*.94)
			point.x = editor.position.x+177+sin(turn)*67
		await settle(2)
		save_frame(live.controls.Metrics.capture_canvas(panel),"editor",i,point)

# Isolated transparent Godot frames for the launch film. The host desktop and
# the third-party conversation are drawn separately, never screen captured.
# Project order and fixed camera marks match marketing/film/cut.js.
func slow_film() -> void:
	Ui.locale = "zh"
	overlay.seat_height = 322
	overlay.header = 54
	overlay.row_step = 322
	var ids := ["Atlas", "Kite", "Bloom", "Dawn", "Pico"]
	samples = [samples[0], samples[3], samples[4], samples[2], samples[1]]
	for i in samples.size():
		var row: Dictionary = samples[i]
		row.projectId = ids[i]
		row.projectName = ids[i]
		row.workspace = "tests" if i == 1 else "web"
		row.mode = "write"
		row.attention = false
		live.projects.settings.set_value("uniforms",ids[i],[[2,2,0],[1,0,0],[4,1,1],[6,2,0],[0,1,1]][i])
	live.accept(self,samples.duplicate(true))
	live.reflow(self)
	await settle(26)
	if OS.get_cmdline_user_args().has("--dress-film"):
		await dress_film()
		return
	var folder := "slow"
	DirAccess.make_dir_recursive_absolute(OUTPUT+folder)
	print("FILM ",root.size," ",overlay.seat_height)
	for i in 620:
		if i in [140,290]:
			samples[1].mode = "done" if i == 140 else "write"
			samples[1].attention = i == 140
			samples[1].reply = "12 项测试全部通过"
			live.accept(self,samples.duplicate(true))
		overlay.test_point = Vector2(.63,.31) if i >= 193 and i < 253 else Vector2(-1,-1)
		await settle(2)
		var pad := 560 if i >= 193 and i < 253 else 0
		var canvas := Image.create(root.size.x+pad,root.size.y,false,Image.FORMAT_RGBA8)
		var at := Vector2i(pad,0)
		paste(canvas,root,at)
		var tip: Window = live.label.panel
		if tip.visible and pad > 0:
			paste(canvas,tip,at+tip.position-root.position)
		save_frame(canvas,folder,i)

# Render only the project's own character and settings viewports.
func dress_film() -> void:
	var folder := "outfits"
	DirAccess.make_dir_recursive_absolute(OUTPUT+folder)
	live.control_action("gear",self)
	await settle(5)
	live.control_action("tab/2",self)
	live.control_action("scope/0",self)
	await settle(3)
	live.controls.buttons.project_next.pressed.emit()
	await settle(6)
	assert(live.projects.selected().projectId == "Kite")
	var panel: Window = live.controls.panel
	var id: String = samples[1].id
	var base: Dictionary = live.projects.settings.get_value("portraits",id).duplicate()
	for i in 12:
		var look := base.duplicate()
		look.hair = [3,3,4,0,5,1,4,0,3,5,2,3][i]
		look.tint = [2,2,1,3,4,0,2,0,3,2,1,2][i]
		look.headset = [2,2,0,1,0,3,0,0,2,0,5,4][i]
		look.cup_color = i%Portrait.CANS.size()
		look.glasses = [0,0,1,2,3,0,4,1,0,3,1,0][i]
		look.pin = [0,0,3,0,2,0,3,1,0,2,0,0][i]
		look.pin_color = i%Portrait.PINS.size()
		live.save_portrait(id,look)
		var color: int = [1,2,6,4,5,2,3,1,0,4,6,1][i]
		live.controls.buttons["uniform/0/%d"%color].pressed.emit()
		await settle(5)
		var target: Vector2 = live.controls.buttons["uniform/0/%d"%color].get_rect().get_center()
		for j in 10:
			await settle(2)
			var shot: Image = root.get_texture().get_image()
			save_frame(shot.get_region(Rect2i(0,350,244,322)),folder,10*i+j)
		var panel_shot := panel.get_texture().get_image()
		var ratio := Vector2(panel_shot.get_size()) / Vector2(panel.content_scale_size)
		save_frame(panel_shot,folder,200+i,target*ratio)
	live.control_action("scope/1",self)
	await settle(10)
	var editor = live.editor
	for i in 4:
		var action: String = ["hair/4","hair/1","hair/2","hair/3"][i]
		var cursor_at: Vector2 = editor.position+editor.hits[action].get_center()
		editor.select(action)
		await settle(7)
		var texture := panel.get_texture().get_image()
		save_frame(texture,folder,220+i,cursor_at*Vector2(texture.get_size())/Vector2(panel.content_scale_size))
	print("PASS wardrobe film")
