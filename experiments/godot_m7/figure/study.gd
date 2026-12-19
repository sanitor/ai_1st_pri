extends SceneTree

const PERIOD := 4.8
const PAGE_BASE := 2.948
const ELBOW := Vector3(-1.206,3.18,.24)
var tip: Vector3
const NECK := Vector3(0,3.85,.17)
var figure := Node3D.new()
var camera := Camera3D.new()
var parts := {}
var waiting := false
var blend := 0.
var write_time := 0.
var prepared := false
var support: Transform3D
var lean: Transform3D
var parked: Transform3D
var cheek: Vector3
const PALM_CENTER := Vector3(-1.175,3.176,1.28)
const CUFF := Vector3(-1.175,3.176,.919)
const GRIP_HEEL := Vector3(.049,0,.068)
const OPEN_HEEL := Vector3(0,0,.076)
var palm_material: ShaderMaterial
var wrist_swing: Quaternion
var forearm_roll: float
var palm_pad: Vector3
var wrist_points := PackedVector3Array()
var open_wrist_points := PackedVector3Array()
var contact: Vector3
var playing := false
var shirt_material: ShaderMaterial
var paper_material: ShaderMaterial
var phase := 0.0
var perspective := false
var ao_material: ShaderMaterial
var clay := ShaderMaterial.new()

func _initialize() -> void:
	call_deferred("start")

func load_model(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_buffer(4).get_string_from_ascii() != "CLAY":
		push_error("Run build.py to generate the mesh and atlas")
		return false
	var groups := file.get_32()
	var image := Image.create_from_data(1024,1024,false,Image.FORMAT_RGBA8,file.get_buffer(4194304))
	clay.shader = load("res://clay.gdshader")
	clay.set_shader_parameter("surface_data",ImageTexture.create_from_image(image))
	var total := 0
	for g in groups:
		var id := file.get_buffer(12).get_string_from_ascii().strip_edges()
		var count := file.get_32()
		var indices := file.get_32()
		if id != "palm":
			total += indices
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = file.get_buffer(12*count).to_vector3_array()
		arrays[Mesh.ARRAY_TEX_UV] = file.get_buffer(8*count).to_vector2_array()
		var raw := file.get_buffer(3*count)
		var colors := PackedColorArray()
		for i in range(0,raw.size(),3):
			colors.append(Color8(raw[i],raw[i+1],raw[i+2]))
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = file.get_buffer(4*indices).to_int32_array()
		if id == "palm":
			# The open hand is a morph target, never an extra visible mesh.
			var grip: Array = parts.grip.mesh.surface_get_arrays(0)
			var opened: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			assert(opened.size() == grip[Mesh.ARRAY_VERTEX].size())
			var shape := []
			shape.resize(Mesh.ARRAY_MAX)
			shape[Mesh.ARRAY_VERTEX] = Transform3D(Basis.IDENTITY,PALM_CENTER)*opened
			if OS.get_cmdline_user_args().has("--check"):
				var closed: PackedVector3Array = grip[Mesh.ARRAY_VERTEX]
				for i in opened.size():
					if opened[i].z < -.20 or closed[i].distance_to(CUFF) < .30:
						wrist_points.append(closed[i])
						open_wrist_points.append(shape[Mesh.ARRAY_VERTEX][i])
			grip[Mesh.ARRAY_TEX_UV2] = arrays[Mesh.ARRAY_TEX_UV]
			var hand := ArrayMesh.new()
			hand.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
			hand.add_blend_shape("Open")
			hand.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,grip,[shape])
			parts.grip.mesh = hand
			# The -Y pole is the centre of the pad, away from the fingers.
			var pad := opened[0]
			for v in opened:
				if v.normalized().y < pad.normalized().y:
					pad = v
			palm_pad = PALM_CENTER + pad
			continue
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var part := MeshInstance3D.new()
		part.name = id
		part.mesh = mesh
		part.material_override = clay
		parts[id] = part
		figure.add_child(part)
	print(path," triangles=",total/3)
	return true

