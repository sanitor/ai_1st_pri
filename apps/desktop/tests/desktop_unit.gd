extends SceneTree

const Projects := preload("res://classroom/project_rows.gd")
const Controls := preload("res://classroom/classroom_controls.gd")
const Live := preload("res://classroom/classroom_live.gd")
const Board := preload("res://render/desk_sign.gd")

class TestApp:
	var quit_calls := 0

	func quit() -> void:
		quit_calls += 1

func _initialize() -> void:
	call_deferred("run")

func seat(id: String, project: String) -> Dictionary:
	return {"id":id,"projectId":project,"projectName":"same","mode":"write",
		"linked":true,"attention":false,"agent":"demo","workspace":id}

func run() -> void:
	const Ui := preload("res://classroom/language.gd")
	assert(Ui.resolve("en","zh_CN") == "en" and Ui.resolve("zh","en_US") == "zh")
	assert(Ui.resolve(null,"zh_TW") == "zh" and Ui.resolve(42,"fr") == "en")
	Ui.locale = "en"
	assert(Ui.text("等待") == "Waiting" and Ui.text("自定义名称") == "自定义名称")
	for labels in [Projects.PARTS,preload("res://overlay/portrait_editor.gd").TABS,preload("res://overlay/portrait_editor.gd").ACCESSORIES]:
		for label in labels:
			assert(Ui.text(label) != label)
	Ui.locale = "zh"
	assert(Ui.text("等待") == "等待")
	test_room_state()
	test_update_notice()
	test_minimized()
	test_dock()
	test_bubble_direction()
	test_completion_leads()
	test_initial_styles()
	test_observed_completion()
	test_attention()
	test_bubble_actions()
	var projects := Projects.new()
	projects.setup(root,ThemeDB.fallback_font,"")
	var a := seat("a","one")
	var b := seat("b","one")
	var c := seat("c","two")
	projects.update([a,b,c])
	# The classroom only adds lettering to the model's own desk plaque.
	var board = projects.signs[0]
	assert(board.get_child_count() == 1 and board.caption is Label3D)
	assert(Board.APRON_WIDTH > 2.*Board.HALF.x and Board.MAX_WIDTH < 2.*(1.644+.43/2.))
	board.display("long project ".repeat(30))
	assert(board.caption.text.ends_with("…"))
	assert(board.caption.font.get_string_size(board.caption.text,HORIZONTAL_ALIGNMENT_LEFT,-1,board.caption.font_size).x*Board.TYPE_SIZE/board.caption.font_size <= Board.WIDTH)
	board.fit_caption(36.)
	assert(board.caption.text.length() > 1)
	# Select the second student, retain across polls and fall back on removal.
	assert(projects.toggle(0,Vector2(82,63)))
	assert(projects.expanded == "one" and projects.pinned == "a")
	projects.choose(b)
	projects.collapse()
	projects.update([a,b,c])
	assert(projects.seats[0].id == "b")
	projects.update([a,c])
	assert(projects.seats[0].id == "a" and projects.chosen_leads.is_empty())
	projects.update([a,b,c])
	assert(projects.page_count == 2 and projects.width == 1)
	# Uniform scope uses project identity even when display names collide.
	projects.path = "user://test-uniform-%d.cfg"%OS.get_process_id()
	projects.settings.set_value("projects","one",false)
	projects.settings.set_value("portraits","a",{"eyes":3})
	assert(projects.outfit("one",true) == [0,0,0])
	for i in 3:
		assert(projects.set_outfit("one",i,[3,2,1][i],true))
	assert(not projects.blouse("one",true))
	assert(projects.set_blouse("one",true,true))
	assert(projects.outfit("one",true) == [3,2,1])
	var reloaded := Projects.new()
	reloaded.setup(root,ThemeDB.fallback_font,projects.path)
	assert(DirAccess.remove_absolute(projects.path) == OK)
	projects.path = ""
	reloaded.update([seat("new","one"),c])
	assert(reloaded.outfit(reloaded.seats[0].projectId,true) == [3,2,1])
	assert(reloaded.blouse("one",false))
	assert(reloaded.settings.get_value("portraits","a").eyes == 3)
	assert(projects.outfit(b.projectId,true) == [3,2,1])
	assert(projects.outfit(c.projectId,true) == [1,0,0])
	assert(projects.settings.get_value("portraits","a").eyes == 3)
	assert(not projects.set_outfit("one",1,100,true))
	assert(not projects.set_outfit("missing",0,1,true))
	projects.settings.set_value("uniforms","two",[1,3,0])
	assert(projects.set_outfit("two",0,2,false))
	assert(projects.blouse("two",false))
	projects.settings.set_value("uniforms","two",["bad",3,-1])
	assert(projects.outfit("two",true) == [1,3,0])
	assert(projects.cuts("two",false) == [1,0,0])
	projects.settings.set_value("uniform_cuts","two",["bad",-1,90])
	assert(projects.cuts("two",false) == [1,0,0])
	assert(not projects.set_cut("one",2,4,true))
	assert(projects.set_cut("one",1,2,true))
	for top in [4,5]:
		assert(projects.set_cut("one",0,top,true))
		assert(projects.cuts("one",true)[1] == top-1)
		assert(not projects.set_cut("one",1,0,true))
		assert(not projects.set_outfit("one",1,0,true))
		assert(projects.set_cut("one",2,3,true))
		assert(projects.set_outfit("one",2,4,true))
	var resumed := Projects.new()
	assert(resumed.settings.parse(projects.settings.encode_to_text()) == OK)
	resumed.update([a,b])
	assert(resumed.cuts("one",true) == [5,4,3])
	assert(resumed.set_cut("one",0,3,true))
	assert(resumed.cuts("one",true) == [3,2,3])
	assert(resumed.outfit("one",true) == [3,2,4])
	projects.navigate(false,-1)
	assert(projects.selected().id == "b")
	projects.navigate(true,1)
	assert(projects.selected().id == "c" and projects.page == 0)
	projects.update([a,b])
	assert(projects.selected().id == "a")
	var editor := preload("res://overlay/portrait_editor.gd").new()
	for preview in [editor.main,editor.grid]:
		editor.add_child(preview)
		preview.add_child(preview.camera)
	var events := []
	editor.saved.connect(func(id,look): events.append([id,look]))
	editor.target = "a"
	editor.look = {"eyes":2}
	editor.leave()
	assert(editor.drafts.a.look.eyes == 2 and editor.target.is_empty() and not editor.visible)
	editor.target = "b"
	editor.look = {"eyes":3}
	editor.select("save")
	editor.look.eyes = 4
	assert(events == [["b",{"eyes":3}]] and editor.original.eyes == 3)
	assert(editor.drafts.a.look.eyes == 2)
	editor.free()
	var controls := Controls.new()
	for width in [68,136,204,320]:
		var span := preload("res://study.gd").FRONT_VIEW.z
		var edge: float = width*(.5+Live.RIGHT_SHIFT)+2.11*roundi(width*180./136.)/span
		assert(edge < width and edge >= width*.97)
		for columns in [1,2,5]:
			var total: int = maxi(width,114)*columns
			controls.layout_tools(total,2,false,false)
			assert(controls.gear.position.x == controls.exit_button.position.x)
			assert(controls.gear.position.y >= controls.exit_button.end.y)
			assert(controls.minimize.position.y == controls.exit_button.position.y)
			assert(controls.minimize.end.x <= controls.exit_button.position.x)
			assert(controls.board.encloses(controls.gear))
			assert(controls.board.encloses(controls.minimize))
			assert(controls.board.size == Vector2(110,34))
			assert(controls.board.encloses(controls.exit_button))
			assert(controls.board.end.x == total-2)
			assert(controls.pages.position.y > controls.board.end.y)
			assert(controls.hit(controls.minimize.get_center()) == "minimize")
			assert(controls.hit(controls.board.get_center()) == "drag")
			assert(controls.hit(controls.gear.get_center()) == "gear")
			assert(controls.hit(controls.exit_button.get_center()) == "quit")
			assert(controls.hit(controls.pages.get_center()) == "next")
			controls.layout_tools(total,1,true,false)
			assert(not controls.pages.has_area())
	var live := Live.new()
	live.controls = controls
	var app := TestApp.new()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = controls.exit_button.get_center()
	live.click(app,click)
	assert(app.quit_calls == 1)
	live.label.free()
	controls.preview.free()
	controls.page.free()
	controls.panel.free()
	controls.free()
	print("PASS desktop unit: 3D desk geometry, routing, controls, selection and project outfits")
	quit()


