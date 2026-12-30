extends RefCounted

const Ui := preload("res://classroom/language.gd")

# Exercise the production project view without Node, local sessions or saved settings.
const MODES := ["write","wait","done","idle","error","sleep"]
const EXCERPTS := [
	"正在给绘本的最后一页添加插画。",
	"封面草稿完成了。下一步怎么处理？",
	"新书架和阅读角已完成。测试通过，小屏幕适配还需要确认。",
	"整理好了今天的阅读清单。",
	"插画没有导出成功。请先检查画布尺寸。",
	"",
]
const PROJECTS := ["小课堂","书架","纸飞机","绘本","手工课","植物园","天文台","音乐室","实验室"]
var seats := []

func setup(study,live) -> void:
	live.controls.is_demo = true
	live.controls.summaries = true
	for i in PROJECTS.size()+5:
		var p := i if i < PROJECTS.size() else 0
		var id := "member-%d"%i
		var project := "demo-%d"%p
		var mode: String = MODES[i%MODES.size()]
		seats.append({"id":id,"projectId":project,"projectName":PROJECTS[p],
			"linked":true,"mode":mode})
		live.projects.settings.set_value("projects",project,live.default_blue if p%2 == 0 else not live.default_blue)
		live.projects.settings.set_value("seats",id,live.default_blue if i%3 == 0 else not live.default_blue)
	refresh(study,live)

func refresh(study,live) -> void:
	var snapshot := seats.duplicate(true)
	for i in snapshot.size():
		var seat: Dictionary = snapshot[i]
		seat.projectName = Ui.text(seat.projectName)
		seat.workspace = Ui.text("练习 %02d")%(i+1)
		seat.agent = Ui.text("演示")+" %02d"%(i+1)
		seat.attention = seat.mode in ["wait","done","error"]
		if live.controls.summaries:
			seat.reply = Ui.text(EXCERPTS[MODES.find(seat.mode)])
			if seat.mode == "write" and seat.has("answer"):
				seat.reply = Ui.text(["正在制作蓝色封面。","正在制作绿色封面。","正在导出两版封面。"][seat.answer])
	live.accept(study,snapshot)

func options() -> Array:
	return [Ui.text("沿用初稿的蓝色背景"),Ui.text("换成浅绿色背景，保留书名和插画的位置，把副标题改成深绿色，方便在小屏幕上阅读"),Ui.text("两版都导出，放在一起对比")]

func answer(study,live,id: String,choice: int) -> void:
	if choice < 0 or choice >= options().size():
		return
	for seat in seats:
		if seat.id == id and seat.mode == "wait":
			seat.mode = "write"
			seat.answer = choice
			refresh(study,live)
			return

func cycle(study,live,id: String) -> void:
	for seat in seats:
		if seat.id == id:
			seat.erase("answer")
			seat.mode = MODES[(MODES.find(seat.mode)+1)%MODES.size()]
			refresh(study,live)
			return

func check(study,live) -> void:
	study.overlay.test_distance = 256
	for frame in 12:
		await RenderingServer.frame_post_draw
	assert(live.projects.path.is_empty() and live.feed.node_path.is_empty() and not live.feed.worker.is_started())
	assert(live.projects.groups.size() == PROJECTS.size() and study.overlay.columns == 1)
	if OS.get_name() in ["macOS","Linux"]:
		await check_overlay(study,live)
	var press := InputEventMouseButton.new()
	press.pressed = true
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = live.projects.signs[0].get_rect().get_center()
	study.root.window_input.emit(press)
	for frame in 15:
		await RenderingServer.frame_post_draw
	assert(live.projects.expanded == "demo-0" and live.slide_targets.is_empty())
	var initial: String = live.visible_rows[0].mode
	press.position = Vector2(study.root.size.x-float(study.root.size.x)/study.overlay.columns*.33,study.overlay.header+study.overlay.seat_height*.32)
	press.alt_pressed = true
	for i in MODES.size():
		var previous: String = live.visible_rows[0].mode
		study.root.window_input.emit(press)
		await RenderingServer.frame_post_draw
		assert(live.visible_rows[0].mode != previous and live.feed.pending_focus.is_empty())
	press.alt_pressed = false
	assert(live.visible_rows[0].mode == initial)
	assert(live.visible_rows[0].has("reply"))
	await check_question(study,live,press.position)
	live.control_action("summaries",study)
	assert(not live.visible_rows[0].has("reply") and not live.feed.worker.is_started())
	await check_editor(study,live,press)
	print("PASS offline classroom: expansion, six states, local excerpts, no preferences or terminal calls")
	study.quit()