func start() -> void:
	var args := OS.get_cmdline_user_args()
	# Windows can enforce a minimum native window width even when borderless.
	# Keep the render target independent of the presentation window.
	if args.has("--desktop"):
		root.content_scale_size = Vector2i(136,180)
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
		await RenderingServer.frame_post_draw
		if root.get_texture().get_size() != Vector2(136,180):
			push_error("Desktop render target: " + str(root.get_texture().get_size()))
			quit(1)
			return
	perspective = args.has("--perspective")
	if not load_model("res://dense.bin"):
		quit(1)
		return
	if not parts.has("grip") or parts.grip.get_blend_shape_count() != 1:
		push_error("Rebuild the open hand with run.py --rebuild")
		quit(1)
		return
	tip = pencil_apex()
	if args.has("--ssao") or args.has("--no-ao"):
		clay.set_shader_parameter("use_baked",false)
	palm_material = clay.duplicate()
	parts.grip.material_override = palm_material
	shirt_material = clay.duplicate()
	shirt_material.set_shader_parameter("arm_inverse",Transform3D.IDENTITY)
	set_band(Transform3D.IDENTITY,Transform3D.IDENTITY,0.)
	shirt_material.set_shader_parameter("seamless_shirt",true)
	parts.shirt.material_override = shirt_material
	paper_material = clay.duplicate()
	paper_material.set_shader_parameter("paper",true)
	paper_material.set_shader_parameter("tip",tip)
	parts.book.material_override = paper_material
	root.add_child(figure)
	if args.has("--silhouette"):
		# Keep the sleeve's vertex deformation active while inspecting motion.
		for material in [clay, shirt_material, paper_material, palm_material]:
			material.set_shader_parameter("silhouette",true)
		if args.has("--hide-pencil"):
			parts.pencil.visible = false
		parts.eyes.visible = false
		RenderingServer.set_default_clear_color(Color.WHITE)
	else:
		ground()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	root.add_child(camera)
	if args.has("--ssao") or args.has("--no-ao"):
		# On Mobile/Metal, depth sampling with 3D MSAA returned a blank map.
		root.msaa_3d = Viewport.MSAA_DISABLED
		root.scaling_3d_scale = 2.
	if args.has("--ssao") and not args.has("--silhouette"):
		add_ssao()
	waiting = args.has("--waiting")
	if waiting:
		blend = 1.
		pose(0.)
	if args.has("--sheet"):
		await turnaround(args[args.find("--sheet")+1])
		return
	if args.has("--angle"):
		figure.rotation_degrees.y = float(args[args.find("--angle")+1])
	if args.has("--clear"):
		root.transparent_bg = true
	center_model()
	if args.has("--bench-ao"):
		await measure_ao()
		return
	if args.has("--check"):
		check_motion()
		return
	if args.has("--time"):
		pose(float(args[args.find("--time")+1]))
	if args.has("--save") or args.has("--frames"):
		for i in 4:
			await RenderingServer.frame_post_draw
		if args.has("--save"):
			quit(root.get_texture().get_image().save_png(args[args.find("--save")+1]))
			return
		var folder := args[args.find("--frames")+1]
		var demo := args.has("--cycle")
		for i in (288 if demo else 144):
			if demo and i >= 54 and i < 198:
				write_time = 54./30.
				var elapsed := (i-54)/30.
				blend = clampf(minf(elapsed,PERIOD-elapsed)/.94,0.,1.)
				pose(write_time+elapsed)
			else:
				blend = 1. if waiting else 0.
				pose(i/30.0)
			await RenderingServer.frame_post_draw
			var result := root.get_texture().get_image().save_png(folder.path_join("%03d.png"%i))
			if result != OK:
				quit(1)
				return
		quit()
	else:
		root.title = "AI 一小  ·  W  写字 / 托腮    ·    Space  暂停    ·    Esc  退出"
		root.window_input.connect(handle)
		playing = true

func around(pivot: Vector3, basis: Basis) -> Transform3D:
	return Transform3D(basis,pivot-basis*pivot)

# Find the tangent point on the cheek in the tilted pose.
func extreme(part: MeshInstance3D, direction: Vector3) -> Vector3:
	var vertices: PackedVector3Array = part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var best := vertices[0]
	for v in vertices:
		if v.dot(direction) > best.dot(direction):
			best = v
	return best

