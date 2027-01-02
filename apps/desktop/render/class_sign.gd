extends SubViewport

# A static miniature in its own world. Render once, with extra resolution for
# antialiasing. Text and buttons stay at desktop resolution above the wood.
func setup() -> void:
	size = Vector2i(440,136)
	own_world_3d = true
	transparent_bg = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	msaa_3d = Viewport.MSAA_4X
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 34
	camera.position = Vector3(0,0,100)
	add_child(camera)
	var plank := MeshInstance3D.new()
	plank.mesh = make_board(Vector3(55,16.45,5),4.4)
	plank.rotation_degrees.x = -9.
	var wood := ShaderMaterial.new()
	wood.shader = preload("res://render/desk_sign.gdshader")
	plank.material_override = wood
	add_child(plank)

static func make_board(half_size: Vector3, radius: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var core := half_size-Vector3.ONE*radius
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
					p[axis] = side*half_size[axis]
					p[u] = (-core[u] if i < 4 else core[u])+cuts[i]*radius
					p[v] = (-core[v] if j < 4 else core[v])+cuts[j]*radius
					var nearest := p.clamp(-core,core)
					var n := (p-nearest).normalized()
					surface.set_normal(n)
					surface.add_vertex(nearest+n*radius)
					if i and j:
						var k := start+j*8+i
						for index in ([k-9,k-1,k,k-9,k,k-8] if side>0 else [k-9,k,k-1,k-9,k-8,k]):
							surface.add_index(index)
	return surface.commit()
