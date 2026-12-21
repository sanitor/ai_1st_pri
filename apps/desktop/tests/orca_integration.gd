extends RefCounted

# Exercise only this study's input signal. No cursor moves or OS input injection.
func press(study, x: float, y: float) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = Vector2(study.root.size)*Vector2(x,y)
	study.root.window_input.emit(event)

func settle(live) -> void:
	var timeout := Time.get_ticks_msec()+12000
	while live.feed.worker.is_started() or live.feed.pending_focus != "" or live.feed.next_poll == 0:
		assert(Time.get_ticks_msec() < timeout,"mock child timed out")
		await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw

func run(study, live) -> void:
	assert(live.feed.bridge.ends_with("orca_fixture.cjs") and not live.feed.fixture.is_empty())
	study.overlay.test_distance = 256
	await settle(live)
	assert(not live.online and live.rows.is_empty() and live.feed.next_poll > Time.get_ticks_msec())
	# Simulate opening Orca later. Only the production timer can start this poll.
	live.feed.fixture = "initial"
	var deadline := Time.get_ticks_msec()+12000
	while not live.online:
		assert(Time.get_ticks_msec()<deadline,"cold start never reconnected")
		await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	assert(live.online and live.visible_rows.size() == 3)
	print("PASS cold start: automatic reconnect without a forced poll")
	var b = live.visible_rows[1].id
	press(study,.01,.34)
	assert(live.feed.pending_focus.is_empty(),"transparent corner intercepted")
	press(study,.5,.77)
	assert(live.feed.pending_focus.is_empty(),"unlinked role opened")
	# Start a poll, then click while it is in flight. B remains selected
	# even when the next snapshot arrives in reverse order.
	live.feed.fixture = "retry"
	live.feed.next_poll = 0
	live.poll(study,Time.get_ticks_msec())
	press(study,.5,.44)
	assert(live.feed.pending_focus == b)
	press(study,.5,.11)
	assert(live.feed.pending_focus == b,"second click replaced the pending seat")
	await settle(live)
	assert(live.message == "已定位" and live.visible_rows[1].id == b)
	live.feed.fixture = "mismatch"
	press(study,.5,.44)
	await settle(live)
	assert(live.message == "定位失败")
	live.feed.fixture = "removed"
	live.feed.next_poll = 0
	live.poll(study,Time.get_ticks_msec())
	press(study,.5,.44)
	assert(live.feed.pending_focus == b)
	await settle(live)
	assert(live.message == "会话已变更" and live.rows.size() == 3)
	live.feed.fixture = "offline"
	live.feed.next_poll = 0
	await settle(live)
	assert(not live.online and live.rows.size() == 3)
	press(study,.5,.11)
	assert(live.feed.pending_focus.is_empty())
	live.feed.fixture = "initial"
	live.feed.next_poll = 0
	await settle(live)
	assert(live.online and live.rows.size() == 3)
	live.feed.next_poll = 0
	live.poll(study,Time.get_ticks_msec())
	assert(live.feed.worker.is_started())
	live.feed.invalidate()
	live.feed.source = "t3code"
	await settle(live)
	assert(not live.online and live.feed.reason == "folders")
	print("PASS isolated Orca: alpha, click, stale handle retry, duplicate click, mismatch, removal, offline and reconnect")
	study.quit()