func prepare_wait() -> void:
	if prepared:
		return
	lean = around(NECK,Basis(Vector3.BACK,.262)*Basis(Vector3.RIGHT,-.175))
	var normal := Vector3(-.72,-.62,.515).normalized()
	cheek = extreme(parts.head,lean.basis.transposed()*normal)
	contact = lean*cheek
	var fingers := Vector3(-.51,1.,.045).slide(normal).normalized()
	var palm := Basis(normal.cross(fingers),normal,fingers)
	var bend := Basis(Vector3.BACK,-.21)*Basis(Vector3.RIGHT,-1.29)
	var wrist := contact + palm*(CUFF-palm_pad)
	support = Transform3D(bend,wrist-bend*CUFF)
	# Decompose the wrist relative to the forearm. Roll the right thumb
	# through local +Y first, then bend the fingers towards the cheek.
	var local := bend.transposed()*palm
	wrist_swing = Quaternion(Vector3.BACK,local.z.normalized())
	var roll := Basis(wrist_swing).transposed()*local
	forearm_roll = atan2(roll.x.y,roll.x.x)
	assert(forearm_roll > 0. and forearm_roll < PI)
	var shaft := Vector3(-.689,.91,-.45).normalized()
	var down := Basis(Quaternion(shaft,Vector3(-.72,0,-.694).normalized()))
	parked = Transform3D(down,Vector3(-.161,PAGE_BASE+.070+.105,2.20)-down*tip)
	prepared = true

# Interpolate around a local landmark rather than around the scene origin.
func blend_at(a: Transform3D, b: Transform3D, pivot: Vector3, weight: float) -> Transform3D:
	var rotation := a.basis.slerp(b.basis,weight)
	return Transform3D(rotation,(a*pivot).lerp(b*pivot,weight)-rotation*pivot)

func pose(t: float) -> void:
	if blend <= 0.:
		write_pose(t)
		return
	prepare_wait()
	var u := fposmod(t,PERIOD)/PERIOD
	var w := TAU*u
	var look := Basis(Vector3.UP,.108*sin(w))*Basis(Vector3.BACK,.059*sin(2.*w))
	var head := around(contact,look)*lean
	var blink := 1.-.94*exp(-pow((u-.36)/.016,2))-.92*exp(-pow((u-.83)/.018,2))
	if blend >= 1.:
		apply_pose(support,parked,head,blink,1.,1.)
		return

	# Lay the pencil down first. The elbow stays planted as the wrist rises.
	write_pose(write_time)
	var release := smoothstep(0.,.49,blend)
	var reach := smoothstep(.25,.94,blend)
	var shift := smoothstep(.16,1.,blend)
	var pencil := blend_at(parts.pencil.transform,parked,tip,release)
	pencil.origin.y += .087*sin(PI*release)
	var arm := blend_at(parts.shirt.transform,support,CUFF,reach)
	arm.origin += Vector3(-.13,.13,.16)*sin(PI*reach)
	arm.origin.y += .081*sin(PI*release)
	head = blend_at(parts.head.transform,head,NECK,shift)
	var writing_blink := float(clay.get_shader_parameter("eyelid"))
	apply_pose(arm,pencil,head,lerpf(writing_blink,blink,shift),release,reach)

func advance(dt: float) -> void:
	var target := 1. if waiting else 0.
	if blend != target:
		blend = move_toward(blend,target,dt/.94)
		if blend == 0.:
			phase = write_time
	else:
		phase += dt
	pose(phase)

func toggle_wait() -> void:
	if blend == 0.:
		write_time = phase
	waiting = not waiting
	if not playing:
		blend = 1. if waiting else 0.
		if not waiting:
			phase = write_time
		pose(phase)

func write_pose(t: float) -> void:
	var u := fposmod(t,PERIOD)/PERIOD
	var w := TAU*u
	# Ease into and out of the line while retaining an even writing speed.
	var line := minf(1,u/.8)
	var edge := minf(line,1.-line)
	var ramp := minf(edge,.055)
	var travel := (edge-ramp+.5*ramp*ramp/.055)/.945
	var progress := travel if line < .5 else 1.-travel
	var reset := smoothstep(.8,1,u)
	var lift := pow(sin(PI*clampf((u-.8)/.2,0,1)),2.)
	var stroke := TAU*8*line
	var envelope := smoothstep(0,.055,line)*(1.-smoothstep(.945,1.,line))
	# The writer faces +Z, so their right is -X in the front view.
	var along := progress-reset
	var yaw := .095-.475*along-.034*sin(stroke)*envelope
	var arm := around(ELBOW,Basis(Vector3.UP,yaw))
	var point := arm*tip
	var paper := PAGE_BASE+.070*pow(sin(PI*(-point.x-.003)/1.35),.78)
	arm.origin.y += paper-point.y+.215*lift
	# Cancel the elbow arc so successive strokes stay on one line.
	arm.origin.z += tip.z-point.z+.094*sin(stroke*2)*envelope-.092*lift
	var tilt := .061-.029*cos(w*2)-.073*lift
	var head := around(NECK,Basis(Vector3.UP,.185*(.5-along))*Basis(Vector3.RIGHT,tilt))
	var blink := 1.0-.93*exp(-pow((u-.869)/.015,2))
	apply_pose(arm,arm,head,blink,lift)

