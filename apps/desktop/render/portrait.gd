extends RefCounted

# Saved values are per-seat and independent of project clothing.
const Headwear := preload("res://render/headwear.gd")
const CANS := ["413e49","f4dfb5","e47352","5287af","51a594","ee88a4","9679c9","ab714c"]
const PINS := ["fff2d4","ffd16b","fc91a3","8fc6ed","ba9ce1","ea6147","60b593","423641"]
const MASKS := ["fffaf1","96d5ed","ffacaa","494654","8ed4bd","b2a0de","f2c479","647f9e"]
const HAIR := ["a45c2d","583633","30272b","7c3824","d59747","ddba74","81574a","5c485f","385160","b36570"]
const SKIN := ["ffca91","ffd4ae","efac77","da8959","bd7449","955135","6c3928"]
const EYES := ["512815","30212a","236069","3f557f","5b6b36","814544"]
const FRAMES := ["512d22","272536","ac5131","c58a31","396a6c","884963"]
const MAXIMUM := {"skin":6,"hair":17,"tint":9,"eyes":6,"size":4,"gap":4,"iris":5,"brow":4,"mouth":4,"cheeks":3,"glasses":5,"frame":5,"pin":5,"pin_color":7,"headset":5,"cup_color":7,"mask":5,"mask_color":7}

static func defaults(blue: bool) -> Dictionary:
	return {"skin":3 if blue else 0,"hair":4 if blue else 0,"tint":1 if blue else 0,"eyes":0,"size":2,"gap":2,
		"iris":0,"brow":0,"mouth":0,"cheeks":0,"glasses":0,"frame":0,"pin":0,"pin_color":0,"headset":0,"cup_color":0,"mask":0,"mask_color":0}

static func random_student(rng: RandomNumberGenerator) -> Dictionary:
	var look := defaults(false)
	for key in MAXIMUM:
		if key in ["pin","headset","mask"]:
			continue
		if key == "glasses" and rng.randi_range(0,1) == 0:
			continue
		look[key] = rng.randi_range(0,MAXIMUM[key])
	return look

static func read(settings: ConfigFile, id: String, blue: bool) -> Dictionary:
	var result := defaults(blue)
	var saved = settings.get_value("portraits",id,{})
	if not settings.has_section_key("portraits",id) and not settings.has_section_key("seats",id):
		saved = settings.get_value("initial_portraits",id,{})
	if saved is Dictionary:
		# Legacy values 1–5 encoded the colour of a single design.
		for fields in [["flower","pin","pin_color"],["phones","headset","cup_color"]]:
			var value = saved.get(fields[0])
			if value is int and value in range(1,6) and not saved.has(fields[1]):
				result[fields[1]] = 1
				result[fields[2]] = value-1
		for key in MAXIMUM:
			var v = saved.get(key)
			if key == "skin" and v is int and v == 7:
				v = SKIN.size()-1
			if v is int and v >= 0 and v <= MAXIMUM[key]:
				result[key] = v
	return result

static func ink(hex: String) -> Vector3:
	var c := Color(hex)
	return Vector3(c.r,c.g,c.b)

