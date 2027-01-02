extends RefCounted

var root: Window
var manager
var room_key := ""
var room_path := "user://orca-appearance.cfg"
var process_frame: Signal:
	get: return root.get_tree().process_frame

func quit(code := 0) -> void:
	if manager and code == 0:
		manager.close_room.call_deferred(room_key)
	else:
		root.get_tree().quit(code)

const Ui := preload("res://classroom/language.gd")

const PERIOD := 4.8
const PAGE_BASE := 2.948
const ELBOW := Vector3(-1.206,3.18,.24)
const SHOULDER := Vector3(-.72,3.57,-.18)
var tip: Vector3
const NECK := Vector3(0,3.85,.17)
var figure := Node3D.new()
var live: RefCounted
var overlay: RefCounted
var profile_overlay := false
var classmates := []
const Rig := preload("res://render/student_rig.gd")
var rig := Rig.new()
var blue := false
var hair_material: ShaderMaterial
var camera := Camera3D.new()
var parts := {}
var levels := {}
var current_lod := ""
var lod_override := ""
const LOD_FINE := "lod15000"
const LOD_SMALL := "lod5000"
enum Mode { WRITE, WAIT, DONE, IDLE, ERROR, SLEEP }
const PREVIEWS := {"waiting": Mode.WAIT, "done": Mode.DONE, "idle": Mode.IDLE, "error": Mode.ERROR, "sleep": Mode.SLEEP}
var face_material: ShaderMaterial
var neck_material: ShaderMaterial
var collar_material: ShaderMaterial
var target_mode := Mode.WRITE
var raised_mode := Mode.WAIT
var bubble := preload("res://render/status_bubble.gd").new()
const SHAFT := Vector3(-.689,.91,-.45)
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
var motion_seed := -1
var perspective := false
var ao_material: ShaderMaterial
var clay := ShaderMaterial.new()

func shutdown() -> void:
	if overlay:
		for callback in [overlay.update_region,overlay.measure_region]:
			if RenderingServer.frame_post_draw.is_connected(callback):
				RenderingServer.frame_post_draw.disconnect(callback)
	if live:
		if is_instance_valid(root) and root.size_changed.is_connected(resize_lod):
			root.size_changed.disconnect(resize_lod)
		if is_instance_valid(live.label) and live.label.action.is_connected(live.local_action):
			live.label.action.disconnect(live.local_action)
		live.shutdown()

		if RenderingServer.frame_post_draw.is_connected(live.remember_frame):
			RenderingServer.frame_post_draw.disconnect(live.remember_frame)
		overlay.reflow = Callable()
		manager = null

func load_model(model: String) -> bool:
	var path := "res://generated/models/"+model+".bin"
	var file := FileAccess.open(path, FileAccess.READ)
	var magic := file.get_buffer(4).get_string_from_ascii() if file else ""
	if magic not in ["CLAY","CLY2"]:
		push_error("Run python run.py --rebuild --lod auto --check to regenerate models")
		return false
	var groups := file.get_32()
	if levels.is_empty():
		const ATLAS_BYTES := 1024*1024*4
		var pixels: PackedByteArray
		if magic == "CLY2":
			var packed := FileAccess.get_file_as_bytes("res://generated/models/surface.rgba.zlib")
			pixels = packed.decompress(ATLAS_BYTES,FileAccess.COMPRESSION_DEFLATE)
		else:
			pixels = file.get_buffer(ATLAS_BYTES)
		if pixels.size() != ATLAS_BYTES:
			push_error("Missing or invalid desktop surface atlas")
			return false
		var image := Image.create_from_data(1024,1024,false,Image.FORMAT_RGBA8,pixels)
		clay.shader = load("res://render/clay.gdshader")
		clay.set_shader_parameter("surface_data",ImageTexture.create_from_image(image))
	elif magic == "CLAY":
		# Both simplifications use the original UVs and the same atlas.
		file.seek(file.get_position()+4194304)
	var meshes := {}
	var closed_samples := PackedVector3Array()
	var open_samples := PackedVector3Array()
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
			var grip: Array = meshes.grip.surface_get_arrays(0)
			var opened: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			assert(opened.size() == grip[Mesh.ARRAY_VERTEX].size())
			var shape := []
			shape.resize(Mesh.ARRAY_MAX)
			shape[Mesh.ARRAY_VERTEX] = Transform3D(Basis.IDENTITY,PALM_CENTER)*opened
			if OS.get_cmdline_user_args().has("--check"):
				var closed: PackedVector3Array = grip[Mesh.ARRAY_VERTEX]
				for i in opened.size():
					if opened[i].z < -.20 or closed[i].distance_to(CUFF) < .30:
						closed_samples.append(closed[i])
						open_samples.append(shape[Mesh.ARRAY_VERTEX][i])
			grip[Mesh.ARRAY_TEX_UV2] = arrays[Mesh.ARRAY_TEX_UV]
			var hand := ArrayMesh.new()
			hand.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
			hand.add_blend_shape("Open")
			hand.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,grip,[shape])
			meshes.grip = hand
			# The -Y pole is the centre of the pad, away from the fingers.
			var pad := opened[0]
			for v in opened:
				if v.normalized().y < pad.normalized().y:
					pad = v
			if levels.is_empty():
				palm_pad = PALM_CENTER + pad
			elif not palm_pad.is_equal_approx(PALM_CENTER + pad):
				push_error("Incompatible palm landmarks. Rebuild both LODs.")
				return false
			continue
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		meshes[id] = mesh
	levels[model] = [meshes,closed_samples,open_samples]
	print(path," loaded triangles (all outfits)=",total/3)
	return true

