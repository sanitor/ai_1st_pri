extends Window

# A single frozen classroom frame, never a screenshot of the desktop.
var ghost := TextureRect.new()
var frame := Panel.new()
var origin_left := false

func attach(root: Window) -> void:
	visible = false
	force_native = true
	title = "AI First Pri · Dock preview"
	borderless = true
	transparent = true
	transparent_bg = true
	unfocusable = true
	always_on_top = true
	mouse_passthrough = true
	min_size = Vector2i.ONE
	initial_position = Window.WINDOW_INITIAL_POSITION_ABSOLUTE
	root.add_child(self)
	disable_3d = true
	ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	# Only the silhouette is mirrored when switching edges.
	var silhouette := ShaderMaterial.new()
	silhouette.shader = Shader.new()
	silhouette.shader.code = """
		shader_type canvas_item;
		void fragment() {
			COLOR = vec4(0.10, 0.26, 0.24, COLOR.a * 0.48);
		}
	"""
	ghost.material = silhouette
	for item in [ghost,frame]:
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(item)
		item.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func capture(root: Window, left: bool) -> void:
	origin_left = left
	var image := root.get_texture().get_image()
	if image:
		ghost.texture = ImageTexture.create_from_image(image)

func present(rect: Rect2i, left: bool, scale_factor: float) -> void:
	if not visible or size != rect.size or ghost.flip_h != (left != origin_left):
		ghost.flip_h = left != origin_left
		var style := StyleBoxFlat.new()
		style.bg_color = Color("2c967529")
		style.border_color = Color("7cf7c6ce")
		style.set_border_width_all(maxi(1,roundi(1.5*scale_factor)))
		style.set_corner_radius_all(roundi(12.*scale_factor))
		style.shadow_color = Color("12382c77")
		style.shadow_size = roundi(4.*scale_factor)
		frame.add_theme_stylebox_override("panel",style)
		size = rect.size
	if not visible or position != rect.position:
		position = rect.position
		if not visible:
			show()

func clear() -> void:
	hide()
	ghost.texture = null
