extends RefCounted

# Keep the native drag region separate from buttons and preview rotation.
static func add_title_bar(panel: Window, page: Control) -> Control:
	var bar := Control.new()
	bar.name = "TitleDrag"
	bar.mouse_default_cursor_shape = Control.CURSOR_MOVE
	bar.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			panel.start_drag()
	)
	page.add_child(bar)
	return bar

# Position native windows in desktop coordinates, independent of the seat column.
static func center(panel: Window, screen: int) -> Vector2i:
	var midpoint := DisplayServer.screen_get_position(screen)+DisplayServer.screen_get_size(screen)/2
	var area := DisplayServer.screen_get_usable_rect(screen)
	return (midpoint-panel.size/2).clamp(area.position,area.end-panel.size)

static func show_centered(panel: Window, root: Window, gnome_bridge := false) -> void:
	var screen := root.current_screen
	var pos := center(panel,screen)
	panel.position = pos
	panel.show()
	# Windows may adjust the native size as the HWND crosses a DPI boundary.
	pos = center(panel,screen)
	panel.position = pos
	if gnome_bridge:
		preload("res://overlay/windows_overlay.gd").place_via_gnome(panel,pos,true,false)