func select_lod(model: String) -> void:
	if current_lod == model:
		return
	var spread: float = parts.grip.get_blend_shape_value(0) if parts.has("grip") else 0.
	var meshes: Dictionary = levels[model][0]
	for id in meshes:
		if not parts.has(id):
			var part := MeshInstance3D.new()
			part.name = id
			part.material_override = clay
			parts[id] = part
			figure.add_child(part)
		parts[id].mesh = meshes[id]
	parts.grip.set_blend_shape_value(0,spread)
	wrist_points = levels[model][1]
	open_wrist_points = levels[model][2]
	if live:
		for student in classmates:
			var nodes: Dictionary = student[0]
			var amount: float = nodes.grip.get_blend_shape_value(0)
			for id in meshes:
				nodes[id].mesh = meshes[id]
			var pin := nodes.head.get_node_or_null("ShortPin") as MeshInstance3D
			if pin:
				pin.mesh = meshes.flower
			nodes.grip.set_blend_shape_value(0,amount)
	current_lod = model

func choose_lod(height: int) -> void:
	# Hysteresis prevents repeated mesh swaps during small resize events.
	if not lod_override.is_empty():
		select_lod(lod_override)
	elif height <= 135:
		select_lod(LOD_SMALL)
	elif height >= 155:
		select_lod(LOD_FINE)

func resize_lod() -> void:
	if not root.is_inside_tree():
		return
	choose_lod(overlay.seat_height if live else root.get_visible_rect().size.y/(overlay.rows if overlay else 1))
	if live:
		root.title = Ui.text("AI 一小")
		return
	root.title = "AI 一小  ·  %s  ·  L 切档  ·  C 换装  ·  W 托腮  ·  D 成功" % [
		("自动 " if lod_override.is_empty() else "固定 ")+current_lod.trim_prefix("lod")]

func start() -> void:
	# macOS already loads the padded, multi-resolution icon from the app bundle.
	if DisplayServer.get_name() != "headless" and not OS.has_feature("macos"):
		var icon := Image.new()
		if icon.load_svg_from_string(FileAccess.get_file_as_string("res://classroom.svg")) == OK:
			DisplayServer.set_icon(icon)
	var args := OS.get_cmdline_user_args()
	if args.has("--overlay"):
		overlay = preload("res://overlay/windows_overlay.gd").new()
		overlay.managed = manager != null
		if not overlay.setup(root,args):
			quit(1)
			return
	# Windows can enforce a minimum native window width even when borderless.
	# Keep the render target independent of the presentation window.
	if args.has("--desktop") or args.has("--height"):
		var height := int(args[args.find("--height")+1]) if args.has("--height") else 180
		var size := Vector2i(roundi(height*136./180.),height)
		root.content_scale_size = size
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
		await RenderingServer.frame_post_draw
		if root.get_texture().get_size() != Vector2(size):
			push_error("Desktop render target: " + str(root.get_texture().get_size()))
			quit(1)
			return
	perspective = args.has("--perspective")
	var model := "dense"
	if args.has("--lod"):
		var level := args[args.find("--lod")+1]
		if level not in ["auto","50000","15000","5000"]:
			quit(1)
			return
		model = "lod"+level
	var models := [LOD_FINE,LOD_SMALL] if model == "lodauto" else [model]
	# Mesh geometry and atlas are immutable. Pose materials stay per view.
	if manager and manager.models.has(model):
		var shared: Dictionary = manager.models[model]
		levels = shared.levels
		palm_pad = shared.pad
		clay.shader = shared.shader
		clay.set_shader_parameter("surface_data",shared.atlas)
	else:
		for name in models:
			if not load_model(name):
				quit(1)
				return
		if manager:
			manager.models[model] = {"levels":levels,"pad":palm_pad,"shader":clay.shader,"atlas":clay.get_shader_parameter("surface_data")}
	select_lod(models[0])
	if not parts.has("neck") or not parts.has("blouse") or not parts.has("grip") or parts.grip.get_blend_shape_count() != 1:
		push_error("Rebuild the character with run.py --rebuild")
		quit(1)
		return
	tip = pencil_apex()
	if levels.size() > 1:
		# Keep the fine cheek contact point across swaps, including paused poses.
		prepare_idle()
		resize_lod()
		root.size_changed.connect(resize_lod)
	if args.has("--ssao") or args.has("--no-ao"):
		clay.set_shader_parameter("use_baked",false)
	palm_material = clay.duplicate()
	face_material = clay.duplicate()
	neck_material = clay.duplicate()
	neck_material.set_shader_parameter("neck_skin",true)
	parts.neck.material_override = neck_material
	collar_material = clay.duplicate()
	collar_material.set_shader_parameter("neckline",true)
	parts.collar.material_override = collar_material
	parts.blouse.material_override = collar_material
	hair_material = clay.duplicate()
	parts.hair.material_override = hair_material
	figure.add_child(rig)
	rig.bind_joints(NECK,SHOULDER,ELBOW,CUFF)
	parts.head.material_override = face_material
	parts.grip.material_override = palm_material
	shirt_material = clay.duplicate()
	shirt_material.set_shader_parameter("arm_inverse",Transform3D.IDENTITY)
	shirt_material.set_shader_parameter("upper_arm",Transform3D.IDENTITY)
	shirt_material.set_shader_parameter("seamless_shirt",true)
	parts.shirt.material_override = shirt_material
	paper_material = clay.duplicate()
	paper_material.set_shader_parameter("paper",true)
	paper_material.set_shader_parameter("tip",tip)
	parts.book.material_override = paper_material
	dress(args.has("--blue"))
	root.add_child(figure)
	set_band(Transform3D.IDENTITY,Transform3D.IDENTITY,0.)
	if args.has("--silhouette"):
		# Keep the sleeve's vertex deformation active while inspecting motion.
		for material in [clay, shirt_material, paper_material, palm_material, face_material, hair_material, neck_material, collar_material]:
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
	bubble.visible = false
	root.add_child(bubble)
	if overlay:
		overlay.bubble = bubble
	for mode in PREVIEWS:
		if args.has("--"+mode):
			raised_mode = PREVIEWS[mode]
			target_mode = raised_mode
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
	if overlay:
		if args.has("--profile-overlay"):
			profile_overlay = true
			if overlay.columns > 1:
				var count := int(args[args.find("--students")+1])
				classmates = build_class(count,overlay.columns,overlay.rows)
			RenderingServer.frame_post_draw.connect(overlay.measure_region)
		else:
			RenderingServer.frame_post_draw.connect(overlay.update_region)
		if args.has("--audit-dir"):
			await overlay.audit(self,args[args.find("--audit-dir")+1])
			return
	if args.has("--class-size"):
		var count := int(args[args.find("--class-size")+1])
		if count not in [1,10,20]:
			quit(1)
			return
		await measure_class(count)
		return
	if args.has("--bench-ao"):
		await measure_ao()
		return
	if args.has("--check"):
		check_motion()
		return
	if args.has("--time"):
		pose(float(args[args.find("--time")+1]))
	if args.has("--save") or args.has("--frames"):
		# Exports use exact frame indices, independent of the display clock.
		Engine.max_fps = 0
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		for i in 4:
			await RenderingServer.frame_post_draw
		if args.has("--save"):
			quit(root.get_texture().get_image().save_png(args[args.find("--save")+1]))
			return
		var folder := args[args.find("--frames")+1]
		var demo := args.has("--cycle")
		var thinking := args.has("--thinking")
		if thinking:
			motion_seed = 0
		for mode in PREVIEWS:
			if args.has("--"+mode+"-cycle"):
				demo = true
				raised_mode = PREVIEWS[mode]
		var reel := args.has("--reel")
		var turntable := args.has("--turntable")
		for i in (576 if reel else (288 if demo else 144)):
			if thinking:
				pose(2.*PERIOD-2.+i/30.)
			elif turntable:
				figure.rotation.y = TAU*i/144.
				center_model()
			elif reel:
				reel_frame(i)
			elif demo and i >= 54 and i < 198:
				write_time = 54./30.
				var elapsed := (i-54)/30.
				blend = clampf(minf(elapsed,PERIOD-elapsed)/.94,0.,1.)
				pose(write_time+elapsed)
			else:
				blend = 1. if target_mode != Mode.WRITE else 0.
				pose(i/30.0)
			await RenderingServer.frame_post_draw
			var result := root.get_texture().get_image().save_png(folder.path_join("%03d.png"%i))
			if result != OK:
				quit(1)
				return
		quit()
	else:
		root.title = "AI 一小  ·  C 换装  ·  W 托腮  ·  D 成功  ·  I 空闲  ·  E 出错  ·  Space 暂停"
		if levels.size() > 1:
			resize_lod()
		if args.has("--orca-node") or args.has("--orca-replay") or args.has("--classroom-demo"):
			live = preload("res://classroom/classroom_live.gd").new()
			live.setup(self,args)
			if live.replay:
				var replay = load("res://tests/project_replay.gd") if live.projects else load("res://tests/orca_replay.gd")
				await replay.new().run(self,live,args[args.find("--orca-replay")+1])
				return
		root.window_input.connect(handle)
		playing = true
		if live and live.demo and args.has("--demo-check"):
			await live.demo.check(self,live)
			return
		if live and not live.feed.fixture.is_empty():
			await load("res://tests/orca_integration.gd").new().run(self,live)
			return
		if overlay and args.has("--profile-overlay"):
			await overlay.profile(self)

