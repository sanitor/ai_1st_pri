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
	test_initial_styles()
	var projects := Projects.new()
	projects.setup(root,ThemeDB.fallback_font,"")
	var a := seat("a","one")
	var b := seat("b","one")
	var c := seat("c","two")
	projects.update([a,b,c])
	# The nameplate is real relief attached under the top and within the outer edges of the legs.
	var board = projects.signs[0]
	var size: Vector3 = board.mesh.get_aabb().size
	assert(size.x > 3.5 and size.x < 2.*(1.644+.43/2.) and size.z > .2)
	assert(Board.CENTER.y+size.y/2. <= 2.586-.499/2.+.012)
	assert(Board.CENTER.z+size.z/2. > 2.45+.105/2.)
	board.display("long project ".repeat(30))
	assert(board.caption.text.ends_with("…"))
	assert(board.caption.font.get_string_size(board.caption.text,HORIZONTAL_ALIGNMENT_LEFT,-1,board.caption.font_size).x*board.caption.pixel_size <= size.x)
	# A normal click is routed to the agent even in a closed multi-member row.
	board.hit = Rect2(65,122,60,18)
	assert(not projects.toggle(0,Vector2(82,63)) and projects.expanded.is_empty())
	assert(projects.toggle(0,board.hit.get_center()))
	assert(projects.expanded == "one" and projects.pinned == "a")
	assert(not projects.on_collapse_sign(1,board.hit.get_center()))
	assert(projects.on_collapse_sign(0,board.hit.get_center()))
	projects.collapse()
	projects.rebuild()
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
	editor.back.connect(func(): events.append("settings"))
	editor.saved.connect(func(id,look): events.append([id,look]))
	editor.target = "a"
	editor.look = {"eyes":2}
	editor.select("cancel")
	assert(events == ["settings"] and editor.target.is_empty() and not editor.visible)
	editor.target = "b"
	editor.select("save")
	editor.look.eyes = 4
	assert(events == ["settings",["b",{"eyes":2}],"settings"])
	editor.free()
	var controls := Controls.new()
	for width in [68,136,204,320]:
		var span := preload("res://study.gd").FRONT_VIEW.z
		var edge: float = width*(.5+Live.RIGHT_SHIFT)+2.11*roundi(width*180./136.)/span
		assert(edge < width and edge >= width*.97)
		for columns in [1,2,5]:
			controls.layout_tools(width*columns,width,roundi(width*180./136.),2)
			assert(controls.gear.position.y == controls.exit_button.position.y)
			assert(controls.gear.end.x < controls.exit_button.position.x)
			assert(controls.exit_button.end.x < width*columns and controls.exit_button.end.x > width*(columns-.06))
			assert(controls.exit_button.end.y < roundi(width*180./136.*.16))
			assert(controls.pages.end.x < controls.gear.position.x)
			assert(controls.hit(controls.gear.get_center()) == "gear")
			assert(controls.hit(controls.exit_button.get_center()) == "quit")
			assert(controls.hit(controls.pages.get_center()) == "next")
			controls.layout_tools(width*columns,width,180,1)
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
	controls.page.free()
	controls.panel.free()
	controls.free()
	print("PASS desktop unit: 3D desk geometry, routing, controls, selection and project outfits")
	quit()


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