func check_question(study,live,point: Vector2) -> void:
	var saved := seats.duplicate(true)
	var id: String = live.visible_rows[0].id
	var index := seats.find_custom(func(s): return s.id == id)
	seats[index].mode = "wait"
	live.until = 0
	refresh(study,live)
	study.overlay.test_point = point/Vector2(study.root.size)
	await settle()
	var bubble = live.label
	assert(bubble.panel.visible and bubble.seat_id == id and bubble.choices.size() == 3 and bubble.choices[1].size.y > bubble.choices[0].size.y)
	for i in range(1,bubble.choices.size()):
		assert(bubble.choices[i].position.y > bubble.choices[i-1].get_rect().end.y)
	var args := OS.get_cmdline_user_args()
	if args.has("--portrait-save"):
		var folder := args[args.find("--portrait-save")+1]
		assert(bubble.panel.get_texture().get_image().save_png(folder+"/question.png") == OK)
	var input = load("res://tests/bubble_input.gd")
	var width: int = bubble.cached_width
	var height: int = bubble.cached_height
	# A short work area must allow scrolling over the answers themselves.
	bubble.fit(width,roundi(bubble.size.y*.74),study.overlay.ui_scale())
	await bubble.scroll.sort_children
	input.click(bubble,bubble.choices[0],MOUSE_BUTTON_WHEEL_DOWN)
	assert(bubble.scroll.scroll_vertical > 0)
	bubble.scroll.scroll_vertical = 0
	bubble.fit(width,height,study.overlay.ui_scale())
	await settle()
	input.click(bubble,bubble.choices[1])
	await settle()
	answer(study,live,id,0)
	assert(seats[index].mode == "write" and seats[index].answer == 1)
	assert(not bubble.panel.visible and live.feed.pending_focus.is_empty())
	bubble.clear_content()
	seats[index].mode = "done"
	refresh(study,live)
	await settle()
	assert(bubble.action_keys == ["read"] and not bubble.links.next.visible)
	if args.has("--portrait-save"):
		var folder := args[args.find("--portrait-save")+1]
		assert(bubble.panel.get_texture().get_image().save_png(folder+"/attention.png") == OK)
	bubble.links.read.button_down.emit()
	seats[index].eventId = "new-result"
	refresh(study,live)
	await settle()
	bubble.links.read.pressed.emit()
	assert(live.visible_rows[0].attention)
	input.click(bubble,bubble.links.read)
	refresh(study,live)
	await settle()
	assert(not live.visible_rows[0].attention and live.visible_rows[0].mode == "idle")
	# A hidden waiting member takes the main desk without unfolding the row.
	for entry in seats:
		entry.mode = "idle"
	seats[index].mode = "wait"
	seats[1].mode = "error"
	refresh(study,live)
	seats[7].projectId = seats[1].projectId
	seats[7].projectName = seats[1].projectName
	seats[7].mode = "wait"
	live.projects.collapse()
	refresh(study,live)
	bubble.clear_content()
	study.overlay.test_point = Vector2(.67,point.y/study.root.size.y)
	await settle()
	assert(bubble.count.text == "1/2" and bubble.links.prev.disabled and not bubble.links.next.disabled)
	input.click(bubble,bubble.links.prev)
	await settle()
	assert(bubble.seat_id == id)
	var target: String = live.attention.adjacent(id,1)
	assert(target == seats[7].id and not live.visible_rows.any(func(s): return s.id == target))
	input.click(bubble,bubble.links.next)
	await settle()
	assert(bubble.seat_id == target and live.feed.pending_focus.is_empty())
	assert(live.projects.expanded.is_empty() and study.overlay.columns == 1)
	assert(bubble.body.text == Ui.text(EXCERPTS[1]) and bubble.action_keys == ["prev"])
	assert(bubble.count.text == "2/2" and bubble.links.next.disabled and not bubble.links.prev.disabled)
	input.click(bubble,bubble.links.next)
	await settle()
	assert(bubble.seat_id == target)
	if args.has("--portrait-save"):
		var folder := args[args.find("--portrait-save")+1]
		assert(bubble.panel.get_texture().get_image().save_png(folder+"/next.png") == OK)
	input.click(bubble,bubble.links.prev)
	await settle()
	assert(bubble.seat_id == id and bubble.count.text == "1/2")
	input.click(bubble,bubble.links.next)
	await settle()
	refresh(study,live)
	await settle()
	assert(live.visible_rows.any(func(s): return s.id == target))
	seats[1].mode = "wait"
	refresh(study,live)
	await settle()
	assert(bubble.count.text == "2/3" and not bubble.links.prev.disabled and not bubble.links.next.disabled)
	input.click(bubble,bubble.links.next)
	await settle()
	assert(bubble.seat_id == seats[1].id and live.projects.expanded.is_empty() and study.overlay.columns == 1)
	assert(bubble.agent.text.ends_with("02") and live.visible_rows.any(func(s): return s.id == seats[1].id))
	seats[1].mode = "write"
	refresh(study,live)
	await settle()
	assert(live.visible_rows.any(func(s): return s.id == target))
	assert(live.projects.waiting_leads == {"demo-0":id})
	live.preview_id = ""
	live.projects.page = 0
	live.projects.expanded = "demo-0"
	live.projects.pinned = id
	study.overlay.test_point = Vector2(-1,-1)
	seats = saved
	refresh(study,live)
	await settle()
	print("PASS simulated question: choose once without sending to a source")
	print("PASS local actions: read, next waiting member, no expansion")

