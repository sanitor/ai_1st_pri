extends SceneTree

const F := preload("fixture.gd")
const Motion := preload("motion.gd")
var config := CharacterConfig.new()
var library := Motion.new().library()
var seats: Array[Node3D] = []
var inspect := "--inspect" in OS.get_cmdline_user_args()
var demo := inspect or "--demo" in OS.get_cmdline_user_args()
var uniform := "ShirtA"

func _initialize() -> void:
	call_deferred("run")

func box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat
	node.mesh = mesh
	parent.add_child(node)
	node.position = pos
	return node

func skeleton(seat: Node3D) -> Skeleton3D:
	return seat.get_node("Skeleton3D")

func player(seat: Node3D) -> AnimationPlayer:
	return seat.get_node("Player")

# Configura adds every supplied mesh. Feed only changed slots and keep
# the other instances, including the animated base mesh, intact.
func replace_slot(seat: Node3D, slot: String, id: String) -> void:
	var sk := skeleton(seat)
	if seat.has_meta(slot):
		var old: MeshInstance3D = seat.get_meta(slot)
		if old.name == id:
			return
		old.free()
	var state := CharacterState.new()
	state.active_meshes.assign(["res://%s.tscn" % id])
	CharacterStateApplier.apply(state,config,seat)
	seat.set_meta(slot,sk.get_node(id))

func face(seat: Node3D, spacing: float) -> void:
	var state := CharacterState.new()
	state.record("eyes", spacing)
	CharacterStateApplier.apply(state,config,seat)

func change_uniform() -> void:
	uniform = "ShirtB" if uniform == "ShirtA" else "ShirtA"
	for seat in seats:
		replace_slot(seat,"shirt",uniform)

func play(seat: Node3D, action: String) -> void:
	player(seat).play(action)
	player(seat).advance(0)
	seat.get_meta("pen").visible = action == "working"

func spawn(seat: Node3D, first: bool) -> void:
	root.add_child(seat)
	seats.append(seat)
	seat.position.x = -1.12 if first else 1.12
	var sk := skeleton(seat)
	sk.owner = seat  # Configura searches owned children after duplication.
	var animator := AnimationPlayer.new()
	animator.name = "Player"
	animator.add_animation_library("", library)
	seat.add_child(animator)
	box(seat,Vector3(2.12,0.1,1.4),Vector3(0,-0.05,0),Color("89755f")).name = "Desk"
	var palm := BoneAttachment3D.new()
	sk.add_child(palm)
	palm.bone_name = "Palm"
	var pen := box(palm,Vector3(0.035,0.44,0.035),Vector3.ZERO,Color("d97424"))
	seat.set_meta("pen",pen)
	replace_slot(seat,"shirt",uniform)
	replace_slot(seat,"hair","HairA" if first else "HairB")
	replace_slot(seat,"face","Face")
	face(seat,0.2 if first else 0.8)
	play(seat,"working" if first else "waiting_user")

func pose(seat: Node3D, bone: String) -> Transform3D:
	var sk := skeleton(seat)
	return sk.get_bone_global_pose(sk.find_bone(bone))

func check_contacts() -> void:
	var a := seats[0]
	var b := seats[1]
	var worst_tip := 0.0
	var worst_face := 0.0
	var travel := 0.0
	var desk := a.get_node("Desk") as MeshInstance3D
	var top := desk.position.y + desk.get_aabb().end.y
	var pen: MeshInstance3D = a.get_meta("pen")
	# Allow deferred BoneAttachment3D updates to finish after seeking.
	for i in 120:
		for seat in seats:
			player(seat).seek(i/60.0,true)
		await process_frame
		await process_frame
		var tip := a.to_local(pen.to_global(Vector3.UP * pen.get_aabb().position.y))
		travel = maxf(travel, absf(tip.x))
		assert(absf(tip.x) < 1 and absf(tip.z) < 0.7)
		worst_tip = maxf(worst_tip, absf(tip.y-top))
		var palm := pose(b,"Palm") * (Vector3.FORWARD * F.HAND_RADIUS)
		var target := pose(b,"Head") * F.CHEEK
		worst_face = maxf(worst_face,palm.distance_to(target))
	assert(travel > 0.13)
	for height in [120,180]:
		var errors: Vector2 = Vector2(worst_tip,worst_face) * height/2.0
		print("CONTACT height=",height," tip/cheek px=",errors)
		assert(errors.x < 0.5 and errors.y < 0.5)

