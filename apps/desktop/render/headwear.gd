extends RefCounted

# The cap and the headphone shells are generated once and shared by all seats.
static var meshes := {}
const SURFACE := preload("res://render/headwear.gdshader")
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
		var fields := shape.split("/")
		var kind := int(fields[1])
		match fields[0]:
			"hair":
				if kind == 1:
					builder.crop()
				else:
					preload("res://render/hair.gd").build(builder,kind)
			"phones": builder.headphones(kind,fields[2])
			"clip": builder.clip(kind)
			"mask": builder.mask(kind)
		meshes[shape] = builder.finish()
	item.mesh = meshes[shape]
	item.visible = true
	var mat := ShaderMaterial.new()
	mat.shader = SURFACE
	mat.set_shader_parameter("crop",shape == "hair/1")
	mat.set_shader_parameter("hair",shape.begins_with("hair/"))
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
	grid(64,22,func(u: float,v: float):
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

static func fit(kind: int) -> String:
	if kind in [1,12]:
		return "short"
	if kind in [8,9,10,15]:
		return "wide"
	if kind in [3,5,13,14,16]:
		return "high"
	return "regular"

# All clips use the flower's original anchor. Sample the actual fringe once
# per style; the crown shader expands the mesh horizontally above the ears.
static var pin_offsets := {}
static func pin_offset(kind: int) -> Vector3:
	if kind == 0:
		return Vector3.ZERO
	if not pin_offsets.has(kind):
		var mesh: ArrayMesh = meshes["hair/%d"%kind]
		var surface := mesh.generate_triangle_mesh()
		var x := .86 if kind in [1,12] else .93
		var height := 6.11
		var t := (height-5.10)/1.60
		var scale := 1.+.23*t*t*(1.5-.5*t) if kind == 1 else 1.
		var z := .0
		for dx in [-.16,0.,.16]:
			var origin := Vector3((x+dx)/scale,height,3.)
			var hit := surface.intersect_ray(origin,Vector3.FORWARD)
			if not hit.is_empty():
				z = maxf(z,hit.position.z+.56*dx)
		pin_offsets[kind] = Vector3(x-.99,0,z+.081-1.62) if z > 0. else Vector3.ZERO
	return pin_offsets[kind]

const INK := Color(1,1,1,1)
const DARK := Color(.19,.155,.178,0)
const METAL := Color(.85,.81,.75,0)

func oval(center: Vector3, radii: Vector3, color := INK, angle := 0., power := 1., steps := 16) -> void:
	grid(steps,steps/2,func(u: float,v: float):
		var a := (v-.5)*3.139
		var p := Vector3(rounded(sin(u)*cos(a),power),rounded(sin(a),power),rounded(cos(u)*cos(a),power))
		return center+(p*radii).rotated(Vector3.BACK,angle)
	,color)

func headphones(kind: int, shape: String) -> void:
	# A horizontal cup axis keeps the two housings vertical in front view.
	# The arch and the two straight stems share a cross-section.
	var width := 1.66 if shape == "short" else (1.985 if shape == "wide" else 1.765)
	var crown := 7.39 if shape == "short" else (8.05 if shape in ["high","wide"] else 7.758)
	if kind != 1:
		headset(kind,width,crown)
		return
	var shoulder := 6.30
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
		# Continue both arch surfaces vertically, tangent to the ellipse.
		# The stem overlaps the shell so there is no exposed joint.
		for layer in 2:
			grid(12,1,func(u:float,v:float):
				var x := width+.109*cos(u)-layer*.124
				return Vector3(side*x,lerpf(5.53,shoulder,v),-.06+.235*sin(u))
			,shell if layer == 0 else pad,side > 0.)
		# A single rounded shell sits directly against the cheek.
		var hub := 1.72 if shape == "wide" else 1.465
		for layer in [[hub,.408,.705,.632,.62,shell],
				[hub+.39,.044,.137,.137,.85,trim]]:
			grid(24,12,func(u:float,v:float):
				var a := (v-.5)*3.139
				var x: float = layer[0]+rounded(sin(a),layer[4])*layer[1]
				var y: float = rounded(cos(a),layer[4])*cos(u)*layer[2]
				var z: float = rounded(cos(a),layer[4])*sin(u)*layer[3]
				return Vector3(side*x,5.15+y,z-.06)
			,layer[5],side < 0.)

func headset(kind: int, width: float, crown: float) -> void:
	# Wire on-ear, split-band studio, rectangular travel, open-back retro.
	var wire := kind in [2,5]
	var band := Color(.46,.441,.463,0) if wire else INK
	var rail := .045 if wire else (.055 if kind == 3 else .095)
	var depth := .047 if wire else (.074 if kind == 3 else .194)
	for z in ([-.22,.10] if kind == 3 else [-.06]):
		grid(10,40,func(u:float,v:float):
			var a := (v-.5)*PI
			var r := rail*cos(u)
			return Vector3((width+r)*sin(a),6.05+(crown-6.14+r)*cos(a),z+depth*sin(u))
		,band)
		for side in [-1.,1.]:
			grid(10,1,func(u:float,v:float):
				return Vector3(side*(width+rail*cos(u)),lerpf(5.29,6.05,v),z+depth*sin(u))
			,band,side > 0.)
	for side in [-1.,1.]:
		var h: float = [.0,.0,.52,.73,.69,.58][kind]
		var w := h*(.79 if kind == 4 else .92)
		var power := .56 if kind == 4 else .92
		var hub := Vector3(side*width,5.12,-.06)
		var thick := .139 if wire else .222
		oval(hub-Vector3(side*.33,0,0),Vector3(.275,h,w),DARK,0,power,24)
		oval(hub,Vector3(thick,h*.96,w*.98),INK,0,power,24)
		var out := hub+Vector3(side*thick,0,0)
		if kind == 2:
			oval(out,Vector3(.018,.347,.347),METAL)
			oval(out+Vector3(side*.018,0,0),Vector3(.024,.31,.31))
		elif kind == 3:
			oval(out,Vector3(.058,.44,.41),DARK)
			oval(out+Vector3(side*.045,0,0),Vector3(.04,.34,.31),INK)
		elif kind == 4:
			oval(out,Vector3(.026,.185,.06),METAL,0,.55)
		else:
			oval(out,Vector3(.042,.39,.39),DARK)
			for j in range(-2,3):
				oval(out+Vector3(side*.04,j*.11,0),Vector3(.025,.024,.31-j*j*.023),METAL)

func clip(kind: int) -> void:
	var c := Vector3(.99,6.11,1.62)
	if kind == 2:
		for side in [-1.,1.]:
			oval(c+Vector3(.215*side,.043*side,-.127*side),Vector3(.228,.197,.13),INK,.18,.66)
		oval(c+Vector3(0,0,.144),Vector3(.112,.136,.106),Color(.69,.69,.69,1))
	elif kind == 3:
		# Rounded five-point silhouette.
		grid(50,12,func(u:float,v:float):
			var a := PI*(v-.5)
			var r := (.313+.11*cos(5.*u))*cos(a)
			return c+Vector3(r*sin(u),r*cos(u),.112*sin(a)-.62*r*sin(u))
		,INK,true)
	elif kind == 4:
		for j in 2:
			oval(c+Vector3(.042*j,.16*j-.08,.041),Vector3(.362,.064,.084),INK,-.32,.69)
	else:
		for j in 3:
			var p := c+Vector3((j-1)*.219,sin(j*PI*.5)*.11-.06,(1-j)*.091)
			oval(p,Vector3.ONE*.147)
			oval(p+Vector3(-.03,.055,.115),Vector3.ONE*.036,Color(1,.96,.83,0))

func mask(kind: int) -> void:
	# Closed cloth shell, rolled hems and two elastic loops over the cheeks.
	var angular := kind in [2,4]
	var top := 4.627 if angular else 4.57
	grid(40,24,func(u:float,v:float):
		var t := v*2.-1.
		var edge := absf(t)
		var high := top-(.196 if angular else .083)*edge
		var low := 3.928+.164*edge*edge
		var y := lerpf(low,high,.5+.5*rounded(cos(u),.6))
		var z := 1.482-.56*t*t-3.92*pow(maxf(0.,4.321-y),2.)
		if angular:
			z += .071*pow(1.-edge,2.)
		if kind == 3:
			z += .052*sin(39.*y)
		return Vector3(.98*t,y,z+.069*rounded(sin(u),.65))
	,INK)
	for side in [-1.,1.]:
		for dir in [-1.,1.]:
			grid(8,14,func(u:float,v:float):
				var x := .918+.382*v+.039*cos(u)
				var y: float = lerpf(4.275+.166*dir,4.93,v)+.093*dir*sin(PI*v)
				return Vector3(side*x,y,.96-.90*v+.039*sin(u)-(.099 if dir < 0. else 0.)*(1.-v))
			,INK,side < 0.)
		if kind == 4:
			oval(Vector3(.458*side,4.291,1.468),Vector3(.122,.113,.067),METAL)
		if kind == 5:
			oval(Vector3(.237*side,4.291,1.515),Vector3(.039,.054,.03),DARK)
			for j in [-1.,1.]:
				oval(Vector3(.462*side,4.249+.052*j,1.415),Vector3(.093,.017,.024),DARK,side*j*.17)