func dress(enabled: bool) -> void:
	blue = enabled
	set_hair(blue)
	set_uniform(blue)
	set_skin(blue)
	parts.flower.visible = blue

func set_hair(enabled: bool) -> void:
	parts.buns.visible = enabled
	hair_material.set_shader_parameter("dark_hair",enabled)

func set_uniform(enabled: bool) -> void:
	parts.collar.visible = not enabled
	parts.blouse.visible = enabled
	for material in [clay,shirt_material]:
		material.set_shader_parameter("blue_uniform",enabled)

func set_skin(enabled: bool) -> void:
	for material in [clay,face_material,palm_material,neck_material]:
		material.set_shader_parameter("warm_skin",enabled)

func reel_frame(i: int) -> void:
	# Four equal segments. Each starts with a quarter of the writing loop and
	# preserves that pen position through the following round trip.
	var segment := floori(i/144.)
	raised_mode = [Mode.WAIT,Mode.DONE,Mode.IDLE,Mode.ERROR][segment]
	var frame := i%144
	write_time = (segment+1)*PERIOD/4.
	blend = clampf(minf(frame-36,144-frame)/28.,0.,1.)
	pose(segment*PERIOD/4.+frame/30. if frame <= 36 else (frame-36)/30.)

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

func prepare_idle() -> void:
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

func done_pose(t: float) -> void:
	write_pose(write_time)
	var w := TAU*t/PERIOD
	var up := smoothstep(.03,.81,blend)
	var settle := sin(PI*smoothstep(.58,1.,blend))
	var lift := .73+.06*sin(2.*w)+.13*settle
	# Carry the elbow with the upper arm. Rotate the entire forearm, hand
	# and pencil about that joint, retaining the current writing offset.
	var upper := around(SHOULDER,Basis(Vector3.BACK,-lift*up))
	var bend := Basis(Vector3.RIGHT,-.17)*Basis(Vector3.UP,-.94)*Basis(Vector3.BACK,.36)
	var arm := upper*blend_at(parts.grip.transform,around(ELBOW,bend),ELBOW,up)
	var look := around(NECK,Basis(Vector3.BACK,-.097)*Basis(Vector3.RIGHT,-.155+.035*cos(2.*w)))
	var head := blend_at(parts.head.transform,look,NECK,smoothstep(0.,.7,blend))
	var blink := 1.-.94*exp(-pow((fposmod(t,PERIOD)/PERIOD-.76)/.016,2))
	apply_pose(arm,arm,head,lerpf(float(clay.get_shader_parameter("eyelid")),blink,up),up,0.,false,upper)