func apply_pose(arm: Transform3D, pencil: Transform3D, head: Transform3D, blink: float, lift: float, opening := 0.) -> void:
	var spread := smoothstep(.0,.78,opening)
	var grip := arm
	if opening > 0.:
		var turn := Basis(Vector3.BACK,forearm_roll*smoothstep(.04,.94,opening))
		var swing := Basis(Quaternion.IDENTITY.slerp(wrist_swing,smoothstep(.32,1.,opening)))
		# One shared pivot in cuff space, including all intermediate frames.
		grip = arm*around(CUFF,swing*turn)
	parts.grip.transform = grip
	parts.grip.set_blend_shape_value(0,spread)
	palm_material.set_shader_parameter("palm_open",spread)
	set_band(arm,grip,spread)
	parts.shirt.transform = arm
	shirt_material.set_shader_parameter("arm_inverse",arm.affine_inverse())
	parts.pencil.transform = pencil
	paper_material.set_shader_parameter("tip",pencil*tip)
	paper_material.set_shader_parameter("raise",lift)
	parts.head.transform = head
	parts.hair.transform = head
	clay.set_shader_parameter("eyelid",blink)
	parts.eyes.transform = head*around(Vector3(0,4.705,0),Basis.from_scale(Vector3(1,blink,1)))

func set_band(arm: Transform3D, grip: Transform3D, spread: float) -> void:
	# Only bend the band toward the heel. Rolling it with the thumb would
	# wind the shirt around the forearm. The sleeve end shares this pivot.
	var heel := GRIP_HEEL.lerp(OPEN_HEEL,spread)
	var axis := arm.basis.transposed()*grip.basis*heel.normalized()
	var tilt := Quaternion.IDENTITY.slerp(Quaternion(Vector3.BACK,axis),.65)
	var band := around(CUFF,Basis(tilt))
	parts.arm.transform = arm*band
	shirt_material.set_shader_parameter("band_local",band)

func pencil_apex() -> Vector3:
	var pencil: PackedVector3Array = parts.pencil.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var apex := Vector3.ZERO
	# Average the tip ring, excluding the repeated UV seam vertex.
	var count := 1
	while not pencil[count].is_equal_approx(pencil[0]):
		count += 1
	for i in count:
		apex += pencil[i]/count
	return apex

func check_motion() -> void:
	waiting = false
	blend = 0.
	var page: PackedVector3Array = parts.book.mesh.get_faces()
	var book_bottom: float = parts.book.mesh.get_aabb().position.y
	var desktop := -INF
	var desk: PackedVector3Array = parts.desk.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for vertex in desk:
		if vertex.z > 1.5:
			desktop = maxf(desktop,vertex.y)
	assert(absf(book_bottom-desktop)<.001)
	var worst := 0.0
	var highest := 0.0
	var start := Vector3.ZERO
	var finish := Vector3.ZERO
	var previous := INF
	var returned := Vector3.ZERO
	for frame in 144:
		pose(frame/30.0)
		var pt: Vector3 = parts.pencil.transform*tip
		assert(pt.x < -.003 and pt.x > -1.353)
		var top := -INF
		for i in range(0,page.size(),3):
			var hit = Geometry3D.ray_intersects_triangle(pt+Vector3.UP,Vector3.DOWN,page[i],page[i+1],page[i+2])
			if hit != null:
				top = maxf(top,hit.y)
		assert(top >= PAGE_BASE-.001 and top <= PAGE_BASE+.071)
		assert(parts.grip.transform == parts.pencil.transform)
		assert(parts.grip.transform.is_equal_approx(parts.shirt.transform))
		check_wrist()
		assert(is_zero_approx(parts.grip.get_blend_shape_value(0)))
		assert(parts.hair.transform == parts.head.transform)
		if frame < 116:
			worst = maxf(worst,absf(pt.y-top))
			if frame == 0:
				start = pt
			# Compare complete strokes, allowing short reverse strokes within a letter.
			if frame % 14 == 0:
				assert(pt.x < previous)
				previous = pt.x
			finish = pt
		else:
			highest = maxf(highest,pt.y-top)
			returned = pt
	var error := worst*180/8.87
	assert(error < .1 and highest > .18)
	assert(start.x-finish.x > .65 and absf(start.z-finish.z) < .01)
	assert(returned.distance_to(start) < .02)
	print("Writer left to right: ",start," -> ",finish," return=",returned)
	check_wait()
	print("PASS 144 poses, max contact error @180px=",error," lift=",highest)
	quit()

