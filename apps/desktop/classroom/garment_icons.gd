extends RefCounted

# Small, color-matched garment illustrations for the uniform picker.
const SHIRT := '<path d="M24 9 12 14 3 30l12 7 4-7v25h34V30l4 7 12-7-9-16-12-5z"/>'
const FOLD := '<path d="M24 9h24L36 23z" fill="#fff4de"/><path d="M24 9l-3 16 10-4 5 4 5-4 10 4-3-16-12 12z"/><path d="M36 25v18" fill="none"/>'
const BOW := '<path fill="#fff4de" d="M23 9h26q7 20-13 13Q16 29 23 9z"/><path fill="#d95641" d="M36 22q-15-12-10 5l10-3 10 3q5-17-10-5z"/>'
const PANTS := '<path d="M17 7h38l4 48H40l-4-25-4 25H13z"/><path d="M17 15h38M26 15q0 9-10 10m30-10q0 9 10 10M36 15v8" fill="none"/>'
const SHOE := '<path d="M10 44V21q9-8 15 0l7 3 6-5 10 11q16 4 16 14z"/><path fill="#fff4de" d="M10 42h54v7H10z"/><path d="M38 26l-6 5m12 0-5 5" stroke="#fff4de"/>'

static func make(shape: int, tint: String, width: int) -> ImageTexture:
	var body: String = [SHIRT+FOLD,SHIRT+BOW,PANTS,SHOE][shape]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="72" height="62"><g fill="#%s" stroke="#583122" stroke-linejoin="round" stroke-linecap="round" stroke-width="2.4">%s</g></svg>'%[tint,body]
	var image := Image.new()
	assert(width > 0)
	var error := image.load_svg_from_string(svg,width/72.)
	if error != OK:
		push_error("Could not draw garment icon")
		return null
	return ImageTexture.create_from_image(image)
