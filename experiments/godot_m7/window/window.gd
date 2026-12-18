extends Node3D

# Orthographic units match the logical layout. Every visible box supplies
# its own projected hit region. No framebuffer readback in normal operation.
const LAYOUT := Vector2(160, 360)
var camera := Camera3D.new()
var boxes: Array[MeshInstance3D] = []
var hands: Array[MeshInstance3D] = []
var regions: Array[Rect2] = []
var zoom := 1.0
var moving := false
var elapsed := 0.0
var last_area := Rect2i()
var last_scale := 0.0
var through := false
var audit := OS.get_environment("M7_AUDIT_DIR")
var stage := 0
var clicked := 0
var settling := 0
var sampled := false

func add_box(x:float, y:float, width:float, height:float, color:Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, height, 8)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = material
	node.mesh = mesh
	node.position = Vector3(x - LAYOUT.x/2, LAYOUT.y/2-y, 0)
	add_child(node)
	boxes.append(node)
	return node

func _ready() -> void:
	get_viewport().transparent_bg = true
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = LAYOUT.y
	camera.position.z = 100
	add_child(camera)
	camera.current = true
	for y in [0,180]:
		var color := Color("4c91be") if y==0 else Color("659985")
		add_box(100,y+42,46,44,color)
		add_box(100,y+79,64,30,color)
		add_box(100,y+100,120,12,Color("af916f"))
		for x in [50,150]:
			add_box(x,y+131,10,50,Color("8e745a"))
		hands.append(add_box(48,y+76,16,24,Color("db9736")))
	OS.low_processor_usage_mode=true
	set_layout()
	print("M7 renderer=", RenderingServer.get_video_adapter_name(), " transparent=",get_window().transparent, " top=",get_window().always_on_top)

func set_layout() -> void:
	last_area = DisplayServer.screen_get_usable_rect(DisplayServer.get_primary_screen())
	last_scale = DisplayServer.screen_get_max_scale() if OS.get_name()=="macOS" else DisplayServer.screen_get_scale(DisplayServer.get_primary_screen())
	var size := Vector2i((LAYOUT*last_scale*zoom).round())
	var pos := Vector2i(last_area.end.x-size.x, last_area.position.y+floori((last_area.size.y-size.y)*0.5))
	if audit!="" and stage in [1,2]:
		pos.x=last_area.position.x+roundi(180*last_scale)
	get_window().size=size
	get_window().position=pos
	settling=4
	sampled=false
	print("M7 layout ",stage," area=",last_area," position=",pos," size=",size," scale=",last_scale," zoom=",zoom)

func project_boxes() -> void:
	regions.clear()
	for box in boxes:
		var half_size := box.get_aabb().size*0.5
		var a := camera.unproject_position(box.position-half_size)
		var b := camera.unproject_position(box.position+half_size)
		regions.append(Rect2(a,b-a).abs())

func contains(point:Vector2) -> bool:
	for rect in regions:
		if rect.has_point(point):
			return true
	return false

func _process(dt:float) -> void:
	elapsed+=dt
	if Engine.get_process_frames()%15==0:
		if last_area!=DisplayServer.screen_get_usable_rect(DisplayServer.get_primary_screen()) or (OS.get_name()=="macOS" and last_scale!=DisplayServer.screen_get_max_scale()):
			set_layout()
	if moving:
		for i in hands.size():
			hands[i].position.y=104-180*i+44*(1-cos(elapsed*4+i))*0.5
	if settling>0 or moving:
		project_boxes()
		settling=maxi(settling-1,0)
	var pointer := DisplayServer.mouse_get_position()-get_window().position
	var pass_now := not contains(pointer)
	if pass_now!=through and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		through=pass_now
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH,through)
	if audit!="" and settling==0:
		audit_step()

func _input(event:InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		clicked+=1
		print("M7 HIT ",clicked," stage=",stage," inside=",contains(event.position))
		if audit=="":
			moving=not moving
			OS.low_processor_usage_mode=not moving
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		get_tree().quit()

# The audit is opt-in. Read only this viewport and write only numeric results.
func audit_step() -> void:
	if stage == 1:
		var away := FileAccess.file_exists(audit.path_join("move-hand")) and not FileAccess.file_exists(audit.path_join("return-hand"))
		var y := 148.0 if away else 104.0
		if hands[0].position.y != y:
			hands[0].position.y = y
			project_boxes()
	if not sampled:
		var image:=get_viewport().get_texture().get_image()
		var valid:=true
		for p in [Vector2(100,42), Vector2(50,131), Vector2(100,131), Vector2(100,172), Vector2(100,222), Vector2(20,50)]:
			var pixel:=Vector2i(p*Vector2(image.get_size())/LAYOUT)
			var solid: bool = p in [Vector2(100,42), Vector2(50,131), Vector2(100,222)]
			if (image.get_pixelv(pixel).a > 0.5) != solid or contains(pixel) != solid:
				valid=false
		var info := {"size":[get_window().size.x,get_window().size.y],"pos":[get_window().position.x,get_window().position.y],"alpha":valid,"scale":last_scale}
		print("M7 audit ",stage," ",info)
		var file:=FileAccess.open(audit.path_join("ready"+str(stage)),FileAccess.WRITE)
		file.store_string(JSON.stringify(info))
		file.close()
		sampled=true
	if FileAccess.file_exists(audit.path_join("next"+str(stage))):
		stage+=1
		if stage>5:
			get_tree().quit()
			return
		zoom=1.4 if stage in [2, 5] else 1.0
		moving=stage==4
		OS.low_processor_usage_mode=not moving
		set_layout()
