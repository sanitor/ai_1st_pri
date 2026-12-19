extends RefCounted

# No CLI or terminal commands. Exercise the same input and pose paths as live mode.
func run(study, live, path: String) -> void:
	var seats := []
	for mode in ["write","wait","done","error","idle","error","done","idle","write","wait","wait"]:
		seats.append({"id":str(seats.size()),"workspace":"Demo","agent":"Demo",
			"mode":mode,"linked":seats.size() < 10})
	live.accept(study,seats)
	study.overlay.test_distance = 256
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	for i in 54:
		live.tick(study,1./30.)
		await RenderingServer.frame_post_draw
	var expanded: bool = not live.compact
	var size := Vector2(study.root.size)
	var right := .75 if expanded else .5
	for i in live.page_size:
		var x := right if i < 5 else .25
		event.position = size*Vector2(x,(i%5+.32)/5.)
		live.click(study,event)
		assert(live.pending_focus == str(i),"Wrong terminal for seat %d"%i)
		live.pending_focus = ""
		if i >= 5:
			event.shift_pressed = true
			live.click(study,event)
			event.shift_pressed = false
			assert(live.pending_focus.is_empty())
	live.until = 0
	for frame in 5:
		live.tick(study,1./30.)
		await RenderingServer.frame_post_draw
	assert(live.bubbles[2].visible and live.bubbles[3].visible)
	assert(not live.bubbles[2].is_error and live.bubbles[3].is_error)
	assert(not live.bubbles[0].visible and not live.bubbles[4].visible)
	if expanded:
		assert(live.bubbles[5].visible and live.bubbles[6].visible)
		assert(live.bubbles[5].position.x < size.x*.5 and live.bubbles[2].position.x > size.x*.5)
		assert(study.classmates[0][0].buns.visible != study.classmates[5][0].buns.visible)
	if study.root.get_texture().get_image().save_png(path) != OK:
		study.quit(1)
		return
	var saved = live.poses.duplicate(true)
	seats.reverse()
	live.accept(study,seats)
	assert(live.poses == saved and live.visible_rows[0].id == "0")
	live.online = false
	live.click(study,event)
	assert(live.pending_focus.is_empty())
	live.online = true
	event.button_index = MOUSE_BUTTON_MIDDLE
	if expanded:
		event.ctrl_pressed = true
		live.click(study,event)
		live.tick(study,1./30.)
		await RenderingServer.frame_post_draw
		assert(live.compact and live.page == 1 and live.visible_rows[0].id == "5")
		assert(study.classmates[0][0].buns.visible != live.default_blue)
		live.click(study,event)
		assert(not live.compact and live.page == 0)
		event.ctrl_pressed = false
	live.click(study,event)
	assert(live.page == 1 and live.visible_rows[0].id == str(live.page_size))
	if not expanded:
		live.click(study,event)
	live.tick(study,1./30.)
	await RenderingServer.frame_post_draw
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = Vector2(study.root.size)*Vector2(.5,.32)
	live.click(study,event)
	assert(live.pending_focus.is_empty())
	live.accept(study,[seats.back()])
	event.button_index = MOUSE_BUTTON_MIDDLE
	live.click(study,event)
	assert(live.pending_focus.is_empty())
	live.accept(study,[])
	live.tick(study,1./30.)
	assert(live.visible_rows.is_empty() and live.page == 0)
	print("PASS live replay: poses, order, offline, pagination, click identity, outfits, unlinked and empty")
	study.quit()