func test_room_state() -> void:
	var rooms := preload("res://classroom/rooms.gd").new()
	assert(rooms.valid("orca") and rooms.valid("thinkrail"))
	assert(rooms.valid("orca-"+"a".repeat(64)))
	assert(not rooms.valid("orca-../bad") and not rooms.valid("orca-1234"))
	var feed := preload("res://classroom/session_feed.gd").new()
	feed.scope = "a".repeat(64)
	assert(feed.failed(100,"offline").has("failure"))
	feed.last_good = 500
	assert(feed.failed(1000,"offline").has("stale") and feed.stale)
	assert(feed.failed(30500,"offline").has("failure") and not feed.stale)
	feed.scope = "local"
	assert(feed.failed(1500,"offline").has("failure"))
	rooms.shutdown()
	print("PASS room identities and reconnection grace period")

func test_initial_styles() -> void:
	const Portrait := preload("res://render/portrait.gd")
	var p := Projects.new()
	p.rng.seed = 123
	for section in ["portraits","initial_portraits"]:
		var prefs := ConfigFile.new()
		prefs.set_value(section,"old",{"skin":7,"tilt":4,"hair":3})
		var old := Portrait.read(prefs,"old",false)
		assert(old.skin == 6 and old.hair == 3 and not old.has("tilt"))
		for value in 6:
			prefs.set_value(section,"old",{"flower":value,"phones":value})
			old = Portrait.read(prefs,"old",false)
			assert(old.pin == mini(value,1) and old.headset == old.pin)
			assert(old.pin_color == maxi(0,value-1) and old.cup_color == old.pin_color)
			prefs.set_value(section,"old",old)
			assert(Portrait.read(prefs,"old",false) == old)
		prefs.set_value(section,"new",{"headset":5,"pin":2,"cup_color":7,"mask":4,"mask_color":6,"pin_color":5,"hair":17})
		var fresh := Portrait.read(prefs,"new",false)
		assert(fresh.headset == 5 and fresh.pin == 2 and fresh.mask == 4 and fresh.hair == 17)
		assert(fresh.cup_color == 7 and fresh.mask_color == 6 and fresh.pin_color == 5)
	assert(Portrait.MAXIMUM.skin == Portrait.SKIN.size()-1)
	assert(not Portrait.random_student(p.rng).has("tilt"))
	p.path = "user://test-initial-%d.cfg"%OS.get_process_id()
	p.settings.set_value("projects","legacy",false)
	p.settings.set_value("portraits","manual",{"flower":3})
	p.settings.set_value("seats","preset",true)
	var rows := [seat("a","new"),seat("b","new"),seat("manual","legacy"),seat("preset","other")]
	assert(p.initialize_styles(rows))
	assert(p.settings.get_section_keys("uniforms").size() == 2)
	assert(p.settings.get_section_keys("uniform_cuts").size() == 2)
	assert(p.cuts("legacy",true) == [0,0,0])
	assert(p.settings.get_section_keys("initial_portraits").size() == 2)
	assert(p.outfit("legacy",true) == [0,0,0])
	var migrated := Portrait.read(p.settings,"manual",true)
	assert(migrated.pin == 1 and migrated.pin_color == 2)
	assert(Portrait.read(p.settings,"preset",true) == Portrait.defaults(true))
	assert(Portrait.defaults(true).pin == 0 and Portrait.defaults(false).pin == 0)
	var a := Portrait.read(p.settings,"a",true)
	assert(a != Portrait.read(p.settings,"b",true) and a.pin == 0 and a.headset == 0)
	var restored := Projects.new()
	assert(restored.settings.load(p.path) == OK)
	assert(DirAccess.remove_absolute(p.path) == OK)
	rows.reverse()
	var state := restored.rng.state
	assert(restored.initialize_styles(rows) and restored.rng.state == state)
	assert(restored.outfit("new",true) == p.outfit("new",true))
	assert(Portrait.read(restored.settings,"a",true) == a)
	assert(restored.initialize_styles([seat("later","new")]))
	assert(restored.outfit("new",true) == p.outfit("new",true))
	assert(restored.settings.has_section_key("initial_portraits","later"))

