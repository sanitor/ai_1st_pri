extends RefCounted

# Keep a common canvas for the controls, portrait editor and their hit regions.
# Font sizes compensate for the smaller window, preserving desktop text size.
const SCALE := 0.75
const BODY := roundi(preload("res://render/desk_sign.gd").TYPE_SIZE / SCALE)
const TITLE := BODY + roundi(3. / SCALE)

# Fixed-coordinate demo captures use the design canvas even on Retina screens.
static func capture_canvas(panel: Window) -> Image:
	var image := panel.get_texture().get_image()
	var canvas := panel.content_scale_size
	if image.get_size() != canvas:
		image.resize(canvas.x,canvas.y,Image.INTERPOLATE_LANCZOS)
	return image
