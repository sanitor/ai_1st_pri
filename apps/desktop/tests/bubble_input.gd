extends RefCounted

static func click(bubble, control: Control, button := MOUSE_BUTTON_LEFT) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = control.get_global_rect().get_center()
		event.button_index = button
		event.pressed = down
		bubble.panel.push_input(event,true)

static func select_first_words(bubble) -> void:
	var press := InputEventMouseButton.new()
	press.position = bubble.body.global_position+Vector2(2,bubble.pixels*.6)
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	bubble.panel.push_input(press,true)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.relative = Vector2(bubble.pixels*4,0)
	motion.position = press.position+motion.relative
	bubble.panel.push_input(motion,true)
	var release := press.duplicate() as InputEventMouseButton
	release.position = motion.position
	release.pressed = false
	bubble.panel.push_input(release,true)

static func enter(bubble, alt := false, echo := false) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = KEY_ENTER
	event.echo = echo
	event.alt_pressed = alt
	bubble.panel.push_input(event,true)