func test_observed_completion() -> void:
	var tracker := preload("res://classroom/attention.gd").new()
	var historical := seat("t3","project")
	historical.mode = "idle"
	historical.completionKey = "one"
	tracker.observe([historical])
	assert(historical.mode == "idle")
	var active := seat("t3","project")
	active.mode = "write"
	tracker.observe([active])
	var done := historical.duplicate()
	done.completionKey = "two"
	tracker.observe([done])
	assert(done.mode == "done" and done.attention)
	assert(tracker.mark_read("t3",tracker.events.t3.token))
	var again := historical.duplicate()
	again.completionKey = "two"
	tracker.observe([again])
	tracker.apply([again])
	assert(again.mode == "idle" and not again.attention)
	var quick := historical.duplicate()
	quick.completionKey = "three"
	tracker.observe([quick])
	tracker.apply([quick])
	assert(quick.mode == "done" and quick.attention)
	tracker.disconnect_source()
	tracker.observe([historical])
	assert(historical.mode == "idle")

func test_attention() -> void:
	var inbox := preload("res://classroom/attention.gd").new()
	var cfg := ConfigFile.new()
	inbox.load_source("orca",cfg)
	var done := seat("a","one")
	var wait := seat("b","one")
	var error := seat("c","two")
	done.merge({"attention":true,"mode":"done","eventId":"first","reply":"private"},true)
	wait.merge({"attention":true,"mode":"wait","reply":"question"},true)
	error.merge({"attention":true,"mode":"error","eventId":"third"},true)
	var snapshot := [done,error,wait]
	inbox.observe(snapshot)
	assert(inbox.queue == ["b"] and inbox.actions("b").is_empty())
	assert(inbox.actions("a") == ["read"] and inbox.actions("c").is_empty())
	var token: String = inbox.events.a.token
	assert(inbox.mark_read("a",token) and not inbox.mark_read("a",token))
	inbox.observe(snapshot)
	var display := snapshot.duplicate(true)
	inbox.apply(display)
	assert(display[0].mode == "idle" and not display[0].attention)
	assert(display[1].attention and display[2].attention)
	assert(inbox.save(cfg,"") and not cfg.encode_to_text().contains("private"))
	inbox.load_source("t3code",cfg)
	inbox.observe(snapshot)
	assert("read" in inbox.actions("a"))
	inbox.load_source("orca",cfg)
	inbox.observe(snapshot)
	assert(inbox.actions("a").is_empty())
	done.eventId = "second"
	inbox.observe(snapshot)
	assert(not inbox.mark_read("a",token) and "read" in inbox.actions("a"))
	error.mode = "wait"
	inbox.observe(snapshot)
	assert(inbox.adjacent("b",1) == "c" and inbox.adjacent("c",-1) == "b")
	assert(inbox.actions("b") == ["next"] and inbox.actions("c") == ["prev"])
	wait.mode = "done"
	inbox.observe(snapshot)
	assert(inbox.mark_read("b",inbox.events.b.token))
	wait.reply = "another result"
	inbox.observe(snapshot)
	assert(inbox.marks.is_empty())
	assert(inbox.mark_read("b",inbox.events.b.token))
	inbox.disconnect_source()
	assert(inbox.marks.is_empty())
	print("PASS attention: waiting-only queue, source isolation, restart, new result, stale actions and disconnect")