func check_wrist() -> float:
	var local: Transform3D = parts.shirt.transform.affine_inverse()*parts.grip.transform
	assert((local*CUFF).distance_to(CUFF) < .001)
	var in_band: Transform3D = parts.arm.transform.affine_inverse()*parts.grip.transform
	assert((in_band*CUFF).distance_to(CUFF)<.001)
	# Test the narrow band in its tilted local frame.
	var spread: float = parts.grip.get_blend_shape_value(0)
	var heel := GRIP_HEEL.lerp(OPEN_HEEL,spread).normalized()
	# At the cuff lip, the wrist centerline must stay within radial clearance.
	var axis := in_band.basis*heel
	assert(axis.z > 0.)
	assert(.151*Vector2(axis.x,axis.y).length()/axis.z < .299-.226)
	var band: Transform3D = shirt_material.get_shader_parameter("band_local")
	assert((parts.shirt.transform*band).is_equal_approx(parts.arm.transform))
	var inside := 0
	for i in wrist_points.size():
		var p := wrist_points[i].lerp(open_wrist_points[i],spread)
		var offset := in_band*p-CUFF
		if absf(offset.z) < .09 and Vector2(offset.x,offset.y).length() < .25:
			inside += 1
			if inside >= 10:
				break
	assert(inside >= 10)
	var swing := Quaternion(Vector3.BACK,local.basis.z.normalized())
	var thumb := Basis(swing).transposed()*local.basis.x
	return atan2(thumb.y,thumb.x)

func check_wait() -> void:
	waiting = true
	blend = 1.
	pose(0.)
	var first: Transform3D = parts.head.transform
	var lowest := extreme(parts.pencil,parked.basis.transposed()*Vector3.DOWN)
	assert(absf((parked*lowest).y-(PAGE_BASE+.070)) < .008)
	var closed := 0
	for i in 144:
		pose(i/30.)
		var hand: Vector3 = parts.grip.transform*palm_pad
		assert(hand.distance_to(parts.head.transform*cheek)<.001)
		assert(is_equal_approx(parts.grip.get_blend_shape_value(0),1.))
		var inward: Vector3 = -parts.grip.transform.basis.y
		assert(inward.dot((parts.head.transform*Vector3(0,5.345,0)-hand).normalized()) > .85)
		assert(parts.grip.transform.basis.z.y > .7)
		check_wrist()
		assert(parts.head.transform == parts.hair.transform)
		assert(parts.pencil.transform == parked)
		if float(clay.get_shader_parameter("eyelid")) < .2:
			closed += 1
	assert(closed >= 2)
	pose(PERIOD)
	assert(first.is_equal_approx(parts.head.transform))
	playing = true
	for time in [0.,1.9,3.8,4.25]:
		phase = time
		blend = 0.
		waiting = false
		pose(phase)
		var original: Transform3D = parts.pencil.transform
		for direction in 2:
			toggle_wait()
			var last_roll := check_wrist()
			for frame in 29:
				var last: Vector3 = parts.grip.transform*palm_pad
				advance(1./30.)
				var roll := check_wrist()
				var delta := (roll-last_roll)*(1. if direction == 0 else -1.)
				assert(delta >= -.001 and delta < .4)
				last_roll = roll
				assert(last.distance_to(parts.grip.transform*palm_pad) < .18)
			assert(blend == (1. if direction == 0 else 0.))
			assert(absf(last_roll-forearm_roll*blend) < .001)
		assert(original.is_equal_approx(parts.pencil.transform))
	print("PASS 144 waiting poses, cheek contact, pencil rest and 232 wrist samples")

func _process(dt: float) -> bool:
	if playing:
		advance(dt)
	return false

