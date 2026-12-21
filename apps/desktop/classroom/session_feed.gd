extends RefCounted

const Ui := preload("res://classroom/language.gd")
var catalog: Array = JSON.parse_string(FileAccess.get_file_as_string("res://sources/catalog.json"))
var source := "orca"
var folders := []
var node_path := ""
var bridge := ProjectSettings.globalize_path("res://sources/host.cjs")
var fixture := ""
var worker := Thread.new()
var next_poll := 0
var pending_focus := ""
var revision := ""
var focusing := false
var reason := ""
var warning := ""
var generation := 0
var lock := Mutex.new()

func spec() -> Dictionary:
	return catalog[catalog.find_custom(func(item): return item.id == source)]

func restore(settings: ConfigFile) -> void:
	source = "orca"
	var saved = settings.get_value("classroom","source","orca")
	if catalog.any(func(item): return item.id == saved):
		source = saved
	var paths = settings.get_value(source,"folders",[])
	folders = []
	if paths is Array:
		for path in paths:
			if path is String and path.is_absolute_path() and not folders.has(path):
				folders.append(path)

func invalidate() -> void:
	lock.lock()
	generation += 1
	lock.unlock()
	next_poll = 0
	pending_focus = ""
	revision = ""
	focusing = false
	reason = ""
	warning = ""

func shutdown() -> void:
	invalidate()
	if worker.is_started():
		worker.wait_to_finish()

func cancelled(epoch: int) -> bool:
	lock.lock()
	var stale := epoch != generation
	lock.unlock()
	return stale

# Keep paths out of process arguments. No shell or listening socket is needed.
func request(epoch: int, job: String) -> Dictionary:
	var process := OS.execute_with_pipe(node_path,[bridge],false)
	if process.is_empty():
		return {}
	var io: FileAccess = process.stdio
	io.store_line(job)
	var bytes := PackedByteArray()
	var exited := false
	var complete := false
	var deadline := Time.get_ticks_msec()+25000
	while Time.get_ticks_msec() < deadline and not cancelled(epoch):
		var chunk := io.get_buffer(65536)
		if chunk.is_empty():
			if exited:
				break
			exited = not OS.is_process_running(process.pid)
			OS.delay_msec(10)
			continue
		bytes.append_array(chunk)
		if bytes.size() > 16777216:
			break
		if bytes[-1] == 10:
			complete = true
			break
	# On Unix, checking the child through exit also reaps it. A complete
	# reply can arrive before Node has exited, even for an offline result.
	if not exited and OS.is_process_running(process.pid):
		if not complete:
			io.store_line("cancel")
		var grace := Time.get_ticks_msec() + 250
		while OS.is_process_running(process.pid):
			if Time.get_ticks_msec() >= grace:
				OS.kill(process.pid)
				break
			OS.delay_msec(10)
	if not complete:
		return {}
	var data = JSON.parse_string(bytes.get_string_from_utf8())
	return data if data is Dictionary else {}

func offline_text() -> String:
	if reason == "cliMissing":
		return Ui.text("未找到 %s CLI，正在重试") % spec().label
	if reason == "folders":
		return Ui.text("请在设置中添加项目目录")
	if reason == "desktopMissing":
		return Ui.text("请启动桌面应用")
	if reason == "noIndex":
		return Ui.text("未找到本地会话索引")
	if reason == "version":
		return Ui.text("版本不兼容，正在重试")
	return Ui.text("连接中…" if next_poll == 0 else "已离线，正在重试")

var worker_epoch := 0
func poll(now: int, rows: Array, summaries: bool) -> Dictionary:
	if worker.is_started():
		if worker.is_alive():
			return {}
		var reply: Dictionary = worker.wait_to_finish()
		if worker_epoch != generation:
			return {}
		if focusing:
			pending_focus = ""
			focusing = false
			next_poll = 0
			return {"focus":reply}
		if reply.get("ok") and reply.get("seats") is Array:
			reason = ""
			warning = reply.get("warning","")
			next_poll = now+2500
			return {"seats":reply.seats}
		return failed(now,reply.get("reason","offline"))
	if now < next_poll and pending_focus.is_empty():
		return {}
	if spec().get("folders",false) and folders.is_empty():
		return failed(now,"folders")
	focusing = not pending_focus.is_empty()
	if focusing and not rows.any(func(s): return s.id == pending_focus and s.linked and s.get("canFocus",true) and s.get("revision","") == revision):
		pending_focus = ""
		focusing = false
		return {"changed":true}
	var job := JSON.stringify({"source":source,"folders":folders,"fixture":fixture,
		"focus":pending_focus,"revision":revision,"summaries":summaries})
	worker_epoch = generation
	if worker.start(request.bind(generation,job)) != OK:
		return failed(now,"offline")
	return {}

func failed(now: int, code: String) -> Dictionary:
	reason = code
	warning = ""
	next_poll = now+5000
	pending_focus = ""
	focusing = false
	return {"failure":true}
