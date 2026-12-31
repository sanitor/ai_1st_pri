extends Node3D

# The cream plaque in tools/model/build.py is part of each LOD's desk mesh.
# Project rows resize that component in place. Only the lettering is separate.
const HALF := Vector3(.61,.215,.0525)
const CENTER := Vector3(0,2.05,2.45)
const MAX_WIDTH := 3.58
const APRON_WIDTH := 3.32
const DEPTH := .20
const FACE_CENTER_Z := 2.39+DEPTH*.5
var caption := Label3D.new()
var hit := Rect2()
var text := ""
var alert := false
var desk: MeshInstance3D

func setup(font: Font) -> void:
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
const WIDTH := 72.
const HEIGHT := 18.
const TYPE_SIZE := 12.
var last_width := 0.
var compact_text := ""

func display(value: String, highlighted := false, compact := "") -> void:
	alert = highlighted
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
	var limit := (width-6.)*px/TYPE_SIZE
	if not compact_text.is_empty() and font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > limit:
		s = compact_text.replace("\n"," ").replace("\r"," ").left(32)
	while s.length()>1 and font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > limit:
		s = s.left(-2)+"…"
	caption.text = s
	caption.pixel_size = TYPE_SIZE/px*(2.*HALF.y/HEIGHT)
	caption.scale.x = (HEIGHT/HALF.y)/(width/HALF.x)

func detach() -> void:
	if is_instance_valid(desk):
		desk.set_instance_shader_parameter("nameplate",Vector4.ZERO)
	desk = null
	hide()

func follow(student: Node3D, camera: Camera3D, ui_scale: float) -> void:
	desk = student.get_node("desk")
	var mount := desk.global_transform.translated_local(CENTER)
	var left := camera.unproject_position(mount*Vector3(-HALF.x,0,HALF.z))
	var right := camera.unproject_position(mount*Vector3(HALF.x,0,HALF.z))
	var density := maxf(1.,right.x-left.x)/(2.*HALF.x)
	# On narrow desks, borrow the inner edge of the legs before truncating.
	var width := minf(WIDTH*ui_scale,clampf(52.*ui_scale,density*APRON_WIDTH,density*MAX_WIDTH))
	var height := HEIGHT*ui_scale/density
	# Keep a reveal under the tabletop and the rear edge embedded in the apron.
	var center_y := minf(CENTER.y,2.28-height*.5)
	var extent := Vector3(width/density,height,DEPTH)
	var scale_by := extent/(2.*HALF)
	desk.set_instance_shader_parameter("nameplate",Vector4(scale_by.x,scale_by.y,center_y,float(alert)))
	mount = desk.global_transform.translated_local(Vector3(0.,center_y,FACE_CENTER_Z))
	global_transform = mount.scaled_local(scale_by)
	fit_caption(width/ui_scale)
	var top := camera.unproject_position(to_global(Vector3(-HALF.x,HALF.y,HALF.z)))
	var bottom := camera.unproject_position(to_global(Vector3(HALF.x,-HALF.y,HALF.z)))
	hit = Rect2(top,bottom-top)

func get_rect() -> Rect2:
	return hit
