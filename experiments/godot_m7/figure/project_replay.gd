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
	for i in range(6,live.row_limit+1):
		var extra: Dictionary = seats[0].duplicate()
		extra.id = "extra"+str(i)
		extra.projectId = "p"+str(i)
		extra.projectName = "Demo "+str(i)
		seats.append(extra)
	live.accept(study,seats)
	await render(study,live,40)
	assert(not projects.pager.visible)
	assert(projects.groups.size() == maxi(6,live.row_limit+1) and live.visible_rows[1].id == "6")
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	var hit_y: float = study.overlay.row_step+study.overlay.seat_height*.32
	event.position = Vector2(study.root.size.x*.5,hit_y)
	live.click(study,event)
	assert(projects.expanded == "p1" and live.pending_focus.is_empty())
	await render(study,live,40)
	assert(projects.width == 5 and live.visible_rows.size() == live.row_limit+4)
	assert(live.seat_at(study,Vector2(2,2)) == -1)
	var size := Vector2(study.root.size)
	event.position = Vector2(size.x*.7,hit_y)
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
	next[10].attention = true
	next.reverse()
	live.accept(study,next)
	await render(study,live,15)
	assert(projects.pinned == "6" and live.visible_rows[1].id == "6")
	assert(projects.pager.visible and projects.pager.text == "!  1/2  ›")
	study.overlay.test_point = Vector2(.7,hit_y/size.y)
	await render(study,live,3)
	assert(live.label.visible and live.label.text == "1/6  工作中 · 2人待关注\ndemo · fixture")
	assert(live.label.get_rect().end.y < projects.pager.position.y and Vector2(study.root.size) == size)
	live.next_poll = Time.get_ticks_msec()+5000
	live.online = false
	await render(study,live,2)
	assert(projects.pager.text == "1/2  ›" and live.label.text == "已离线")
	live.online = true
	await render(study,live,2)
	if study.root.get_texture().get_image().save_png(path) != OK:
		study.quit(1)
		return
	study.overlay.test_point = Vector2(-1,-1)
	await render(study,live,2)
	assert(not live.label.visible)
	for i in 5:
		event.position = Vector2(size.x*(4.5-i)/5.,hit_y)
		live.click(study,event)
		assert(live.pending_focus == ["6","1","7","8","9"][i])
		live.pending_focus = ""
	event.position = projects.pager.get_rect().get_center()
	live.click(study,event)
	await render(study,live,4)
	assert(live.pending_focus.is_empty() and projects.pager.text == "!  2/2  ›")
	next.reverse()
	next[1].attention = false
	live.accept(study,next)
	await render(study,live,2)
	assert(projects.pager.text == "2/2  ›")
	event.button_index = MOUSE_BUTTON_MIDDLE
	for expected in [0,1]:
		live.click(study,event)
		await render(study,live,4)
		assert(projects.member_page == expected and projects.pinned == "6")
	assert(projects.width == 2 and live.visible_rows[2].id == "10")
	var reduced := next.duplicate()
	reduced.remove_at(9)
	live.accept(study,reduced)
	await render(study,live,4)
	assert(not projects.pager.visible and projects.member_page == 0)
	assert(not projects.turn(true) and projects.pinned == "6")
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = projects.signs[1].get_rect().get_center()
	live.click(study,event)
	assert(projects.expanded == "" and live.visible_rows[1].id == "10")
	await render(study,live,2)
	assert(not projects.pager.visible)
	event.button_index = MOUSE_BUTTON_MIDDLE
	live.click(study,event)
	await render(study,live,3)
	assert(projects.page == 1 and live.visible_rows[0].projectId == projects.groups.keys()[live.row_limit])
	live.accept(study,[])
	await render(study,live,2)
	assert(live.visible_rows.is_empty())
	assert(live.label.text == "暂无会话" and live.label.position.y >= 0)
	print("PASS projects: priority, pinned identity, exact clicks, styles, save/reload, member and project pages")
	study.quit()