# This runs from both package scripts, including Windows without a desktop GPU.
func test_bubble_actions() -> void:
	var faces := preload("res://overlay/hover_bubble.gd").chinese_faces()
	for weight in [400,500,600]:
		var face: Font = faces[weight]
		if face is FontVariation:
			assert(face.get_font_name() == "PingFang SC" and face.get_font_weight() == weight)
			assert(face.has_char("课".unicode_at(0)))
			if faces[400] is FontVariation:
				assert(face.base_font == faces[400].base_font)
	var feed := preload("res://classroom/session_feed.gd").new()
	var settings := ConfigFile.new()
	for id in ["orca","thinkrail","t3code"]:
		settings.set_value("classroom","source",id)
		feed.restore(settings)
		assert(feed.questions and feed.action_key() == id+"_terminal_questions")
		settings.set_value("classroom",feed.action_key(),false)
	settings.set_value("classroom","source","codex")
	settings.set_value("classroom","codex_terminal_questions",true)
	feed.restore(settings)
	assert(not feed.questions)
	settings.set_value("classroom","source","t3code")
	feed.restore(settings)
	assert(not feed.questions and feed.action_key() == "t3code_terminal_questions")
	feed.fixture = "unused"
	feed.folders = ["project"]
	var rows := [{"id":"one","linked":true,"prompt":{"token":"new"}}]
	feed.pending_answer = {"id":"one","token":"old","text":"secret","indices":[]}
	assert(feed.poll(1,rows,true).has("changed") and feed.pending_answer.is_empty())
	feed.questions = true
	feed.next_poll = 0
	feed.pending_answer = {"id":"one","token":"new","indices":[0]}
	rows[0].prompt.kind = "question"
	assert(feed.poll(2,rows,true).has("changed") and feed.pending_answer.is_empty())
	feed.pending_answer = {"id":"one","file":true,"token":"missing"}
	assert(feed.poll(2,rows,true).has("changed") and feed.pending_answer.is_empty())
	assert(not feed.worker.is_started())
	var bubble := preload("res://overlay/hover_bubble.gd").new()
	bubble.attach(root)
	var area := Rect2i(0,0,1024,768)
	var info := {"mode":"wait","single":true,"entry":true,"agent":"Demo"}
	bubble.present("Project",Vector2i(880,350),area,1.,info,"Format","one",["PNG","JPG"],["submit"],"first")
	assert(bubble.entry.visible and bubble.links.submit.disabled)
	bubble.choices[0].button_pressed = true
	assert(bubble.checked_indices() == [0])
	bubble.entry.insert_text_at_caret("继续")
	bubble.entry.text_changed.emit()
	assert(bubble.checked_indices().is_empty() and not bubble.links.submit.disabled)
	bubble.entry.text = "/exit"
	bubble.entry.text_changed.emit()
	assert(bubble.links.submit.disabled)
	bubble.present("Project",Vector2i(880,350),area,1.,info,"Format","two",["PNG","JPG"],["submit"],"second")
	assert(bubble.entry.text.is_empty() and bubble.links.submit.disabled)
	var queued := {"mode":"write","kind":"queue","followKey":"a","entry":true,"multiline":false,"agent":"Demo"}
	bubble.present("Project",Vector2i(880,350),area,1.,queued,"Working","one",[],["submit"])
	assert(bubble.entry.visible and bubble.entry.size.y > 0)
	bubble.entry.text = "继续"
	bubble.refresh_entry()
	assert(not bubble.links.submit.disabled)
	bubble.present("Project",Vector2i(880,350),area,1.,queued,"Progress","one",[],["submit"])
	assert(bubble.entry.text == "继续" and not bubble.links.submit.disabled)
	var ready := queued.merged({"kind":"follow","mode":"idle","multiline":true},true)
	bubble.present("Project",Vector2i(880,350),area,1.,ready,"Done","one",[],["submit"],"/verified")
	assert(bubble.entry.text == "继续" and not bubble.links.submit.disabled)
	bubble.present("Project",Vector2i(880,350),area,1.,queued,"Working","one",[],["submit"])
	bubble.entry.text = "另一句"
	bubble.present("Project",Vector2i(880,350),area,1.,queued.merged({"followKey":"b"},true),"Working","one",[],["submit"])
	assert(bubble.entry.text.is_empty() and bubble.links.submit.disabled)
	bubble.clear_content()
	bubble.panel.queue_free()
	print("PASS bubble actions: preferences, expired request, short input and queue input")

