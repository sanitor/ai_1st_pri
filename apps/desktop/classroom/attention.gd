extends RefCounted

# Local decisions never change the provider's unread receipt or focus revision.
var marks := {}
var events := {}
var queue := []
var serial := 0
var section := ""
var dirty := false
var observed := {}

func reset() -> void:
	observed.clear()
	marks.clear()
	events.clear()
	queue.clear()
	section = ""
	dirty = false

func load_source(source: String, settings: ConfigFile) -> void:
	reset()
	section = "attention_"+source
	var saved = settings.get_value(section,"marks",{})
	if saved is Dictionary:
		for id in saved:
			var mark = saved[id]
			if mark is Dictionary and mark.get("event") is String and mark.get("until",0) == 0:
				marks[id] = mark.duplicate()

func save(settings: ConfigFile, path: String) -> bool:
	if not dirty or section.is_empty():
		return true
	var persistent := {}
	for id in marks:
		if marks[id].event.begins_with("stable:"):
			persistent[id] = marks[id]
	settings.set_value(section,"marks",persistent)
	dirty = not path.is_empty() and settings.save(path) != OK
	return not dirty

func remove(id: String) -> void:
	if marks.has(id):
		dirty = dirty or marks[id].event.begins_with("stable:")
		marks.erase(id)

func disconnect_source() -> void:
	observed.clear()
	for id in marks.keys():
		if not marks[id].event.begins_with("stable:"):
			remove(id)
	events.clear()
	queue.clear()

func observe(rows: Array) -> void:
	var fresh := {}
	var next_observed := {}
	for seat in rows:
		# With no upstream read receipt, only announce an observed transition.
		# A new run may start and finish entirely between polls.
		if seat.linked:
			var completion: String = seat.get("completionKey","")
			if seat.mode == "idle" and not completion.is_empty() and observed.has(seat.id):
				var last: Dictionary = observed[seat.id]
				if last.mode in ["write","wait","done"] or last.completion != completion:
					seat.mode = "done"
					seat.attention = true
					seat.eventId = completion
			next_observed[seat.id] = {"mode":seat.mode,"completion":completion}
		if not seat.linked or not seat.attention or seat.mode not in ["wait","error","done"]:
			continue
		var stamp: String = seat.get("eventId","")
		var token := "stable:"+stamp if not stamp.is_empty() else "live:"+str(seat.get("reply",seat.get("summary",""))).sha256_text()
		token += ":"+seat.mode
		var previous: Dictionary = events.get(seat.id,{})
		if previous.get("token") != token:
			serial += 1
			previous = {"token":token,"order":serial,"mode":seat.mode}
		fresh[seat.id] = previous
	observed = next_observed
	events = fresh
	for id in marks.keys():
		if not events.has(id) or marks[id].event != events[id].token:
			remove(id)
	queue = events.keys().filter(func(id): return events[id].mode == "wait")
	queue.sort_custom(func(a,b): return events[a].order < events[b].order)

func adjacent(id: String, direction: int) -> String:
	var index := queue.find(id)
	if index < 0 or index+direction < 0 or index+direction >= queue.size():
		return ""
	return queue[index+direction]

func actions(id: String) -> Array:
	if not events.has(id) or marks.has(id):
		return []
	if events[id].mode == "done":
		return ["read"]
	var result := []
	if not adjacent(id,-1).is_empty():
		result.append("prev")
	if not adjacent(id,1).is_empty():
		result.append("next")
	return result

func mark_read(id: String, token: String) -> bool:
	if not events.has(id) or events[id].token != token or "read" not in actions(id):
		return false
	marks[id] = {"event":token}
	dirty = dirty or token.begins_with("stable:")
	return true

func apply(rows: Array) -> void:
	for seat in rows:
		if marks.has(seat.id):
			seat.attention = false
			seat.mode = "idle"