func rest_pose(t: float) -> void:
	write_pose(write_time)
	var u := fposmod(t,PERIOD)/PERIOD
	var w := TAU*u
	var release := smoothstep(0.,.58,blend)
	var reach := smoothstep(.18,.92,blend)
	var shift := smoothstep(.12,1.,blend)
	# Keep the pencil across the near edge of the page, clear of both hands.
	var flat := Basis(Quaternion(SHAFT.normalized(),Vector3.LEFT))
	var rest := Transform3D(flat,Vector3(.045,PAGE_BASE+.174,2.139)-flat*tip)
	var pencil := blend_at(parts.pencil.transform,rest,tip,release)
	pencil.origin.y += .11*sin(PI*release)
	var palm := Basis(Vector3.UP,.51)*Basis(Vector3.RIGHT,.054)
	var wrist := Vector3(-1.175,3.235,.949)
	var arm := blend_at(parts.shirt.transform,Transform3D(palm,wrist-palm*CUFF),CUFF,reach)
	arm.origin.y += .16*sin(PI*reach)
	var gaze := tanh(1.8*sin(w))
	var yaw := .325*gaze
	var tilt := -.138+.043*cos(2.*w)
	var roll := -.084*gaze
	var blink := 1.-.94*exp(-pow((u-.46)/.017,2))-.95*exp(-pow((u-.94)/.015,2))
	if raised_mode == Mode.ERROR:
		var shake := exp(-pow((u-.42)/.18,2))*sin(4.*w)
		yaw = .196*shake
		tilt = .325+.046*cos(w)+.076*sin(PI*shift)
		roll = .082+.031*sin(w)
		blink = .69-.59*exp(-pow((u-.42)/.125,2))
		face_material.set_shader_parameter("worry",shift)
	var look := around(NECK,Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,roll)*Basis(Vector3.RIGHT,tilt))
	var head := blend_at(parts.head.transform,look,NECK,shift)
	var eye := lerpf(float(clay.get_shader_parameter("eyelid")),blink,shift)
	apply_pose(arm,pencil,head,eye,release,reach,false)

# Bend from the waist, then turn the skull on the neck joint.
const WAIST := Vector3(0,2.12,-.24)
const NOSE := Vector3(0,4.51,1.53)

func sleep_pose(t: float) -> void:
	write_pose(write_time)
	var w := TAU*fposmod(t,PERIOD)/PERIOD
	var breath := .5-.5*cos(w)
	var release := smoothstep(0.,.43,blend)
	var reach := smoothstep(.1,.68,blend)
	var sink := smoothstep(.10,1.,blend)
	var flat := Basis(Quaternion(SHAFT.normalized(),Vector3.LEFT))
	var rest := Transform3D(flat,Vector3(.045,PAGE_BASE+.174,2.139)-flat*tip)
	var pencil := blend_at(parts.pencil.transform,rest,tip,release)
	pencil.origin.y += .12*sin(PI*release)
	var palm := Basis(Vector3.UP,.58)*Basis(Vector3.RIGHT,.04)
	var wrist := Vector3(-1.05,3.27,1.28)
	var arm := blend_at(parts.shirt.transform,Transform3D(palm,wrist-palm*CUFF),CUFF,reach)
	arm.origin.y += .11*sin(PI*reach)
	# The neck base follows both shoulders. The skull can turn without
	# translating away from the upper vertebra, even mid-transition.
	var waist := Basis(Vector3.BACK,.087*sink)*Basis(Vector3.RIGHT,(.59-.019*breath)*sink)
	var torso := around(WAIST,waist)
	var nod := smoothstep(.09,.94,blend)
	var side := smoothstep(.23,.95,blend)
	var start: Basis = parts.head.transform.basis
	var neck_bend := start.slerp(Basis.IDENTITY,.42).slerp(Basis(Vector3.RIGHT,-.14),nod)
	var neck := torso*around(NECK,neck_bend)
	var gaze := Basis(Vector3.RIGHT,-.585*nod)*Basis(Vector3.UP,.255*side)*Basis(Vector3.BACK,.49*side)
	var chin := start.slerp(Basis.IDENTITY,nod)*gaze
	var head := neck*around(Rig.SKULL_BASE,neck_bend.inverse()*chin)
	var close := smoothstep(.24,.72,blend)
	var blink := lerpf(float(clay.get_shader_parameter("eyelid")),.015,close)
	face_material.set_shader_parameter("sleeping",close)
	apply_pose(arm,pencil,head,blink,release,reach,false,Transform3D.IDENTITY,torso,neck)
	if blend > .71:
		var nose: Vector3 = parts.head.to_global(NOSE)
		var anchor := camera.unproject_position(nose)
		var unit := anchor.distance_to(camera.unproject_position(nose+camera.basis.x*parts.head.global_basis.x.length()))
		bubble.breathe(anchor,unit,breath,smoothstep(.71,1.,blend))

func pose(t: float) -> void:
	if raised_mode in [Mode.DONE,Mode.ERROR,Mode.WAIT] and blend > .32:
		bubble.present(raised_mode == Mode.ERROR,t/PERIOD,smoothstep(.32,.86,blend),raised_mode == Mode.WAIT)
	elif raised_mode != Mode.SLEEP or blend <= .71:
		bubble.visible = false
	face_material.set_shader_parameter("sleeping",0.)
	face_material.set_shader_parameter("worry",0.)
	if blend > 0. and raised_mode == Mode.SLEEP:
		sleep_pose(t)
		return
	if blend > 0. and raised_mode in [Mode.WAIT,Mode.ERROR]:
		rest_pose(t)
		return
	if raised_mode == Mode.DONE and blend > 0.:
		done_pose(t)
		return
	if blend <= 0.:
		write_pose(t)
		return
	prepare_idle()
	var u := fposmod(t,PERIOD)/PERIOD
	var w := TAU*u
	var look := Basis(Vector3.UP,.108*sin(w))*Basis(Vector3.BACK,.059*sin(2.*w))
	# Keep the neck rooted. The palm follows the cheek's small arc.
	var head := around(NECK,look)*lean
	var resting_arm := support
	resting_arm.origin += head*cheek-contact
	var blink := 1.-.94*exp(-pow((u-.36)/.016,2))-.92*exp(-pow((u-.83)/.018,2))
	if blend >= 1.:
		apply_pose(resting_arm,parked,head,blink,1.,1.)
		return

	# Lay the pencil down first. The elbow stays planted as the wrist rises.
	write_pose(write_time)
	var release := smoothstep(0.,.49,blend)
	var reach := smoothstep(.25,.94,blend)
	var shift := smoothstep(.16,1.,blend)
	var pencil := blend_at(parts.pencil.transform,parked,tip,release)
	pencil.origin.y += .087*sin(PI*release)
	var arm := blend_at(parts.shirt.transform,resting_arm,CUFF,reach)
	arm.origin += Vector3(-.13,.13,.16)*sin(PI*reach)
	arm.origin.y += .081*sin(PI*release)
	head = blend_at(parts.head.transform,head,NECK,shift)
	var writing_blink := float(clay.get_shader_parameter("eyelid"))
	apply_pose(arm,pencil,head,lerpf(writing_blink,blink,shift),release,reach)