func test_completion_leads() -> void:
	var projects := Projects.new()
	var a := seat("a","one")
	var b := seat("b","one")
	var c := seat("c","one")
	c.mode = "idle"
	projects.update([a,b,c])
	projects.choose(a)
	b.merge({"mode":"done","attention":true,"eventId":"first"},true)
	projects.update([a,b,c])
	assert(projects.seats[0] == b and projects.attention_counts.one == 1)
	assert(projects.toggle(0,Vector2.ZERO))
	assert(projects.seats.map(func(s): return s.mode) == ["done","write","idle"])
	a.merge({"mode":"done","attention":true,"eventId":"second"},true)
	projects.update([a,b,c])
	assert(projects.seats.map(func(s): return s.id) == ["b","a","c"])
	assert(projects.seats.map(func(s): return s.mode) == ["done","done","idle"])
	projects.choose(c)
	projects.collapse()
	projects.update([a,b,c])
	assert(projects.seats[0] == c)
	b.eventId = "third"
	projects.update([a,b,c])
	assert(projects.seats[0] == b)
	a.eventId = "fourth"
	b.eventId = "fifth"
	projects.update([a,b,c])
	assert(projects.seats[0] == b)

func test_update_notice() -> void:
	var projects := Projects.new()
	var updates := preload("res://classroom/updates.gd").new()
	updates.current = "0.8.0"
	updates.available = true
	projects.save_preference("update_download",false)
	projects.save_preference("update_notice",{"from":"0.8.0","version":"0.8.1","channel":"beta","state":"available"})
	updates.restore(projects)
	assert(updates.state == "available" and updates.version == "0.8.1" and not updates.retry_download)
	updates.control("update_channel",projects)
	assert(updates.state == "idle" and projects.settings.get_value("classroom","update_notice").is_empty())
	projects.save_preference("update_notice",{"from":"0.8.0","version":"0.8.1","channel":"stable","state":"ready"})
	updates.restore(projects)
	assert(updates.state == "idle")

