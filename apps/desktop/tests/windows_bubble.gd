# Run with a visible Windows desktop. The viewport alone cannot detect stale
# native frames. Sample only our synthetic bubble and never persist the screen.
extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.unfocusable = true
	root.always_on_top = true
	root.transparent = true
	root.borderless = true
	root.mouse_passthrough = true
	var bubble := preload("res://overlay/hover_bubble.gd").new()
	bubble.attach(root)
	var area := DisplayServer.screen_get_usable_rect()
	var anchor := area.get_center()+Vector2i(mini(450,area.size.x/2-10),0)
	var header := {"mode":"idle","agent":"Demo","count":"0/1","kind":"follow","entry":true}
	for i in 4:
		for frame in 18:
			if i == 0:
				bubble.present("Demo",anchor,area,1.5,{"mode":"idle","agent":"Demo","count":"0/1"},"","short",[],["focus"])
			else:
				var reply := "Test reply. ".repeat(2 if i == 1 else 160)
				bubble.present("Demo",anchor,area,1.5,header,reply,"long",[],["submit","focus"],"verified")
			await process_frame
			if i >= 2 and frame == 6:
				var mouse := InputEventMouseButton.new()
				mouse.position = bubble.entry.get_global_rect().get_center()
				mouse.button_index = MOUSE_BUTTON_LEFT
				mouse.pressed = true
				bubble.panel.push_input(mouse,true)
				mouse.pressed = false
				bubble.panel.push_input(mouse,true)
			if i >= 2 and frame == 11:
				var key := InputEventKey.new()
				key.keycode = KEY_A
				key.unicode = 97
				key.pressed = true
				bubble.panel.push_input(key,true)
		if i == 0:
			continue
		if i >= 2:
			assert(bubble.panel.has_focus() and bubble.entry.has_focus())
			assert(bubble.entry.text == "a".repeat(i-1) and not bubble.links.submit.disabled)
		else:
			assert(not bubble.panel.has_focus())
		var panel := bubble.panel
		var actual := DisplayServer.screen_get_image_rect(Rect2i(panel.position,panel.size))
		var expected := panel.get_texture().get_image()
		for control in [bubble.entry,bubble.links.submit]:
			var rect := Rect2i(control.get_global_rect()).grow(-3)
			var mismatch := 0
			for y in range(rect.position.y,rect.end.y):
				for x in range(rect.position.x,rect.end.x):
					var delta := actual.get_pixel(x,y)-expected.get_pixel(x,y)
					if absf(delta.r)+absf(delta.g)+absf(delta.b) > 0.12:
						mismatch += 1
			# Allow a blinking caret between the two samples.
			assert(mismatch < 80,"Stale desktop bubble at step %d (%d pixels)" % [i,mismatch])
	print("PASS Windows bubble: resize, native focus, typing, visible submit")
	quit()