func advance(dt: float) -> void:
	if blend == 0. and target_mode != Mode.WRITE:
		raised_mode = target_mode
		write_time = phase
	var target := 1. if target_mode == raised_mode else 0.
	if blend != target:
		blend = move_toward(blend,target,dt/.94)
		if blend == 0.:
			phase = write_time
	else:
		phase += dt
	pose(phase)

func toggle_mode(mode: Mode) -> void:
	target_mode = Mode.WRITE if target_mode == mode else mode
	if not playing:
		if blend == 0.:
			write_time = phase
		if target_mode != Mode.WRITE:
			raised_mode = target_mode
		else:
			phase = write_time
		blend = 1. if target_mode != Mode.WRITE else 0.
		pose(phase)

# Every few lines, stay at the apex of the pen lift to think. The easing
# joins the original stroke at full speed and reaches zero speed at the hold.
func write_pose(t: float) -> void:
	var thought := 0.
	var glance := 0.
	if motion_seed >= 0:
		const PAUSE := 1.24
		const BRAKE := .18
		var lines := 2+motion_seed%4
		var cycle := PERIOD*lines+PAUSE
		var turn := floori(t/cycle)
		var local := fposmod(t,cycle)
		var apex := PERIOD*(lines-.1)
		var elapsed := local-apex
		if elapsed >= PAUSE+BRAKE*.5:
			t = local-PAUSE
		elif elapsed > -BRAKE*.5:
			var stop := clampf(elapsed/BRAKE+.5,0.,1.)
			var go := clampf((elapsed-PAUSE)/BRAKE+.5,0.,1.)
			t = apex-.5*BRAKE*(1.-stop)*(1.-stop)+.5*BRAKE*go*go
			thought = smoothstep(-.09,.45,elapsed)*(1.-smoothstep(.76,1.33,elapsed))
			var side := 1. if (turn+(motion_seed >> 2))%2 == 0 else -1.
			glance = side*smoothstep(.02,.56,elapsed)*(1.-smoothstep(.69,1.23,elapsed))
		else:
			t = local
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
	var tilt := .061-.029*cos(w*2)-.073*lift-.205*thought
	var head := around(NECK,Basis(Vector3.UP,.185*(.5-along)+.29*glance)*Basis(Vector3.RIGHT,tilt)*Basis(Vector3.BACK,-.065*glance))
	var blink := 1.0-.93*exp(-pow((u-.869)/.015,2))
	apply_pose(arm,arm,head,blink,lift)

func apply_pose(arm: Transform3D, pencil: Transform3D, head: Transform3D, blink: float, lift: float, opening := 0., turn_palm := true,
		upper := Transform3D.IDENTITY, torso := Transform3D.IDENTITY, bent_neck := Transform3D.IDENTITY) -> void:
	var holding := arm == pencil
	if bent_neck == Transform3D.IDENTITY:
		bent_neck = around(NECK,Basis.IDENTITY.slerp(head.basis,.58))
	var neck := rig.drive(Rig.Joint.NECK,bent_neck)
	head = rig.drive(Rig.Joint.HEAD,head)
	neck_material.set_shader_parameter("skull",head)
	for material in [neck_material,collar_material,shirt_material]:
		material.set_shader_parameter("neck_pose",neck)
		material.set_shader_parameter("torso_pose",torso)
	shirt_material.set_shader_parameter("upper_arm",rig.drive(Rig.Joint.UPPER,upper))
	arm = rig.drive(Rig.Joint.FOREARM,arm)
	var spread := smoothstep(.0,.78,opening)
	var grip := arm
	if turn_palm and opening > 0.:
		var turn := Basis(Vector3.BACK,forearm_roll*smoothstep(.04,.94,opening))
		var swing := Basis(Quaternion.IDENTITY.slerp(wrist_swing,smoothstep(.32,1.,opening)))
		# One shared pivot in cuff space, including all intermediate frames.
		grip = arm*around(CUFF,swing*turn)
	grip = rig.drive(Rig.Joint.HAND,grip)
	if holding:
		pencil = grip
	parts.grip.transform = grip
	parts.grip.set_blend_shape_value(0,spread)
	palm_material.set_shader_parameter("palm_open",spread)
	set_band(arm,grip,spread)
	parts.shirt.transform = arm
	shirt_material.set_shader_parameter("arm_inverse",arm.affine_inverse())
	parts.pencil.transform = pencil
	paper_material.set_shader_parameter("tip",pencil*tip)
	paper_material.set_shader_parameter("raise",lift)
	for part in [parts.head,parts.hair,parts.buns,parts.flower]:
		part.transform = head
	clay.set_shader_parameter("eyelid",blink)
	face_material.set_shader_parameter("eyelid",blink)
	parts.eyes.transform = head*around(Vector3(0,4.705,0),Basis.from_scale(Vector3(1,blink,1)))