# Exercise the production readback/passthrough without moving the desktop cursor.
func check_overlay(study,live) -> void:
	var overlay = study.overlay
	var root: Window = study.root
	assert(root.transparent and root.transparent_bg and root.always_on_top and root.unfocusable)
	if DisplayServer.get_name() != "Wayland":
		assert(root.position.x+root.size.x == overlay.last_area.end.x)
		assert(absi(root.position.y+root.size.y/2-overlay.last_area.get_center().y) <= 1)
	var gear: Vector2 = live.controls.gear.get_center()
	var student := Vector2(root.size.x*.65,overlay.header+overlay.seat_height*.32)
	for point in [Vector2(3,3),gear,student,Vector2(3,3)]:
		overlay.test_point = point/Vector2(root.size)
		await settle()
		await settle()
		var through: bool = point == Vector2(3,3)
		assert(root.mouse_passthrough == through)
		assert(DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH) == through)
	overlay.test_point = Vector2(-1,-1)
	print("PASS %s overlay: aligned, gear, student and transparent padding, cache hits=" % OS.get_name(),overlay.cache_hits)

func settle() -> void:
	for i in 4:
		await RenderingServer.frame_post_draw

func check_editor(study,live,press: InputEventMouseButton) -> void:
	press.button_index = MOUSE_BUTTON_RIGHT
	study.root.window_input.emit(press)
	await settle()
	var editor = live.editor
	assert(editor and editor.panel.visible and editor.target == live.visible_rows[0].id)
	assert(editor.panel.position == preload("res://overlay/desktop_popup.gd").center(editor.panel,study.root.current_screen))
	var id: String = editor.target
	var pose: String = live.visible_rows[0].mode
	var uniform: bool = live.projects.appearance(live.visible_rows[0],live.default_blue)[0]
	var args := OS.get_cmdline_user_args()
	for i in 4:
		# Use Godot's window input path for all four tabs.
		var pointer := InputEventMouseButton.new()
		pointer.button_index = MOUSE_BUTTON_LEFT
		pointer.pressed = true
		pointer.position = editor.position+editor.hits["tab/"+str(i)].get_center()
		editor.panel.push_input(pointer,true)
		pointer.pressed = false
		editor.panel.push_input(pointer,true)
		assert(editor.tab == i)
		if i == 0:
			for page in 3:
				editor.select("page/"+str(page))
				await settle()
				var last := page*6+5
				assert(editor.hits.has("hair/"+str(last)))
				assert(editor.variants[5].hair == last)
				editor.select("hair/"+str(last))
				assert(editor.look.hair == last)
			editor.select("undo")
			assert(editor.hair_page == 1 and editor.look.hair == 11)
			editor.select("redo")
			assert(editor.hair_page == 2 and editor.look.hair == 17)
			editor.select("hair/5")
			editor.select("tint/3")
		if i == 1:
			editor.select("eyes/4")
			editor.select("iris/2")
		if i == 2:
			editor.select("mouth/2")
			editor.select("cheeks/1")
			editor.select("brow/2")
		if i == 3:
			editor.select("glasses/4")
		await settle()
		if args.has("--portrait-save"):
			var folder: String = args[args.find("--portrait-save")+1]
			var image := editor.panel.get_texture().get_image() as Image
			assert(image.save_png(folder.path_join("portrait-%d.png"%i)) == OK)
	editor.select("hair/1")
	editor.select("group/1")
	editor.select("pin/1")
	editor.select("pin_color/1")
	await settle()
	var folder_path := args[args.find("--portrait-save")+1] if args.has("--portrait-save") else ""
	if folder_path:
		assert(editor.panel.get_texture().get_image().save_png(folder_path.path_join("portrait-flower.png")) == OK)
	editor.select("group/2")
	var framing: float = editor.main.camera.size
	var center: Vector3 = editor.main.camera.position
	editor.select("headset/2")
	assert(editor.main.camera.size == framing and editor.main.camera.position == center)
	editor.select("cup_color/3")
	await settle()
	assert(editor.look.pin == 1 and editor.look.glasses == 4 and editor.look.headset == 2)
	assert(editor.main.heads[0].head.get_node("Crop").visible and not editor.main.heads[0].hair.visible)
	assert(editor.main.heads[0].head.get_node("Headphones").visible)
	assert(editor.main.heads[0].head.get_node("ShortPin").visible)
	if folder_path:
		assert(editor.panel.get_texture().get_image().save_png(folder_path.path_join("portrait-phones.png")) == OK)
	editor.select("group/3")
	editor.select("mask/5")
	editor.select("mask_color/1")
	await settle()
	assert(editor.main.heads[0].head.get_node("Mask").visible)
	assert(editor.look.cup_color == 3 and editor.look.pin_color == 1)
	if folder_path:
		assert(editor.panel.get_texture().get_image().save_png(folder_path.path_join("portrait-mask.png")) == OK)
	editor.select("mask/0")
	assert(editor.look.mask_color == 1)
	assert(not editor.main.heads[0].head.get_node("Mask").visible)
	if folder_path:
		await review_fit(editor,folder_path)
	var selected: Dictionary = editor.look.duplicate()
	editor.select("pin/3")
	editor.select("undo")
	assert(editor.look == selected)
	editor.select("redo")
	assert(editor.look.pin != selected.pin)
	editor.select("undo")
	editor.select("right")
	await settle()
	assert(editor.main.models[0].rotation.y > .45)
	editor.select("front")
	editor.select("save")
	await settle()
	assert(editor.panel == live.controls.panel and editor.panel.visible and editor.visible and live.controls.page.visible and live.visible_rows[0].mode == pose)
	assert(live.projects.settings.get_value("portraits",id).eyes == 4)
	assert(live.projects.appearance(live.visible_rows[0],live.default_blue)[0] == uniform)
	assert(study.classmates[0][0].head.get_node("Frames").visible)
	assert(not study.classmates[1][0].head.has_node("Frames"))
	live.edit_portrait(study,0)
	await settle()
	assert(editor.look.glasses == 4)
	assert(editor.look.headset == 2 and editor.look.cup_color == 3)
	assert(editor.look.pin == 1 and editor.look.pin_color == 1 and editor.look.mask_color == 1)
	editor.select("reset")
	editor.select("cancel")
	assert(live.projects.settings.get_value("portraits",id).glasses == 4)
	live.control_action("close",study)
	var settings: ConfigFile = live.projects.settings
	var path := "user://portrait-check-%d.cfg"%OS.get_process_id()
	assert(settings.save(path) == OK)
	var loaded := ConfigFile.new()
	assert(loaded.load(path) == OK)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	assert(live.Portrait.read(loaded,id,false) == settings.get_value("portraits",id))
	loaded.set_value("portraits",id,{"hair":-3,"skin":999,"eyes":"bad","frame":3})
	var sanitized: Dictionary = live.Portrait.read(loaded,id,false)
	assert(sanitized.hair == 0 and sanitized.skin == 0 and sanitized.eyes == 0 and sanitized.frame == 3)
	for i in range(1,5):
		var variant := live.Portrait.defaults(false) as Dictionary
		variant.hair = [0,1,2,4,3][i]
		variant.tint = [0,5,0,7,2][i]
		variant.headset = [0,0,2,3,5][i]
		variant.eyes = [0,2,5,1,3][i]
		variant.skin = [0,1,2,4,0][i]
		variant.cheeks = i%4
		variant.glasses = [0,0,3,0,2][i]
		variant.frame = [0,0,3,0,1][i]
		variant.brow = i
		variant.mouth = [0,1,4,2,0][i]
		live.save_portrait(live.visible_rows[i].id,variant)
	await settle()
	if args.has("--portrait-save"):
		var folder: String = args[args.find("--portrait-save")+1]
		var row := Rect2i(0,0,study.root.size.x,study.overlay.header+study.overlay.seat_height)
		var shot := study.root.get_texture().get_image() as Image
		assert(shot.get_region(row).save_png(folder.path_join("portrait-class.png")) == OK)
		# Compare each cut on the same writing student at desktop scale.
		var board := Image.create(6*136,3*180,false,Image.FORMAT_RGBA8)
		board.fill(Color("cce8da"))
		var student: Dictionary = study.classmates[4][0]
		var original: Dictionary = live.Portrait.read(settings,live.visible_rows[4].id,false)
		var sample: Dictionary = live.Portrait.defaults(false)
		for style in 18:
			sample.hair = style
			live.Portrait.apply(student,sample)
			await RenderingServer.frame_post_draw
			var w: int = study.root.size.x/5
			var tile := study.root.get_texture().get_image().get_region(Rect2i(roundi(w*.16),study.overlay.header-12,w,study.overlay.seat_height)) as Image
			tile.resize(136,180,Image.INTERPOLATE_LANCZOS)
			board.blend_rect(tile,Rect2i(0,0,136,180),Vector2i((style%6)*136,(style/6)*180))
		live.Portrait.apply(student,original)
		assert(board.save_png(folder.path_join("portrait-hair.png")) == OK)
	study.overlay.zoom(-3)
	await settle()
	var nodes: Dictionary = study.classmates[0][0]
	assert(nodes.head.get_node("ShortPin").mesh == nodes.flower.mesh)
	assert(nodes.head.get_node("Headphones").visible and nodes.head.get_node("Crop").visible)
	var frames: MeshInstance3D = nodes.head.get_node("Frames")
	assert(frames.visible and frames.material_override.render_priority > study.ao_material.render_priority)
	assert(frames.material_override.depth_draw_mode == BaseMaterial3D.DEPTH_DRAW_DISABLED)
	assert(not frames.material_override.no_depth_test)
	study.overlay.zoom(3)
	await settle()
	assert(study.classmates[0][0].head.get_node("Frames").visible)
	# Force a dropped source with mixed headwear, then recover the same seats.
	live.online = false
	for i in 60:
		live.tick(study,1./30.)
	for i in 5:
		live.poses[live.visible_rows[i].id][0] = study.PERIOD*.5
	live.tick(study,0.)
	await RenderingServer.frame_post_draw
	for i in 5:
		var nap = live.bubbles[i]
		assert(nap.visible and nap.sleeping)
		assert((nap.transform*Vector2(32.3,-4.5)).x < study.root.size.x)
	if args.has("--portrait-save"):
		var folder: String = args[args.find("--portrait-save")+1]
		var row := Rect2i(0,0,study.root.size.x,study.overlay.header+study.overlay.seat_height)
		var shot := study.root.get_texture().get_image() as Image
		assert(shot.get_region(row).save_png(folder.path_join("sleep-class.png")) == OK)
	live.online = true
	print("PASS portrait editor: independent shape, expression, accessories, save and cancel")

