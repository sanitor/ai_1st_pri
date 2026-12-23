extends RefCounted

# No CLI or terminal commands. Exercise the same input and pose paths as live mode.
func run(study, live, path: String) -> void:
	var seats := []
	var modes := ["write","wait","done","error","idle","error","done","idle","write","wait","wait"]
	var limit: int = live.row_limit
	var expanded: bool = OS.get_cmdline_user_args().has("--grid")
	var count := 2*limit+1 if expanded else maxi(11,limit+1)
	for j in count:
		var mode = modes[j%modes.size()]
		seats.append({"id":str(seats.size()),"workspace":"Demo","agent":"Demo",
			"mode":mode,"linked":seats.size() < count-1})
	live.accept(study,seats)
	study.overlay.test_distance = 256
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	for i in 54:
		live.tick(study,1./30.)
		await RenderingServer.frame_post_draw
	assert(live.compact == (not expanded))
	assert(study.overlay.columns == (2 if expanded else 1))
	assert(live.visible_rows.size() == (2*limit if expanded else limit))
	if limit > 1:
		var seam := Vector2(study.root.size.x*(.75 if expanded else .5), study.overlay.row_step+study.overlay.seat_height*.11)
		assert(live.seat_at(study,seam) == 1)
		seam.x += study.root.size.x*.25/study.overlay.columns
		assert(live.seat_at(study,seam) == 0)
	var first_width: int = study.root.size.x
	var size := Vector2(study.root.size)
	var right := .75 if expanded else .5
	for i in live.page_size:
		var x := right if i < limit else .25
		event.position = Vector2(size.x*x,(i%limit)*study.overlay.row_step+study.overlay.seat_height*.32)
		live.click(study,event)
		assert(live.feed.pending_focus == str(i),"Wrong terminal for seat %d"%i)
		live.feed.pending_focus = ""
		if i >= limit:
			event.shift_pressed = true
			live.click(study,event)
			event.shift_pressed = false
			assert(live.feed.pending_focus.is_empty())
	live.until = 0
	for frame in 5:
		live.tick(study,1./30.)
		await RenderingServer.frame_post_draw
	for i in live.page_size:
		var mode = seats[i].mode
		assert(live.bubbles[i].visible == (mode in ["done","error","wait"]))
		if live.bubbles[i].visible:
			assert(live.bubbles[i].is_error == (mode == "error"))
			if expanded:
				assert((live.bubbles[i].position.x < size.x*.5) == (i >= limit))
	if expanded:
		assert(study.classmates[0][0].buns.visible != study.classmates[limit][0].buns.visible)
	if study.root.get_texture().get_image().save_png(path) != OK:
		study.quit(1)
		return
	var saved = live.poses.duplicate(true)
	seats.reverse()
	live.accept(study,seats)
	assert(live.poses == saved and live.visible_rows[0].id == "0")
	live.online = false
	for frame in 60:
		live.tick(study,1./30.)
		await RenderingServer.frame_post_draw
	for i in live.page_size:
		assert(live.bubbles[i].visible and live.bubbles[i].sleeping)
	live.click(study,event)
	assert(live.feed.pending_focus.is_empty())
	live.online = true
	for frame in 60:
		live.tick(study,1./30.)
		await RenderingServer.frame_post_draw
	assert(not live.bubbles[0].visible)
	event.button_index = MOUSE_BUTTON_MIDDLE
	if expanded:
		event.ctrl_pressed = true
		live.click(study,event)
		live.tick(study,1./30.)
		await RenderingServer.frame_post_draw
		assert(live.compact and live.page == 1 and live.visible_rows[0].id == str(limit))
		assert(study.classmates[0][0].buns.visible != live.default_blue)
		live.click(study,event)
		assert(not live.compact and live.page == 0)
		event.ctrl_pressed = false
	live.click(study,event)
	assert(live.page == 1 and live.visible_rows[0].id == str(live.page_size))
	if not expanded:
		assert(study.root.size.x == first_width and study.overlay.columns == 1)
		for extra_page in count:
			if not live.visible_rows.back().linked: break
			live.click(study,event)
		assert(study.root.size.x == first_width and study.overlay.columns == 1)
	for frame in 31:
		live.tick(study,1./30.)
	await RenderingServer.frame_post_draw
	assert(live.online and not live.visible_rows.back().linked)
	var lost = live.bubbles[live.visible_rows.size()-1]
	assert(lost.visible and lost.sleeping)
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = Vector2(study.root.size.x*.5,(live.visible_rows.size()-1)*study.overlay.row_step+study.overlay.seat_height*.32)
	live.click(study,event)
	assert(live.feed.pending_focus.is_empty())
	if not expanded:
		study.overlay.zoom(-3)
		live.tick(study,1./30.)
		await RenderingServer.frame_post_draw
		var fit: int = study.overlay.row_capacity()
		assert(live.row_limit == fit and study.overlay.columns == 1)
		assert(study.root.size.y <= study.overlay.last_area.size.y)
		print("FIT capacity=",fit," seats=",live.visible_rows.size()," page=",live.page)
		if fit >= seats.size():
			assert(live.visible_rows.size() == seats.size() and live.page == 0)
			assert(study.root.size.y == study.overlay.seat_height+study.overlay.row_step*(seats.size()-1))
			if OS.get_cmdline_user_args().has("--fit-save"):
				for frame in 35:
					live.tick(study,1./30.)
					await RenderingServer.frame_post_draw
				var args := OS.get_cmdline_user_args()
				var saved_image := study.root.get_texture().get_image() as Image
				assert(saved_image.save_png(args[args.find("--fit-save")+1]) == OK)
		live.accept(study,seats.slice(0,mini(fit,seats.size())))
		event.button_index = MOUSE_BUTTON_MIDDLE
		live.click(study,event)
		assert(live.page == 0 and live.visible_rows.size() == live.rows.size())
		study.overlay.zoom(3)
		assert(live.row_limit == limit and study.overlay.columns == 1)
	live.accept(study,[seats.back()])
	event.button_index = MOUSE_BUTTON_MIDDLE
	live.click(study,event)
	assert(live.feed.pending_focus.is_empty())
	live.accept(study,[])
	live.tick(study,1./30.)
	assert(live.visible_rows.is_empty() and live.page == 0)
	print("PASS live replay: poses, order, offline, pagination, click identity, outfits, unlinked and empty")
	study.quit()