func set_band(arm: Transform3D, grip: Transform3D, spread: float) -> void:
	# Only bend the band toward the heel. Rolling it with the thumb would
	# wind the shirt around the forearm. The sleeve end shares this pivot.
	var heel := GRIP_HEEL.lerp(OPEN_HEEL,spread)
	var axis := arm.basis.transposed()*grip.basis*heel.normalized()
	var tilt := Quaternion.IDENTITY.slerp(Quaternion(Vector3.BACK,axis),.65)
	var band := around(CUFF,Basis(tilt))
	parts.arm.transform = rig.drive(Rig.Joint.CUFF,arm*band)
	assert(parts.arm.transform.is_equal_approx(arm*band))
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
	target_mode = Mode.WRITE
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
	check_thinking()
	check_idle()
	check_done()
	check_rest()
	check_sleep()
	check_wardrobe()
	check_neck()
	if levels.size() > 1:
		check_lod()
	print("PASS 144 poses, max contact error @180px=",error," lift=",highest)
	quit()

func check_lod() -> void:
	var original := blue
	for height in [180,145,120,145,180]:
		var prior := current_lod
		choose_lod(height)
		assert(current_lod == (prior if height == 145 else (LOD_SMALL if height == 120 else LOD_FINE)))
	var event := InputEventKey.new()
	event.keycode = KEY_L
	event.pressed = true
	for expected in [LOD_SMALL,LOD_FINE,""]:
		handle(event)
		assert(lod_override == expected)
		if expected != "":
			choose_lod(320 if expected == LOD_SMALL else 120)
			assert(current_lod == expected)
	for outfit in [false,true]:
		dress(outfit)
		for i in range(0,576,6):
			reel_frame(i)
			var spread: float = parts.grip.get_blend_shape_value(0)
			var wrist: Transform3D = parts.grip.transform
			var pen: Transform3D = parts.pencil.transform
			var head: Transform3D = parts.head.transform
			var time := phase
			choose_lod(120 if current_lod == LOD_FINE else 180)
			assert(parts.grip.mesh == levels[current_lod][0].grip)
			assert(parts.grip.get_blend_shape_value(0) == spread)
			assert(parts.grip.transform == wrist and parts.pencil.transform == pen)
			assert(parts.head.transform == head and phase == time)
			assert(parts.blouse.visible == outfit and parts.collar.visible != outfit)
			assert(pencil_apex().is_equal_approx(tip))
			check_wrist()
	dress(original)
	resize_lod()
	print("PASS LOD: 192 switches, both outfits, hysteresis and manual override")

func check_neck() -> void:
	var original := blue
	var max_drift := 0.
	var rest_length := NECK.distance_to(Rig.SKULL_BASE)
	for outfit in [false,true]:
		dress(outfit)
		var collar: MeshInstance3D = parts.blouse if blue else parts.collar
		assert(collar.visible and collar.material_override == collar_material)
		assert(collar_material.get_shader_parameter("neckline"))
		assert(parts.neck.material_override == neck_material)
		for mode in [Mode.WRITE,Mode.WAIT,Mode.IDLE,Mode.DONE,Mode.ERROR]:
			raised_mode = mode
			blend = 0. if mode == Mode.WRITE else 1.
			var motion := 0.
			var start := Vector3.ZERO
			for i in 144:
				pose(i/30.)
				var head: Transform3D = parts.head.transform
				var neck: Transform3D = collar_material.get_shader_parameter("neck_pose")
				var skull := rig.get_bone_global_pose(Rig.Joint.HEAD).origin
				assert(neck == neck_material.get_shader_parameter("neck_pose"))
				assert(neck == shirt_material.get_shader_parameter("neck_pose"))
				assert(head == neck_material.get_shader_parameter("skull"))
				assert(absf(skull.distance_to(NECK)-rest_length) < .0001)
				max_drift = maxf(max_drift,(head*NECK).distance_to(NECK))
				assert((neck*NECK).distance_to(NECK) < .0001)
				var rim := neck*Vector3(.32,3.94,.44)
				if i == 0:
					start = rim
				motion = maxf(motion,rim.distance_to(start))
				if mode == Mode.IDLE:
					assert((parts.grip.transform*palm_pad).distance_to(head*cheek) < .001)
			assert(motion > .005)
	assert(max_drift < .0001)
	dress(original)
	print("PASS neck: 1440 poses, fixed base, collar motion and cheek contact. Max drift=",max_drift)

func check_wardrobe() -> void:
	var original := blue
	assert(rig.get_bone_count() == 7)
	# Both collars must reach the sides and back of the neck.
	for part in [parts.collar,parts.blouse]:
		var bounds: AABB = part.mesh.get_aabb()
		assert(bounds.position.z < -.55 and bounds.end.z > .56)
		assert(bounds.position.x < -.60 and bounds.end.x > .60)
	for i in 576:
		dress(false)
		reel_frame(i)
		var head: Transform3D = parts.head.transform
		var wrist: Transform3D = parts.grip.transform
		var pen: Transform3D = parts.pencil.transform
		assert(parts.collar.visible and not parts.blouse.visible)
		dress(true)
		assert(parts.buns.visible and parts.blouse.visible and parts.flower.visible)
		assert(not parts.collar.visible)
		reel_frame(i)
		assert(parts.buns.transform == head and parts.flower.transform == head)
		assert(parts.grip.transform == wrist and parts.pencil.transform == pen)
		assert((rig.get_bone_global_pose(Rig.Joint.HAND).origin-wrist*CUFF).length() < .001)
		assert(rig.get_bone_global_pose(Rig.Joint.HEAD).origin.distance_to(head*Rig.SKULL_BASE) < .001)
		check_wrist()
	for mask in 16:
		set_hair(bool(mask & 1))
		set_uniform(bool(mask & 2))
		set_skin(bool(mask & 4))
		parts.flower.visible = bool(mask & 8)
		assert(parts.buns.visible == bool(mask & 1))
		assert(parts.collar.visible != parts.blouse.visible)
		assert(parts.blouse.visible == bool(mask & 2))
		for material in [clay,face_material,palm_material,neck_material]:
			assert(material.get_shader_parameter("warm_skin") == bool(mask & 4))
	dress(original)
	print("PASS wardrobe: 576 matched poses, 16 combinations and 7 joints")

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