func check_slots() -> void:
	var a := seats[0]
	var b := seats[1]
	var count := skeleton(a).get_child_count()
	var other_face: MeshInstance3D = b.get_meta("face")
	var other_hair: MeshInstance3D = b.get_meta("hair")
	var original_face: MeshInstance3D = a.get_meta("face")
	replace_slot(a,"hair","HairB")
	face(a,0.45)
	assert(b.get_meta("hair") == other_hair and a.get_meta("hair") != other_hair)
	assert(is_equal_approx(other_face.get_blend_shape_value(0),0.8))
	assert(is_equal_approx(original_face.get_blend_shape_value(0),0.45))
	replace_slot(a,"hair","HairA")
	for i in 10:
		for j in 2:
			var seat := seats[j]
			var action: String = Motion.ACTIONS[(i+j)%5]
			play(seat,action)
			player(seat).seek(0.25+j*0.5,true)
			assert(player(seat).get_animation(action) == library.get_animation(action))
		change_uniform()
		for j in 2:
			var seat := seats[j]
			var anim := player(seat)
			assert(anim.is_playing() and anim.current_animation == Motion.ACTIONS[(i+j)%5])
			assert(is_equal_approx(anim.current_animation_position,0.25+j*0.5))
			anim.advance(0.1)
			assert(is_equal_approx(anim.current_animation_position,0.35+j*0.5))
			assert(skeleton(seat).get_child_count() == count)
			assert(seat.get_meta("shirt").name == uniform)
		assert(a.get_meta("shirt").mesh == b.get_meta("shirt").mesh)
		assert(a.get_meta("face") == original_face and b.get_meta("hair") == other_hair)
		assert(is_equal_approx(original_face.get_blend_shape_value(0),0.45))
	print("PASS 5 shared clips, isolated face/hair, 10 synchronized swaps with continuous playback")

func run() -> void:
	var eyes := BlendshapeOption.new()
	eyes.resource_name = "eyes"
	eyes.blend_shape_name = "EyeSpacing"
	config.options.append(eyes)
	var model := F.new().build()
	var copy := model.duplicate() as Node3D
	spawn(model,true)
	spawn(copy,false)
	if not demo:
		for seat in seats:
			player(seat).callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		await check_contacts()
		check_slots()
		quit()
		return
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2
	camera.position = Vector3(0,0.83,5)
	root.add_child(camera)
	root.window_input.connect(_input)
	if inspect:
		for h in [120,180]:
			root.size = Vector2i(h*5/2,h)
			for i in 5:
				await RenderingServer.frame_post_draw
			var before := root.get_texture().get_image()
			assert(before.get_height() == h)
			for key in [KEY_SPACE, KEY_F, KEY_H]:
				var event := InputEventKey.new()
				event.keycode = key
				event.pressed = true
				Input.parse_input_event(event)
			for i in 4:
				await RenderingServer.frame_post_draw
			var after := root.get_texture().get_image()
			for x in [0.315,0.763]:
				var pos := Vector2i(x * before.get_width(), h * 0.66)
				var old := before.get_pixelv(pos)
				var new_color := after.get_pixelv(pos)
				assert((old.b > old.r) != (new_color.b > new_color.r))
			print("PASS rendered uniform change at ",h)
		quit()
	root.title = "M7.2    1–5 left    Q–T right    Space uniform    H hair    F eyes    Esc quit"

func _input(event: InputEvent) -> void:
	if not demo or not (event is InputEventKey and event.pressed and not event.echo):
		return
	var index := [KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_Q,KEY_W,KEY_E,KEY_R,KEY_T].find(event.keycode)
	if index >= 0:
		play(seats[0 if index < 5 else 1],Motion.ACTIONS[index%5])
	elif event.keycode == KEY_SPACE:
		change_uniform()
	elif event.keycode == KEY_H:
		replace_slot(seats[0],"hair","HairB" if seats[0].get_meta("hair").name == "HairA" else "HairA")
	elif event.keycode == KEY_F:
		face(seats[0],0.9 if seats[0].get_meta("face").get_blend_shape_value(0) < 0.5 else 0.2)
	elif event.keycode == KEY_ESCAPE:
		quit()