static func apply(parts: Dictionary, look: Dictionary) -> void:
	var hair: ShaderMaterial = parts.hair.material_override
	var face: ShaderMaterial = parts.head.material_override
	for key in ["head","eyes","grip","neck"]:
		if parts.has(key):
			parts[key].material_override.set_shader_parameter("skin_ink",ink(SKIN[look.skin]))
	var tint := ink(HAIR[look.tint])
	hair.set_shader_parameter("hair_ink",tint)
	parts.buns.hide()
	parts.hair.visible = look.hair == 0
	face.set_shader_parameter("close_crop",look.hair != 0)
	face.set_shader_parameter("sculpted_hair",look.hair > 1)
	var fit := Headwear.fit(look.hair)
	var cap := "hair/%d"%look.hair if look.hair else ""
	Headwear.attach(parts.head,"Crop",cap,tint)
	var phones := "phones/%d/%s"%[look.headset,fit] if look.headset else ""
	Headwear.attach(parts.head,"Headphones",phones,ink(CANS[look.cup_color]))
	var pin_color := ink(PINS[look.pin_color])
	if parts.flower.material_override == parts.eyes.material_override:
		parts.flower.material_override = parts.eyes.material_override.duplicate()
	parts.flower.material_override.set_shader_parameter("petal_ink",pin_color)
	parts.flower.visible = look.pin == 1
	Headwear.attach(parts.head,"Clip","clip/%d"%look.pin if look.pin > 1 else "",pin_color)
	var offset := Headwear.pin_offset(look.hair) if look.pin else Vector3.ZERO
	if look.pin > 1:
		parts.head.get_node("Clip").position = offset
	# The original flower is a sibling of the animated head. Offset a child
	# copy for different hair volumes without changing the shared rig.
	var pin := parts.head.get_node_or_null("ShortPin") as MeshInstance3D
	if look.pin == 1 and offset != Vector3.ZERO:
		parts.flower.hide()
		if not pin:
			pin = MeshInstance3D.new()
			pin.name = "ShortPin"
			parts.head.add_child(pin)
		pin.mesh = parts.flower.mesh
		pin.material_override = parts.flower.material_override
		pin.position = offset
	if pin:
		pin.visible = look.pin == 1 and offset != Vector3.ZERO
	Headwear.attach(parts.head,"Mask","mask/%d"%look.mask if look.mask else "",ink(MASKS[look.mask_color]))
	var original: bool = look.eyes == 0 and look.size == 2 and look.gap == 2 and look.iris == 0
	parts.eyes.visible = original
	face.set_shader_parameter("portrait",true)
	face.set_shader_parameter("eyes_kind",0 if original else maxi(1,look.eyes))
	face.set_shader_parameter("eye_scale",.72+.14*look.size)
	face.set_shader_parameter("eye_spacing",.414+.05*look.gap)
	face.set_shader_parameter("iris",ink(EYES[look.iris]))
	face.set_shader_parameter("eyebrow",look.brow)
	face.set_shader_parameter("smile",look.mouth)
	face.set_shader_parameter("cheeks",look.cheeks)
	var glasses := parts.head.get_node_or_null("Frames") as MeshInstance3D
	if not glasses and look.glasses:
		glasses = MeshInstance3D.new()
		glasses.name = "Frames"
		parts.head.add_child(glasses)
	if glasses:
		glasses.visible = look.glasses > 0
		if glasses.visible:
			glasses.mesh = frame_mesh(look.glasses)
			var material := StandardMaterial3D.new()
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.albedo_color = Color(FRAMES[look.frame])
			material.vertex_color_use_as_albedo = true
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
			# The depth-based AO pass sees opaque frames as deep creases across
			# the cheeks. Draw them after AO, still depth-tested against the face.
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			material.render_priority = 101
			glasses.material_override = material

static var frames := {}

static func tube(surface: SurfaceTool, path: PackedVector3Array, radius: float, loop := false) -> void:
	var count := path.size()
	var sides := 6
	for i in count:
		var tangent := (path[(i+1)%count if loop else mini(i+1,count-1)]-path[i-1 if loop else maxi(0,i-1)]).normalized()
		var a := tangent.cross(Vector3.BACK if absf(tangent.z) < .9 else Vector3.UP).normalized()
		var b := tangent.cross(a)
		for j in sides:
			var normal := a*cos(TAU*j/sides)+b*sin(TAU*j/sides)
			var light := .68+.32*maxf(0.,normal.dot(Vector3(-.4,.7,.6)))
			surface.set_color(Color(light,light,light))
			surface.add_vertex(path[i]+radius*normal)

static func frame_mesh(kind: int) -> ArrayMesh:
	if frames.has(kind):
		return frames[kind]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paths := []
	for side in [-1.,1.]:
		var rim := PackedVector3Array()
		for i in 40:
			var angle := TAU*i/40.
			var p := Vector2.from_angle(angle)
			if kind == 2:
				p = Vector2(signf(p.x)*pow(absf(p.x),.56),signf(p.y)*pow(absf(p.y),.56))
			var x := .527+.421*p.x
			var y := 4.704+(.30 if kind in [2,3] else .376)*p.y
			if kind == 4:
				# A rounded lower rim with a small wing at the outer upper corner.
				var wing := pow(maxf(0.,p.dot(Vector2(.80,.60))),8.)
				x += .069*wing
				y = 4.706+.303*p.y+.043*p.x+.068*wing
			if kind == 5:
				y -= .09
			rim.append(Vector3(side*x,y,1.578-.32*x*x))
		paths.append([rim,.031 if kind == 5 else (.038 if kind == 4 else .047),true])
		paths.append([PackedVector3Array([Vector3(.94*side,4.73,1.29),Vector3(1.13*side,4.82,.81),Vector3(1.27*side,5.04,.01)]),.035,false])
	paths.append([PackedVector3Array([Vector3(-.108,4.72,1.574),Vector3(0,4.763,1.6),Vector3(.108,4.72,1.574)]),.035,false])
	var offset := 0
	for part in paths:
		tube(surface,part[0],part[1],part[2])
		var count: int = part[0].size()
		for i in (count if part[2] else count-1):
			for j in 6:
				var a := offset+i*6
				var b := offset+((i+1)%count)*6
				var n := (j+1)%6
				for index in [a+j,a+n,b+j,b+j,a+n,b+n]:
					surface.add_index(index)
		offset += count*6
	frames[kind] = surface.commit()
	return frames[kind]