func check_thinking() -> void:
	for seed: int in [0,7]:
		motion_seed = seed
		var apex := (2+seed%4-.1)*PERIOD
		var previous := Vector3.ZERO
		var last_head := Basis.IDENTITY
		for i in 100:
			pose(apex-.5+i/45.)
			var point: Vector3 = parts.pencil.transform*tip
			var head: Basis = parts.head.transform.basis
			if i:
				assert(previous.distance_to(point)<.11)
				assert(last_head.get_rotation_quaternion().angle_to(head.get_rotation_quaternion())<.05)
			if i >= 23 and i <= 77:
				assert(point.y > PAGE_BASE+.16)
			assert(parts.grip.transform == parts.pencil.transform)
			check_wrist()
			last_head = head
			previous = point
	motion_seed = -1
	print("PASS thinking: continuous pen lift, wrist and neck")

func check_idle() -> void:
	raised_mode = Mode.IDLE
	target_mode = Mode.IDLE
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
		target_mode = Mode.WRITE
		pose(phase)
		var original: Transform3D = parts.pencil.transform
		for direction in 2:
			toggle_mode(Mode.IDLE)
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
	print("PASS 144 idle poses, cheek contact, pencil rest and 232 wrist samples")

func check_raised_arm() -> void:
	check_wrist()
	var upper: Transform3D = shirt_material.get_shader_parameter("upper_arm")
	var grip: Transform3D = parts.grip.transform
	var elbow := grip*ELBOW
	var wrist := grip*CUFF
	var angle := rad_to_deg((SHOULDER-elbow).angle_to(wrist-elbow))
	assert(is_equal_approx(elbow.distance_to(wrist),ELBOW.distance_to(CUFF)))
	assert(grip == parts.pencil.transform)
	if blend >= .81:
		assert(elbow.distance_to(upper*ELBOW) < .001)
		assert(angle > 115. and angle < 165.)
		assert(wrist.y > elbow.y and elbow.y > ELBOW.y+.25)

func check_done() -> void:
	for time in [0.,1.9,3.8,4.25]:
		phase = time
		pose(time)
		var original: Transform3D = parts.pencil.transform
		for direction in 2:
			toggle_mode(Mode.DONE)
			for frame in 29:
				advance(1./30.)
				check_raised_arm()
				assert((parts.pencil.transform*tip).y >= PAGE_BASE)
			assert(bubble.visible == (direction == 0))
		assert(original.is_equal_approx(parts.pencil.transform))
	toggle_mode(Mode.DONE)
	advance(1.)
	for frame in 144:
		pose(frame/30.)
		check_raised_arm()
		check_bubble(false)
	toggle_mode(Mode.IDLE)
	for frame in 60:
		advance(1./30.)
	assert(blend == 1. and raised_mode == Mode.IDLE and not bubble.visible)
	print("PASS 144 completion poses, 232 transition samples and switch to idle")

func check_bubble(error: bool) -> void:
	assert(bubble.visible and bubble.is_error == error)
	var bounds := root.get_visible_rect()
	for corner in [Vector2(-20,-18),Vector2(20,20)]:
		assert(bounds.has_point(bubble.transform*corner))

func check_rest() -> void:
	toggle_mode(Mode.IDLE)
	advance(1.)
	for mode in [Mode.WAIT,Mode.ERROR]:
		for time in [0.,1.9,3.8,4.25]:
			phase = time
			pose(time)
			var original: Transform3D = parts.grip.transform
			for direction in 2:
				toggle_mode(mode)
				for frame in 29:
					advance(1./30.)
					check_wrist()
					assert((parts.pencil.transform*tip).y >= PAGE_BASE)
					assert(bubble.visible == (blend > .32))
				assert(blend == (1. if direction == 0 else 0.))
			assert(parts.grip.transform.is_equal_approx(original))
			assert(parts.pencil.transform.is_equal_approx(original))
			assert(is_zero_approx(face_material.get_shader_parameter("worry")))
		toggle_mode(mode)
		advance(1.)
		pose(0.)
		var first: Transform3D = parts.head.transform
		var rest: Transform3D = parts.pencil.transform
		var yaw_range := Vector2(1.,-1.)
		for frame in 144:
			pose(frame/30.)
			check_wrist()
			if mode == Mode.ERROR:
				check_bubble(true)
			assert(parts.pencil.transform.is_equal_approx(rest))
			assert(is_equal_approx(parts.grip.get_blend_shape_value(0),1.))
			assert(parts.grip.transform.basis.y.y > .98)
			var facing: Vector3 = parts.head.transform.basis.z
			assert(facing.y > .08 if mode == Mode.WAIT else facing.y < -.25)
			yaw_range.x = minf(yaw_range.x,facing.x)
			yaw_range.y = maxf(yaw_range.y,facing.x)
		assert(yaw_range.y-yaw_range.x > (.5 if mode == Mode.WAIT else .25))
		pose(PERIOD)
		assert(parts.head.transform.is_equal_approx(first))
		toggle_mode(mode)
		advance(1.)
	print("PASS waiting and error: 288 poses, 464 transitions, pencil rest and loop closure")

func check_sleep_neck() -> void:
	var torso: Transform3D = shirt_material.get_shader_parameter("torso_pose")
	var neck := rig.get_bone_global_pose(Rig.Joint.NECK).origin
	var skull := rig.get_bone_global_pose(Rig.Joint.HEAD).origin
	assert(neck.distance_to(torso*NECK) < .0001)
	assert(absf(neck.distance_to(skull)-NECK.distance_to(Rig.SKULL_BASE)) < .0001)
	assert(skull.distance_to(parts.head.transform*Rig.SKULL_BASE) < .0001)