func handle(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		figure.rotate_y(event.relative.x*.01)
		center_model()
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			quit()
		elif event.keycode == KEY_W:
			toggle_wait()
		elif event.keycode == KEY_SPACE:
			playing = not playing
			OS.low_processor_usage_mode = not playing

func ground() -> void:
	var floor_shadow := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(6.9,6.5)
	floor_shadow.mesh = plane
	floor_shadow.position.z = 1.2
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = """
shader_type spatial;
render_mode unshaded;
varying vec2 floor_pos;
void vertex() {
	floor_pos = VERTEX.xz + vec2(0.,1.2);
}
float contact(vec2 p, vec2 center, vec2 scale) {
	vec2 q = (p-center)/scale;
	return exp(-dot(q,q));
}
void fragment() {
	vec2 p = vec2(abs(floor_pos.x),floor_pos.y);
	float a = .34*contact(p,vec2(0.,.74),vec2(1.88,1.84));
	a += .52*contact(p,vec2(1.644,2.225),vec2(.295,.32));
	a += .26*contact(p,vec2(1.644,.184),vec2(.295,.32));
	a += .28*contact(p,vec2(.812,-1.241),vec2(.23));
	a += .28*contact(p,vec2(.812,-.253),vec2(.23));
	a += .46*contact(p,vec2(.495,1.016),vec2(.51,.68));
	ALBEDO = vec3(.23,.078,.018);
	ALPHA = min(.94,1.14*a);
}"""
	floor_shadow.material_override = material
	figure.add_child(floor_shadow)

# Pitch, target height, vertical span at target, camera distance.
const FRONT_VIEW := Vector4(11.25,3.305,8.971,92)
const SIDE_VIEW := Vector4(5,3.481,8.741,82)
const BACK_VIEW := Vector4(2.05,3.5,8.668,42)

func center_model() -> void:
	var facing := cos(figure.rotation.y)
	var front := maxf(0,facing)
	var side := sin(figure.rotation.y)
	var view := Vector4(2.+9.*front,3.51-.184*front,8.61+.26*front,16.)
	var offset := -.534*side
	if perspective:
		view = SIDE_VIEW.lerp(FRONT_VIEW if facing > 0 else BACK_VIEW, facing*facing)
		offset = -.553*side-.014*front-.041*maxf(0,-facing)
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		camera.fov = rad_to_deg(2*atan(view.z/(2*view.w)))
		camera.near = view.w-8.
		camera.far = view.w+8.
	camera.rotation_degrees.x = -view.x
	camera.position = Vector3(0,view.y,0)+camera.basis.z*view.w
	camera.size = view.z
	figure.position.x = offset
	if ao_material:
		ao_material.set_shader_parameter("view_height",view.z)
		ao_material.set_shader_parameter("distance_to_target",view.w if perspective else 0.)
		ao_material.set_shader_parameter("clip_planes",Vector2(camera.near,camera.far))

func turnaround(path: String) -> void:
	# Arrange three native viewport captures on the reference's canvas without
	# resampling or changing any mesh transforms between views apart from yaw.
	if root.size != Vector2i(668,888):
		push_error("Use --resolution 668x888 for --sheet")
		quit(1)
		return
	var sheet := Image.create(1774,887,false,Image.FORMAT_RGB8)
	var left := 0
	for i in 3:
		figure.rotation_degrees.y = 90*i
		center_model()
		for settle in 4:
			await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		frame.convert(Image.FORMAT_RGB8)
		var width: int = [610,564,600][i]
		var origin: int = [0,49,59][i]
		sheet.blit_rect(frame,Rect2i(origin,0,width,887),Vector2i(left,0))
		left += width
	quit(sheet.save_png(path))

func add_ssao() -> void:
	camera.far = 36.
	var quad := QuadMesh.new()
	quad.size = Vector2(2,2)
	var pass_node := MeshInstance3D.new()
	pass_node.mesh = quad
	pass_node.extra_cull_margin = 64.
	ao_material = ShaderMaterial.new()
	ao_material.shader = load("res://ssao.gdshader")
	ao_material.render_priority = 100
	pass_node.material_override = ao_material
	root.add_child(pass_node)

func measure_ao() -> void:
	# Metal reports zero for viewport GPU timers on this machine. Measure
	# end-to-end frame intervals without screenshots or synchronous readback.
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var samples := PackedFloat64Array()
	var previous := Time.get_ticks_usec()
	for i in 336:
		pose((i%144)/30.)
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if i >= 48:
			samples.append((now-previous)*.001)
		previous = now
	samples.sort()
	print("Frame interval (ms) median=",samples[144]," p95=",samples[273])
	quit()
