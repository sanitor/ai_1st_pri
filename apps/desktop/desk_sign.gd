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
	wood.shader = preload("res://desk_sign.gdshader")
	material_override = wood
	caption.font = font
	caption.font_size = 72
	caption.outline_size = 0
	caption.modulate = Color("633414")
	caption.position.z = HALF.z+.008
	caption.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(caption)
	hide()

func display(value: String, alert := false) -> void:
	material_override.set_shader_parameter("alert",alert)
	if text != value:
		text = value
		var s := value.replace("\n"," ").replace("\r"," ").left(32)
		var px := caption.font_size
		var font := caption.font
		while s.length()>1 and font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > 610:
			s = s.left(-2)+"…"
		caption.text = s
		caption.pixel_size = minf(.0081,3.35/maxf(1.,font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x))
	show()

func follow(student: Node3D, camera: Camera3D) -> void:
	global_transform = student.global_transform.translated_local(CENTER)
	var top := camera.unproject_position(to_global(Vector3(-HALF.x,HALF.y,HALF.z)))
	var bottom := camera.unproject_position(to_global(Vector3(HALF.x,-HALF.y,HALF.z)))
	hit = Rect2(top,bottom-top)

func get_rect() -> Rect2:
	return hit