func check_sleep() -> void:
	target_mode = Mode.SLEEP
	for frame in 30:
		advance(1./30.)
		check_wrist()
		check_sleep_neck()
		assert((parts.pencil.transform*tip).y >= PAGE_BASE)
	assert(raised_mode == Mode.SLEEP and blend == 1.)
	pose(0.)
	var first: Transform3D = parts.head.transform
	var small: float = bubble.scale.x
	var pencil: Transform3D = parts.pencil.transform
	for i in 144:
		pose(i/30.)
		check_sleep_neck()
		assert(bubble.visible and bubble.sleeping)
		assert(parts.pencil.transform.is_equal_approx(pencil))
		assert(parts.head.transform == parts.hair.transform)
		assert(bubble.position.distance_to(camera.unproject_position(parts.head.to_global(NOSE))) < .01)
		assert(face_material.get_shader_parameter("sleeping") == 1.)
		if i == 72:
			assert(bubble.scale.x > 1.8*small)
			assert((parts.head.transform*NOSE).y > (first*NOSE).y)
	pose(PERIOD)
	assert(parts.head.transform.is_equal_approx(first))
	assert(is_equal_approx(small,bubble.scale.x))
	target_mode = Mode.WRITE
	for frame in 30:
		advance(1./30.)
		check_sleep_neck()
	assert(not bubble.visible and face_material.get_shader_parameter("sleeping") == 0.)
	print("PASS sleep: closed eyes, head tracking, breath cycle and wake-up")

func advance_view(dt: float) -> bool:
	if playing:
		if live:
			live.tick(self,dt)
		elif profile_overlay:
			var start := Time.get_ticks_usec()
			if classmates.is_empty():
				advance(dt)
			else:
				phase += dt
				animate_class(classmates,phase)
			overlay.motion.append(Time.get_ticks_usec()-start)
		else:
			advance(dt)
	return false

func handle(event: InputEvent) -> void:
	if profile_overlay:
		return
	if overlay and overlay.dragging:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			overlay.end_drag(true)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			if overlay.end_drag(false):
				live.save_dock(overlay)
		return
	if overlay and event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_RIGHT:
				if live and live.projects and not event.ctrl_pressed:
					live.click(self,event)
				else:
					quit()
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE:
				if live:
					live.click(self,event)
				elif event.button_index == MOUSE_BUTTON_LEFT:
					toggle_mode(Mode.WAIT)
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				var direction := 1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1
				if live:
					live.zoom(self,direction)
				else:
					overlay.zoom(direction)
		return
	if overlay and event is InputEventMouseMotion:
		return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		figure.rotate_y(event.relative.x*.01)
		center_model()
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			quit()
		elif event.keycode == KEY_W:
			toggle_mode(Mode.WAIT)
		elif event.keycode == KEY_D:
			toggle_mode(Mode.DONE)
		elif event.keycode == KEY_I:
			toggle_mode(Mode.IDLE)
		elif event.keycode == KEY_S:
			toggle_mode(Mode.SLEEP)
		elif event.keycode == KEY_E:
			toggle_mode(Mode.ERROR)
		elif event.keycode == KEY_C:
			dress(not blue)
		elif event.keycode == KEY_L and levels.size() > 1:
			lod_override = {"":LOD_SMALL,LOD_SMALL:LOD_FINE,LOD_FINE:""}[lod_override]
			resize_lod()
		elif event.keycode == KEY_1:
			set_hair(not parts.buns.visible)
		elif event.keycode == KEY_2:
			set_uniform(not parts.blouse.visible)
		elif event.keycode == KEY_3:
			set_skin(not clay.get_shader_parameter("warm_skin"))
		elif event.keycode == KEY_4:
			parts.flower.visible = not parts.flower.visible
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
	ao_material.shader = load("res://render/ssao.gdshader")
	ao_material.render_priority = 100
	pass_node.material_override = ao_material
	root.add_child(pass_node)

func build_class(count: int, columns: int, rows: int, students: Array = []) -> Array:
	var height := FRONT_VIEW.z*rows
	camera.fov = rad_to_deg(2*atan(height/(2*FRONT_VIEW.w)))
	ao_material.set_shader_parameter("view_height",height)
	var origin := figure.position
	for i in range(students.size(),count):
		var student: Node3D = figure if i == 0 else figure.duplicate()
		if i > 0:
			root.add_child(student)
		var nodes := {}
		var copies := {}
		var skeleton: Skeleton3D
		for child in student.get_children():
			if child is Skeleton3D:
				skeleton = child
			elif child is MeshInstance3D:
				nodes[String(child.name)] = child
				var source: Material = child.material_override
				if not copies.has(source):
					copies[source] = source.duplicate()
				child.material_override = copies[source]
		var x := i%columns-(columns-1)*.5
		var y := (rows-1)*.5-floorf(float(i)/columns)
		student.position = origin+camera.basis.x*(x*FRONT_VIEW.z*136./180.)+camera.basis.y*(y*FRONT_VIEW.z)
		students.append([nodes,skeleton])
	return students

func use_student(student: Array) -> void:
	parts = student[0]
	rig = student[1]
	clay = parts.eyes.material_override
	hair_material = parts.hair.material_override
	shirt_material = parts.shirt.material_override
	collar_material = parts.collar.material_override
	neck_material = parts.neck.material_override
	palm_material = parts.grip.material_override
	paper_material = parts.book.material_override
	face_material = parts.head.material_override

func animate_class(students: Array, seconds: float) -> void:
	for i in students.size():
		use_student(students[i])
		write_pose(seconds+i*13./30.)

func measure_class(count: int) -> void:
	# Shared meshes and atlas, independent materials, joints and writing phase.
	var columns := mini(5,count)
	var rows := ceili(float(count)/columns)
	var size := Vector2i(columns*136,rows*180)
	root.content_scale_size = size
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var students := build_class(count,columns,rows)
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var samples := PackedFloat64Array()
	var previous := Time.get_ticks_usec()
	for frame in 192:
		animate_class(students,frame/30.)
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if frame >= 48:
			samples.append((now-previous)*.001)
		previous = now
	assert(root.get_texture().get_size() == Vector2(size))
	samples.sort()
	print("CLASS ",count," size=",size," median_ms=",samples[72]," p95_ms=",samples[136],
		" primitives=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var args := OS.get_cmdline_user_args()
	if args.has("--save"):
		quit(root.get_texture().get_image().save_png(args[args.find("--save")+1]))
	else:
		quit()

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
