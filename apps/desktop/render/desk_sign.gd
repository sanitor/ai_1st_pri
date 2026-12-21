extends MeshInstance3D

# In desk coordinates the outer faces of the front legs are at ±1.859.
const HALF := Vector3(1.81,.435,.135)
const CENTER := Vector3(0,1.91,2.54)
const ROUND := .117
static var board: ArrayMesh
var caption := Label3D.new()
var hit := Rect2()
var text := ""

static func make_board() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var core := HALF-Vector3.ONE*ROUND
	# Sample only the fillets and the four corners of each flat face.
	var cuts := [-1.,-.6,-.25,0.,0.,.25,.6,1.]
	for axis in 3:
		var u := (axis+1)%3
		var v := (axis+2)%3
		for side in [-1.,1.]:
			var start := (axis*2+int(side>0))*64
			for j in 8:
				for i in 8:
					var p := Vector3.ZERO
					p[axis] = side*HALF[axis]
					p[u] = (-core[u] if i < 4 else core[u])+cuts[i]*ROUND
					p[v] = (-core[v] if j < 4 else core[v])+cuts[j]*ROUND
					var nearest := p.clamp(-core,core)
					var n := (p-nearest).normalized()
					surface.set_normal(n)
					surface.add_vertex(nearest+n*ROUND)
					if i and j:
						var k := start+j*8+i
						for index in ([k-9,k-1,k,k-9,k,k-8] if side>0 else [k-9,k,k-1,k-9,k-8,k]):
							surface.add_index(index)
	return surface.commit()

func setup(font: Font) -> void:
	if not board:
		board = make_board()
	mesh = board
	var wood := ShaderMaterial.new()
	wood.shader = preload("res://render/desk_sign.gdshader")
	material_override = wood
	caption.font = font
	caption.font_size = 72
	caption.outline_size = 2
	caption.outline_modulate = Color("633414")
	caption.modulate = Color("633414")
	caption.position.z = HALF.z+.008
	caption.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(caption)
	hide()

# Keep the lettering at a constant desktop size. At the smallest zoom the
# available wood narrows, so shorten names instead of compressing the glyphs.
const WIDTH := 82.
const HEIGHT := 19.
const TYPE_SIZE := 12.
var last_width := 0.
var compact_text := ""

func display(value: String, alert := false, compact := "") -> void:
	material_override.set_shader_parameter("alert",alert)
	if text != value or compact_text != compact:
		text = value
		compact_text = compact
		last_width = 0.
		fit_caption(WIDTH)
	show()

func fit_caption(width: float) -> void:
	if absf(width-last_width) < .1:
		return
	last_width = width
	var s := text.replace("\n"," ").replace("\r"," ").left(32)
	var px := caption.font_size
	var font := caption.font
	var limit := (width-5.)*px/TYPE_SIZE
	if not compact_text.is_empty() and font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > limit:
		s = compact_text.replace("\n"," ").replace("\r"," ").left(32)
	while s.length()>1 and font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > limit:
		s = s.left(-2)+"…"
	caption.text = s
	caption.pixel_size = TYPE_SIZE/px*(2.*HALF.y/HEIGHT)
	caption.scale.x = (HEIGHT/HALF.y)/(width/HALF.x)

func follow(student: Node3D, camera: Camera3D, ui_scale: float) -> void:
	var mount := student.global_transform.translated_local(CENTER)
	var left := camera.unproject_position(mount*Vector3(-HALF.x,0,HALF.z))
	var right := camera.unproject_position(mount*Vector3(HALF.x,0,HALF.z))
	var natural := maxf(1.,right.x-left.x)
	var width := minf(WIDTH*ui_scale,natural*1.12)
	var sx := width/natural
	var sy := HEIGHT*ui_scale*HALF.x/(natural*HALF.y)
	# Keep the upper edge attached to the underside of the desktop.
	mount = mount.translated_local(Vector3.UP*HALF.y*(1.-sy))
	global_transform = mount.scaled_local(Vector3(sx,sy,1.))
	fit_caption(width/ui_scale)
	var top := camera.unproject_position(to_global(Vector3(-HALF.x,HALF.y,HALF.z)))
	var bottom := camera.unproject_position(to_global(Vector3(HALF.x,-HALF.y,HALF.z)))
	hit = Rect2(top,bottom-top)

func get_rect() -> Rect2:
	return hit
