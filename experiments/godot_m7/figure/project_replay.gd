extends RefCounted

func render(study,live,n: int) -> void:
	for i in n:
		live.tick(study,1./30.)
		await RenderingServer.frame_post_draw

func run(study,live,path: String) -> void:
	var projects = live.projects
	var file := "user://m7-replay-%d.cfg"%OS.get_process_id()
	projects.path = file
	study.overlay.test_distance = 256
	var seats := []
	var names := ["Notebook","小课堂","Sketch","Notebook","Lab","Archive"]
	for i in 11:
		var p := i if i < 6 else 1
		var mode = ["write","write","idle","error","done","wait","wait","done","error","write","idle"][i]
		seats.append({"id":str(i),"projectId":"p"+str(p),"projectName":names[p],
			"workspace":"fixture","agent":"demo","mode":mode,"linked":true,"attention":i==6})
	live.accept(study,seats)
	await render(study,live,40)
	assert(projects.groups.size() == 6 and live.visible_rows[1].id == "6")
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = Vector2(study.root.size)*Vector2(.5,.26)
	live.click(study,event)
	assert(projects.expanded == "p1" and live.pending_focus.is_empty())
	await render(study,live,40)
	assert(projects.width == 5 and live.visible_rows.size() == 9)
	assert(live.seat_at(study,Vector2(2,2)) == -1)
	var size := Vector2(study.root.size)
	event.position = size*Vector2(.7,.26)
	event.ctrl_pressed = true
	live.click(study,event)
	event.ctrl_pressed = false
	event.shift_pressed = true
	live.click(study,event)
	event.shift_pressed = false
	assert(live.pending_focus.is_empty())
	var prefs := ConfigFile.new()
	var result := prefs.load(file)
	assert(result == OK)
	projects.settings = prefs
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	projects.path = ""
	assert(projects.appearance(seats[1],live.default_blue) == [not live.default_blue,not live.default_blue])
	assert(projects.appearance(seats[6],live.default_blue) == [not live.default_blue,live.default_blue])
	assert(projects.appearance(seats[0],live.default_blue) == [live.default_blue,live.default_blue])
	for index in [0,3,4]:
		projects.change(seats[index],false,live.default_blue)
	projects.change(seats[3],true,live.default_blue)
	assert(projects.appearance(seats[0],live.default_blue)[0] == live.default_blue)
	var next := seats.duplicate(true)
	next[6].attention = false
	next[1].attention = true
	next.reverse()
	live.accept(study,next)
	await render(study,live,15)
	assert(projects.pinned == "6" and live.visible_rows[1].id == "6")
	if study.root.get_texture().get_image().save_png(path) != OK:
		study.quit(1)
		return
	for i in 5:
		event.position = size*Vector2((4.5-i)/5.,.26)
		live.click(study,event)
		assert(live.pending_focus == ["6","1","7","8","9"][i])
		live.pending_focus = ""
	event.button_index = MOUSE_BUTTON_MIDDLE
	live.click(study,event)
	await render(study,live,4)
	assert(projects.width == 2 and live.visible_rows[2].id == "10")
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = projects.signs[1].get_rect().get_center()
	live.click(study,event)
	assert(projects.expanded == "" and live.visible_rows[1].id == "1")
	event.button_index = MOUSE_BUTTON_MIDDLE
	live.click(study,event)
	await render(study,live,3)
	assert(projects.page == 1 and live.visible_rows[0].id == "5")
	live.accept(study,[])
	await render(study,live,2)
	assert(live.visible_rows.is_empty())
	print("PASS projects: priority, pinned identity, exact clicks, styles, save/reload, member and project pages")
	study.quit()
