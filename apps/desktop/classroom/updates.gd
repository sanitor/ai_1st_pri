extends RefCounted

const Ui := preload("res://classroom/language.gd")
const RELEASES := "https://github.com/sanitor/ai_1st_pri/releases"
const WORKER := "res://updates/client.cjs"
var current := ""
var channel := "beta"
var auto_check := true
var auto_download := true
var state := "idle"
var version := ""
var percent := 0
var executable := ""
var available := false
var store := ""
var revision := 0
var process := {}
var response := ""
var deadline := 0
var next_poll := 0
var next_check := 0
var resume := false
var retry_download := false
var operation := ""
var pending := ""

func setup(projects, worker: String) -> void:
	if not FileAccess.file_exists("res://VERSION"):
		return
	current = FileAccess.get_file_as_string("res://VERSION").strip_edges()
	if FileAccess.file_exists("res://microsoft-store"):
		store = "由 Microsoft Store 更新"
	elif FileAccess.file_exists("res://snap-store"):
		store = "由 Snap Store 更新"
	if not store.is_empty():
		return
	executable = worker
	available = FileAccess.file_exists(executable) and FileAccess.file_exists(WORKER)
	restore(projects)

func restore(projects) -> void:
	channel = "stable" if projects.settings.get_value("classroom","update_channel","beta") == "stable" else "beta"
	auto_check = projects.settings.get_value("classroom","update_check",true) == true
	auto_download = projects.settings.get_value("classroom","update_download",true) == true
	var last = projects.settings.get_value("classroom","update_last",0)
	var remaining := clampi(int(last)+86400-int(Time.get_unix_time_from_system()),0,86400) if last is int else 0
	next_check = Time.get_ticks_msec()+maxi(30000,remaining*1000)
	var saved = projects.settings.get_value("classroom","update_pending","")
	if saved == current:
		projects.save_preference("update_pending","")
	elif saved is String and not saved.is_empty():
		version = saved
		resume = true
	else:
		# Keep the gear indicator across a restart without polling GitHub again.
		var notice = projects.settings.get_value("classroom","update_notice",{})
		if notice is Dictionary and notice.get("from") == current and notice.get("channel") == channel:
			var candidate = notice.get("version")
			if candidate is String and candidate.split(".").size() == 3 and notice.get("state") in ["available","manual"]:
				for part in candidate.split("."):
					if not part.is_valid_int() or part.length() > 8:
						return
				version = candidate
				state = notice.state
				retry_download = auto_check and auto_download and state == "available"

func status() -> String:
	var label := str({"idle":"软件更新","checking":"正在检查更新","available":"发现新版本","manual":"发现新版本",
		"current":"已是最新版本","downloading":"正在下载","ready":"已就绪","installing":"正在安装","error":"更新失败"}.get(state,"软件更新"))
	var suffix := "  v"+version if not version.is_empty() else ""
	if state == "downloading":
		suffix += "  %d%%"%percent
	return "v"+current+"    "+Ui.text(label)+suffix

func action() -> String:
	return Ui.text(str({"available":"下载更新","manual":"前往下载","ready":"重启更新","error":"重试"}.get(state,"检查更新")))

func control(key: String, projects) -> bool:
	if not available:
		return true
	if key == "update_notes":
		OS.shell_open(RELEASES+("/tag/v"+version if not version.is_empty() else ""))
		return true
	if not process.is_empty():
		return true
	revision += 1
	match key:
		"update_check":
			auto_check = not auto_check
			return projects.save_preference(key,auto_check)
		"update_download":
			auto_download = not auto_download
			if auto_download and state == "available":
				start("download")
			return projects.save_preference(key,auto_download)
		"update_channel":
			channel = "stable" if channel == "beta" else "beta"
			state = "idle"
			resume = false
			retry_download = false
			version = ""
			next_check = 0
			projects.settings.set_value("classroom","update_notice",{})
			projects.settings.set_value("classroom","update_last",0)
			projects.settings.set_value("classroom","update_pending","")
			return projects.save_preference(key,channel)
		"update_now":
			if state == "manual":
				OS.shell_open(RELEASES+"/tag/v"+version)
			else:
				start(str({"available":"download","ready":"apply"}.get(state,"check")))
	return true

func start(task: String) -> void:
	operation = task
	response = ""
	pending = ""
	percent = 0
	revision += 1
	if task == "check":
		version = ""
	state = str({"download":"downloading","apply":"installing"}.get(task,"checking"))
	process = OS.execute_with_pipe(executable,[ProjectSettings.globalize_path(WORKER)],false)
	if process.is_empty():
		state = "error"
		next_check = Time.get_ticks_msec()+3600000
		return
	deadline = Time.get_ticks_msec()+1500000
	process.stdio.store_line(JSON.stringify({"operation":task,"current":current,"expected":version,
		"cache":OS.get_user_data_dir().path_join("updates"),"pid":OS.get_process_id(),"channel":channel}))

func shutdown() -> void:
	if not process.is_empty() and OS.is_process_running(process.pid):
		OS.kill(process.pid)
	process = {}

# Only poll while a short-lived updater is active. Drain stdout before reaping.
func tick(projects, now: int) -> bool:
	if not available:
		return false
	if process.is_empty():
		if resume:
			resume = false
			start("resume")
		elif retry_download:
			retry_download = false
			start("download")
		elif auto_check and now >= next_check and state != "ready":
			start("check")
		return false
	if now < next_poll:
		return false
	next_poll = now+100
	var running := OS.is_process_running(process.pid)
	var bytes: PackedByteArray = process.stdio.get_buffer(65536)
	response += bytes.get_string_from_utf8()
	while response.contains("\n"):
		var i := response.find("\n")
		var msg = JSON.parse_string(response.left(i))
		response = response.substr(i+1)
		if msg is Dictionary:
			pending = msg.get("state","error")
			if msg.has("version"):
				version = msg.version
			if pending == "downloading":
				state = pending
				percent = int(msg.percent)
				revision += 1
	if running:
		if now < deadline:
			return false
		shutdown()
		pending = "error"
	process = {}
	state = pending if pending in ["ready","installing","current","available","manual"] else "error"
	revision += 1
	if state == "installing":
		return operation == "apply"
	if state == "ready":
		projects.settings.set_value("classroom","update_notice",{})
		projects.settings.set_value("classroom","update_last",int(Time.get_unix_time_from_system()))
		projects.save_preference("update_pending",version)
	elif state == "error":
		next_check = now+3600000
		if operation == "resume":
			projects.save_preference("update_pending","")
			next_check = now+30000
			state = "idle"
			version = ""
	else:
		var notice := {"from":current,"channel":channel,"version":version,"state":state}
		projects.settings.set_value("classroom","update_notice",notice if state in ["manual","available"] else {})
		projects.save_preference("update_last",int(Time.get_unix_time_from_system()))
		next_check = now+86400000
		if state == "available" and auto_download and operation == "check":
			start("download")
	return false
