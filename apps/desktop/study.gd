extends SceneTree

const View := preload("res://classroom/study_view.gd")
const FRONT_VIEW := View.FRONT_VIEW
const Rooms := preload("res://classroom/rooms.gd")
var single
var rooms

func make_view():
	return View.new()

func _initialize() -> void:
	call_deferred("start")

func start() -> void:
	var args := OS.get_cmdline_user_args()
	if Rooms.enabled(args):
		rooms = Rooms.new()
		rooms.start(root,args)
	else:
		single = make_view()
		single.root = root
		single.start()

func _process(dt: float) -> bool:
	if rooms:
		rooms.tick(dt)
	elif single:
		single.advance_view(dt)
	return false

func _finalize() -> void:
	if rooms:
		rooms.shutdown()
	if single:
		single.shutdown()