func review_fit(editor,folder: String) -> void:
	var saved: Dictionary = editor.look.duplicate()
	for page in 7:
		var looks := []
		for i in 6:
			var sample := preload("res://render/portrait.gd").defaults(false)
			if page < 3:
				sample.hair = page*6+i
			elif page > 3:
				sample.hair = (page-4)*6+i
				sample.headset = i%5+1
				sample.pin = (i+1)%5+1
				sample.mask = (i+2)%5+1
				sample.mask_color = 1
				sample.glasses = i
			else:
				sample.mask = i
				sample.pin = i
				sample.headset = i
				sample.cup_color = 3
				sample.pin_color = 1
			looks.append(sample)
		var board := Image.create(1200,800,false,Image.FORMAT_RGBA8)
		board.fill(Color("cce8da"))
		for col in 4:
			editor.grid.display(looks,false,[0.,-.75,-PI*.5,PI][col])
			await RenderingServer.frame_post_draw
			var frame := editor.grid.get_texture().get_image() as Image
			board.blend_rect(frame,Rect2i(0,0,600,400),Vector2i(col%2*600,col/2*400))
		assert(board.save_png(folder.path_join("styles-%d.png"%page)) == OK)
	# Hide just the headset after fitting. The underlying portrait must remain
	# pixel-identical, including the original sculpt and the long hair mesh.
	for style in [0,9]:
		var sample := preload("res://render/portrait.gd").defaults(false)
		sample.hair = style
		editor.main.display([sample],false)
		await settle()
		var bare := editor.main.get_texture().get_image() as Image
		sample.headset = 1
		editor.main.display([sample],false)
		editor.main.heads[0].head.get_node("Headphones").hide()
		await settle()
		var fitted := editor.main.get_texture().get_image() as Image
		assert(bare.get_data() == fitted.get_data())
	# Compare the underlying head and cap at the same scale without accessories.
	var profile := Image.create(3*332,2*250,false,Image.FORMAT_RGBA8)
	editor.look = preload("res://render/portrait.gd").defaults(false)
	editor.look.hair = 1
	for col in 3:
		editor.yaw = [0.,-.75,-PI*.5][col]
		for row in 2:
			editor.refresh()
			editor.main.heads[0].head.get_node("Crop").visible = row == 1
			await settle()
			var frame := preload("res://classroom/settings_metrics.gd").capture_canvas(editor.panel).get_region(Rect2i(Vector2i(editor.position),editor.CANVAS)) as Image
			profile.blit_rect(frame,Rect2i(27,151,332,250),Vector2i(332*col,250*row))
	assert(profile.save_png(folder.path_join("portrait-skull.png")) == OK)
	var eyes := Image.create(7*216,2*118,false,Image.FORMAT_RGBA8)
	editor.yaw = 0.
	for row in 2:
		editor.look.skin = 6 if row else 0
		for col in 7:
			editor.look.eyes = col
			editor.main.display([editor.look],false)
			await settle()
			var face := preload("res://classroom/settings_metrics.gd").capture_canvas(editor.panel).get_region(Rect2i(Vector2i(editor.position),editor.CANVAS)) as Image
			eyes.blit_rect(face,Rect2i(85,247,216,118),Vector2i(col*216,row*118))
	assert(eyes.save_png(folder.path_join("portrait-eyes.png")) == OK)
	editor.look = saved.duplicate()
	var sheet := Image.create(4*332,7*312,false,Image.FORMAT_RGBA8)
	for row in 7:
		editor.look.hair = [1,1,0,2,3,4,5][row]
		editor.look.headset = 0 if row == 0 else 4
		for col in 4:
			editor.yaw = [0.,-.75,-PI*.5,PI][col]
			editor.refresh()
			await settle()
			var image := preload("res://classroom/settings_metrics.gd").capture_canvas(editor.panel).get_region(Rect2i(Vector2i(editor.position),editor.CANVAS)) as Image
			sheet.blit_rect(image,Rect2i(27,94,332,312),Vector2i(332*col,312*row))
	assert(sheet.save_png(folder.path_join("portrait-fit.png")) == OK)
	editor.look = saved
	editor.yaw = 0.
	editor.refresh()
