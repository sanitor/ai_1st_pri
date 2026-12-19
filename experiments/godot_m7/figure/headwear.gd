extends RefCounted

# The cap and the headphone shells are generated once and shared by all seats.
static var meshes := {}
const SURFACE := preload("res://headwear.gdshader")
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()

static func attach(head: Node3D, key: String, shape: String, color: Vector3) -> void:
	var item := head.get_node_or_null(key) as MeshInstance3D
	if shape.is_empty():
		if item:
			item.hide()
		return
	if not item:
		item = MeshInstance3D.new()
		item.name = key
		head.add_child(item)
	if not meshes.has(shape):
		var builder = new()
		if shape == "crop":
			builder.crop()
		else:
			builder.headphones(shape)
		meshes[shape] = builder.finish()
	item.mesh = meshes[shape]
	item.visible = true
	var mat := ShaderMaterial.new()
	mat.shader = SURFACE
	mat.set_shader_parameter("crop",shape == "crop")
	mat.set_shader_parameter("tint",color)
	item.material_override = mat

func finish() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return result

func grid(cols: int, rows: int, point: Callable, color: Color, reverse := false) -> void:
	var start := vertices.size()
	for j in rows+1:
		for i in cols:
			vertices.append(point.call(TAU*i/cols,float(j)/rows))
			colors.append(color)
	for j in rows+1:
		for i in cols:
			var row := start+j*cols
			var dx := vertices[row+(i+1)%cols]-vertices[row+posmod(i-1,cols)]
			var dy := vertices[start+mini(rows,j+1)*cols+i]-vertices[start+maxi(0,j-1)*cols+i]
			normals.append(dx.cross(dy).normalized()*(-1. if reverse else 1.))
			if j < rows:
				var a := row+i
				var b := row+(i+1)%cols
				indices.append_array(PackedInt32Array([a,b,a+cols,b,b+cols,a+cols]))

func crop() -> void:
	# Match the superelliptic skull profile in build.py. The first three rings
	# roll into the forehead and temples instead of leaving a floating brim.
	grid(80,22,func(u: float,v: float):
		var f := cos(u)
		var front := smoothstep(.18,.88,f)
		var edge := 5.30+.67*front-.98*smoothstep(.1,.95,-f)
		edge += front*(.025*cos(14.*u)+.014*cos(22.*u))
		edge -= .17*exp(-pow((f-.41)*9.,2.))
		var t := maxf(0.,(v*22.-3.)/19.)
		var bottom := (edge-5.345)/1.411
		var h := lerpf(bottom,1.,sin(t*PI*.5))
		var y := 5.345+1.411*h
		var lower := clampf((4.82-y)/.886,0,1)
		var upper := clampf((y-4.82)/1.936,0,1)
		var rx := (1.204-.042*exp(-pow((y-4.46)/.265,2.))+.055*exp(-pow((y-4.048)/.151,2.)))*sqrt(maxf(0.,1.-pow(lower,2.66)-pow(upper,2.7)))
		var rz := (1.396+.064*exp(-pow((y-4.46)/.255,2.)))*pow(maxf(0.,1.-pow(absf(h),3.08)),.48)
		var x := sin(u)*rx
		var z := -.01-.246*pow(minf(0.,h),3.)+.183*pow(minf(0.,h),6.)+f*rz*(1.-.395*pow(minf(0.,f),2.))
		z += .087*exp(-pow((y-5.38)/.55,2.)-pow(x/.89,4.))*pow(clampf(f*3.,0.,1.),2.)
		var roll := clampf(v*22./3.,0.,1.)
		var nape := smoothstep(.0,.85,-f)*(1.-smoothstep(4.43,5.32,y))
		y += .269*smoothstep(0.,1.,(.32-z)/1.08)*clampf(4.91-y,0.,1.)
		var radius := (.145+.014*cos(16.*u+.38*sin(t*PI))-.045*nape)*cos(t*PI*.5)
		var pad := lerpf(-.075,radius,sin(roll*PI*.5))
		var lift := .18*sin(t*PI*.5)-.066*sin(roll*PI)+nape*(.11-.09*roll)
		# Roll the back into a circular arc from crown to nape. Keep
		# the buried edge inside the skull and the front hairline unchanged.
		var height := y+lift
		var back := -1.41*sqrt(maxf(0.,1.-pow((height-5.526)/1.41,2.)))
		var depth := z+pad*f
		if f < 0.:
			var shell := -sqrt(pow(f*back,2.)+pow(.51*sin(2.*u)*cos(t*PI*.5),2.))
			depth = lerpf(depth,shell,smoothstep(0.,.55,-f)*sin(roll*PI*.5))
		return Vector3(x+pad*sin(u),height,depth)
	,Color(.99,.99,.99,1.))

static func rounded(value: float, power: float) -> float:
	return signf(value)*pow(absf(value),power)

func headphones(shape: String) -> void:
	# A horizontal cup axis keeps the two housings vertical in front view.
	# The arch ends above the cups, joined by straight adjustable sliders.
	var width := 1.71 if shape == "short" else (2.14 if shape == "wide" else 1.88)
	var crown := 7.52 if shape == "short" else (8.14 if shape == "high" else 7.96)
	var shoulder := 6.06
	var pad := Color(.19,.155,.178,0)
	var shell := Color(1.,1.,1.,1.)
	var trim := Color(.98,.84,.62,0)
	for layer in 2:
		grid(12,36,func(u:float,v:float):
			var a := (v-.5)*PI
			var r := .109*cos(u)-layer*.124
			var x := (width+r)*sin(a)
			var y := shoulder+(crown-shoulder+r)*cos(a)
			return Vector3(x,y,-.06+.235*sin(u))
		,shell if layer == 0 else pad)
	for side in [-1.,1.]:
		# Straight rails, coloured end stops and a narrow metallic collar.
		for rail in [[5.35,6.14,.075,.134,trim],[5.89,6.09,.113,.231,shell],[5.83,5.92,.115,.222,pad]]:
			grid(12,6,func(u:float,v:float):
				var x: float = width+rail[2]*rounded(cos(u),.58)
				var y: float = lerpf(rail[0],rail[1],v)
				x -= maxf(0.,width-1.66)*(1.-smoothstep(5.62,6.06,y))
				return Vector3(side*x,y,-.06+rail[3]*rounded(sin(u),.58))
			,rail[4],side > 0.)
		# A single rounded shell sits directly against the cheek.
		var hub := 1.465
		for layer in [[hub,.408,.705,.632,.62,shell],
				[hub+.39,.044,.137,.137,.85,trim]]:
			grid(24,12,func(u:float,v:float):
				var a := (v-.5)*3.139
				var x: float = layer[0]+rounded(sin(a),layer[4])*layer[1]
				var y: float = rounded(cos(a),layer[4])*cos(u)*layer[2]
				var z: float = rounded(cos(a),layer[4])*sin(u)*layer[3]
				return Vector3(side*x,5.15+y,z-.06)
			,layer[5],side < 0.)
