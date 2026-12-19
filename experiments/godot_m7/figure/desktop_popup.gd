extends RefCounted

# Position native windows in desktop coordinates, independent of the seat column.
static func center(panel: Window, screen: int) -> Vector2i:
	var midpoint := DisplayServer.screen_get_position(screen)+DisplayServer.screen_get_size(screen)/2
	var area := DisplayServer.screen_get_usable_rect(screen)
	return (midpoint-panel.size/2).clamp(area.position,area.end-panel.size)

static func show_centered(panel: Window, root: Window) -> void:
	var screen := root.current_screen
	panel.position = center(panel,screen)
	panel.show()
	# Windows may adjust the native size as the HWND crosses a DPI boundary.
	panel.position = center(panel,screen)