func test_bubble_direction() -> void:
	var bubble := preload("res://render/status_bubble.gd").new()
	root.add_child(bubble)
	for left in [false,true]:
		bubble.dock_left = left
		bubble.present(false,0.,1.)
		var center := bubble.position
		var tip := Vector2.ZERO
		for point in bubble.bubble_contour():
			if point.y > tip.y:
				tip = point
		assert(tip.x < 0 if left else tip.x > 0)
		bubble.present(false,0.,.1)
		assert((bubble.position.x-center.x)*tip.x > 0)
	bubble.free()

func test_dock() -> void:
	const Overlay := preload("res://overlay/windows_overlay.gd")
	assert(Overlay.display_fps(-1.) == 60 and Overlay.display_fps(0.) == 60)
	assert(Overlay.display_fps(59.94) == 60 and Overlay.display_fps(143.98) == 144)
	var area := Rect2i(-1920,-80,1920,1080)
	var primary := Rect2i(0,0,2560,1440)
	var layout := [primary,area]
	assert(Overlay.drop_position(layout,Vector2i(-1,6),0) == 1)
	assert(Overlay.drop_position(layout,Vector2i(0,6),1) == 0)
	assert(Overlay.match_screen(layout,{"rect":area}) == 1)
	assert(Overlay.match_screen([area,primary],{"rect":area}) == 0)
	assert(Overlay.match_screen([primary],{"rect":area}) == -1)
	var overlay := Overlay.new()
	overlay.restore_dock({"rect":area,"left":true,"vertical":.75},false)
	assert(overlay.left and overlay.vertical == .75)
	overlay.restore_dock({"vertical":3.},false)
	assert(not overlay.left and overlay.vertical == 1.)

func test_minimized() -> void:
	var p := Projects.new()
	p.minimized = true
	var seats := []
	for mode in ["idle","write","done","error","wait"]:
		var member := seat(mode,mode)
		member.mode = mode
		member.attention = mode in ["wait","error","done"]
		seats.append(member)
	p.update(seats)
	assert(p.delegate_id == "wait" and p.seats.size() == 1)
	p.locked_id = "write"
	p.rebuild()
	assert(p.delegate_id == "write")
	p.locked_id = ""
	p.rebuild()
	assert(p.delegate_id == "wait")
	for expected in ["error","done","write","idle",""]:
		seats.pop_back()
		p.update(seats)
		assert(p.delegate_id == expected)
	var first := seat("a","x")
	var second := seat("b","x")
	first.mode = "wait"
	second.mode = "wait"
	first.attention = true
	second.attention = true
	p.event_order = {"a":{"order":2},"b":{"order":1}}
	p.choose(first)
	p.update([first,second])
	assert(p.delegate_id == "b" and p.chosen_leads.x == "a")
	p.update([second,first])
	assert(p.delegate_id == "b")
	second.linked = false
	p.update([second,first])
	assert(p.delegate_id == "a")
