extends RefCounted

const Ui := preload("res://classroom/language.gd")

var row_limit := 1
const MAX_MEMBERS := 4
var member_slots := MAX_MEMBERS
var groups := {}
var minimized := false
var delegate_id := ""
var locked_id := ""
var event_order := {}

static func urgency(seat: Dictionary) -> int:
	if not seat.linked:
		return 5
	if seat.attention:
		return {"wait":0,"error":1,"done":2}.get(seat.mode,3)
	return 3 if seat.mode == "write" else 4

func delegate() -> Dictionary:
	var best := {}
	for members in groups.values():
		for seat in members:
			if seat.id == locked_id:
				return seat
			if best.is_empty() or urgency(seat) < urgency(best):
				best = seat
			elif urgency(seat) == urgency(best) and best.id != delegate_id:
				var a: int = event_order.get(seat.id,{}).get("order",0)
				var b: int = event_order.get(best.id,{}).get("order",0)
				if seat.id == delegate_id or a < b or (a == b and seat.id < best.id):
					best = seat
	return best

var project_ids := []
var attention_only := false
var other_page_attention := false
var page_count: int:
	get: return maxi(1,ceili(project_ids.size()/float(row_limit)))
var attention_counts := {}
var expanded := ""
var pinned := ""
var waiting_leads := {}
var chosen_leads := {}
var completed_events := {}
var page := 0
var member_page := 0
var seats := []
var cells := [] # x counts inward from the dock edge
var height := 1
var width := 1
var settings := ConfigFile.new()
var path := ""
var signs := []
const Board := preload("res://render/desk_sign.gd")
var sign_font: Font
var pager: Board
var member_pages := 1
var hidden_attention := false
var last_online := false
var last_size := Vector2i.ZERO

func setup(root: Window, font: Font, file: String) -> void:
	path = file
	if not path.is_empty() and FileAccess.file_exists(path):
		if settings.load(path) != OK:
			settings.clear()
			push_warning("Could not read project appearance preferences")
	apply_preferences()
	sign_font = font
	for i in row_limit:
		signs.append(make_sign(root))
	pager = make_sign(root)

func make_sign(root: Window) -> Board:
	var sign := Board.new()
	sign.setup(sign_font)
	root.add_child(sign)
	return sign

func apply_preferences() -> void:
	var value = settings.get_value("classroom","attention_only",false)
	attention_only = value if value is bool else false

func save_preference(key: String, value: Variant) -> bool:
	settings.set_value("classroom",key,value)
	return path.is_empty() or settings.save(path) == OK

static func slots_for(work_width: int, desk_width: int) -> int:
	# Reserve the left-hand tooltip when possible. A single additional desk
	# takes precedence if the screen cannot fit both it and the tooltip.
	return clampi(floori((work_width-100)/float(desk_width))-1,1,MAX_MEMBERS)

func resize(capacity: int, work_width: int, desk_width: int) -> void:
	var anchor := page*row_limit
	var member_anchor := member_page*member_slots
	member_slots = slots_for(work_width,desk_width)
	member_page = floori(float(member_anchor)/member_slots)
	row_limit = capacity
	page = floori(float(anchor)/row_limit)
	while signs.size() < row_limit:
		signs.append(make_sign(signs[0].get_parent()))
	if not expanded.is_empty():
		page = floori(project_ids.find(expanded)/float(row_limit))
	rebuild()

# Original project booleans still select the two initial outfits.
const Uniform := preload("res://render/uniform.gd")
const PALETTES := Uniform.PALETTES
const PARTS := ["上衣","裤子","鞋子"]
const CHOICES := [["橄榄绿","浅蓝","砖红","海军蓝","松绿","姜黄","丁香紫"],
	["卡其","牛仔蓝","藏青","苔绿","酒红","深灰"],["棕色","米白","藏青","砖红","黑色","松绿"]]
var selected_id := ""

# Draw once per new scope, including off-page students. Sparse old choices
# count as configured, and a manual preset always wins over an initial look.
var rng := RandomNumberGenerator.new()

func initialize_styles(rows: Array) -> bool:
	var changed := false
	for seat in rows:
		var project: String = seat.projectId
		if not settings.has_section_key("projects",project) and not settings.has_section_key("uniforms",project):
			var colors := []
			for palette in PALETTES:
				colors.append(rng.randi_range(0,palette.size()-1))
			settings.set_value("uniforms",project,colors)
			var styles := []
			for choices in Uniform.STYLES:
				styles.append(rng.randi_range(0,choices.size()-1))
			settings.set_value("uniform_cuts",project,styles)
			settings.set_value("projects",project,styles[0] == 1)
			changed = true
		var id: String = seat.id
		if not settings.has_section_key("seats",id) and not settings.has_section_key("portraits",id) and not settings.has_section_key("initial_portraits",id):
			settings.set_value("initial_portraits",id,preload("res://render/portrait.gd").random_student(rng))
			changed = true
	return not changed or path.is_empty() or settings.save(path) == OK

func outfit(project_id: String, default_blue: bool) -> Array:
	var old = settings.get_value("projects",project_id,default_blue)
	var result := [int(old if old is bool else default_blue),0,0]
	var saved = settings.get_value("uniforms",project_id,[])
	if saved is Array:
		for i in mini(saved.size(),result.size()):
			if saved[i] is int and saved[i] >= 0 and saved[i] < PALETTES[i].size():
				result[i] = saved[i]
	return result

# Old color-only uniforms selected a collar implicitly. Freeze that choice
# before the first color edit. Keep the old boolean for color-only preferences.
func blouse(project_id: String, default_blue: bool) -> bool:
	var saved = settings.get_value("projects",project_id,0)
	if saved is bool:
		return saved
	return outfit(project_id,default_blue)[0] in [1,3,5,6]

func cuts(project_id: String, default_blue: bool, matched := true) -> Array:
	var result := [int(blouse(project_id,default_blue)),0,0]
	var stored = settings.get_value("uniform_cuts",project_id,[])
	if stored is Array:
		for part in mini(stored.size(),3):
			if stored[part] is int and stored[part] >= 0 and stored[part] < Uniform.STYLES[part].size():
				result[part] = stored[part]
	if matched and Uniform.SETS.has(result[0]):
		result[1] = Uniform.SETS[result[0]]
	return result

func set_cut(project_id: String, part: int, choice: int, default_blue: bool) -> bool:
	if not groups.has(project_id) or part < 0 or part >= 3 or choice < 0 or choice >= Uniform.STYLES[part].size():
		return false
	var styles := cuts(project_id,default_blue,false)
	if part == 1 and Uniform.SETS.has(styles[0]):
		return false
	styles[part] = choice
	settings.set_value("uniforms",project_id,outfit(project_id,default_blue))
	settings.set_value("projects",project_id,styles[0] == 1)
	settings.set_value("uniform_cuts",project_id,styles)
	return path.is_empty() or settings.save(path) == OK

func set_blouse(project_id: String, enabled: bool, default_blue: bool) -> bool:
	return set_cut(project_id,0,int(enabled),default_blue)

func set_outfit(project_id: String, part: int, choice: int, default_blue: bool) -> bool:
	if not groups.has(project_id) or part < 0 or part >= PALETTES.size() or choice < 0 or choice >= PALETTES[part].size():
		return false
	if part == 1 and Uniform.SETS.has(cuts(project_id,default_blue)[0]):
		return false
	var colors := outfit(project_id,default_blue)
	colors[part] = choice
	settings.set_value("projects",project_id,blouse(project_id,default_blue))
	settings.set_value("uniforms",project_id,colors)
	return path.is_empty() or settings.save(path) == OK

func appearance(seat: Dictionary, default_blue: bool) -> Array:
	var person = settings.get_value("seats",seat.id,default_blue)
	return [blouse(seat.projectId,default_blue),person if person is bool else default_blue]

func change(seat: Dictionary, uniform: bool, default_blue: bool) -> bool:
	var current := appearance(seat,default_blue)
	if uniform:
		return set_blouse(seat.projectId,not current[0],default_blue)
	settings.set_value("seats",seat.id,not current[1])
	return path.is_empty() or settings.save(path) == OK

# Settings can reach members on other pages and in collapsed groups.
func selected() -> Dictionary:
	for members in groups.values():
		for member in members:
			if member.id == selected_id:
				return member
	return seats[0] if not seats.is_empty() else {}

func navigate(by_project: bool, delta: int) -> void:
	var current := selected()
	if current.is_empty():
		return
	var members: Array = groups[current.projectId]
	if by_project:
		var ids := groups.keys()
		var id = ids[posmod(ids.find(current.projectId)+delta,ids.size())]
		selected_id = representative(groups[id]).id
	else:
		selected_id = members[posmod(members.find(current)+delta,members.size())].id

func priority(seat: Dictionary) -> int:
	if not seat.linked:
		return 3
	return 0 if seat.attention else (1 if seat.mode == "write" else 2)

# Keep the choice across polls until a new result arrives or the user selects again.
func choose(seat: Dictionary) -> void:
	chosen_leads[seat.projectId] = seat.id
	waiting_leads.erase(seat.projectId)

func show_waiting(seat: Dictionary) -> void:
	var project: String = seat.projectId
	var target_page := floori(float(project_ids.find(project))/row_limit)
	if page != target_page:
		collapse()
		page = target_page
	waiting_leads[project] = seat.id
	if expanded == project:
		pinned = seat.id
	rebuild()

func representative(members: Array) -> Dictionary:
	var best: Dictionary = members[0]
	var preferred: String = pinned if best.projectId == expanded else waiting_leads.get(best.projectId,chosen_leads.get(best.projectId,""))
	for seat in members:
		if seat.id == preferred:
			return seat
		if priority(seat) < priority(best):
			best = seat
	return best

func collapse() -> void:
	expanded = ""
	pinned = ""
	member_page = 0

func update(rows: Array) -> void:
	var fresh := {}
	var completed := {}
	var new_results := {}
	attention_counts.clear()
	for id in groups:
		fresh[id] = []
	for seat in rows:
		if not fresh.has(seat.projectId):
			fresh[seat.projectId] = []
		fresh[seat.projectId].append(seat)
		if seat.attention:
			attention_counts[seat.projectId] = attention_counts.get(seat.projectId,0)+1
		if seat.linked and seat.attention and seat.mode == "done":
			var stamp: String = seat.get("eventId","")
			completed[seat.id] = stamp
			if completed_events.get(seat.id) != stamp and seat.projectId != expanded:
				# When several agents finish in one poll, keep the current one if it finished too.
				if not new_results.has(seat.projectId) or seats.any(func(s): return s.id == seat.id):
					new_results[seat.projectId] = seat
	completed_events = completed
	for seat in new_results.values():
		choose(seat)
	for id in fresh.keys():
		if fresh[id].is_empty():
			fresh.erase(id)
	groups = fresh
	for project in chosen_leads.keys():
		if not groups.get(project,[]).any(func(s): return s.id == chosen_leads[project]):
			chosen_leads.erase(project)
	for project in waiting_leads.keys():
		var id: String = waiting_leads[project]
		if not groups.get(project,[]).any(func(s): return s.id == id and s.linked and s.attention and s.mode == "wait"):
			waiting_leads.erase(project)
	# Filter project IDs, never the group's members or stable source order.
	project_ids = groups.keys()
	if attention_only:
		project_ids = project_ids.filter(func(id): return attention_counts.has(id))
	if expanded not in project_ids or groups.get(expanded,[]).size() < 2:
		collapse()
	page = mini(page,page_count-1)
	if not expanded.is_empty():
		page = floori(project_ids.find(expanded)/float(row_limit))
	rebuild()

func rebuild() -> void:
	seats = []
	cells = []
	width = 1
	member_pages = 1
	hidden_attention = false
	page = clampi(page,0,page_count-1)
	if minimized:
		height = 1
		var lead := delegate()
		delegate_id = lead.get("id","")
		if not lead.is_empty():
			seats.append(lead)
			cells.append(Vector2i.ZERO)
		last_size = Vector2i.ZERO
		return
	var ids := project_ids.slice(page*row_limit,(page+1)*row_limit)
	other_page_attention = attention_counts.keys().any(func(id): return id not in ids)
	height = maxi(1,ids.size())
	for i in ids.size():
		var members: Array = groups[ids[i]]
		var lead := representative(members)
		seats.append(lead)
		cells.append(Vector2i(0,i))
		if ids[i] == expanded:
			pinned = lead.id
			var rest := members.filter(func(s): return s.id != pinned)
			member_pages = ceili(rest.size()/float(member_slots))
			member_page %= member_pages
			var start := member_page*member_slots
			for j in rest.size():
				if (j < start or j >= start+member_slots) and rest[j].attention:
					hidden_attention = true
					break
			for seat in rest.slice(start,start+member_slots):
				seats.append(seat)
				cells.append(Vector2i(width,i))
				width += 1
	last_size = Vector2i.ZERO

func project_title(seat: Dictionary, privacy: bool) -> String:
	return Ui.text("项目")+" %02d"%(groups.keys().find(seat.projectId)+1) if privacy else str(seat.projectName)

func layout(study, online: bool, privacy := false) -> void:
	if last_size == study.root.size and last_online == online:
		return
	last_size = study.root.size
	last_online = online
	pager.detach()
	for sign in signs:
		sign.detach()
	for i in seats.size():
		var cell: Vector2i = cells[i]
		var seat: Dictionary = seats[i]
		var student: Node3D = study.classmates[i][0].head.get_parent()
		if cell.x == 0:
			var sign: Board = signs[cell.y]
			var prefix := "▸ " if not minimized and groups[seat.projectId].size()>1 and expanded != seat.projectId else ""
			var title := project_title(seat,privacy)
			sign.display(prefix+title,false,title)
			sign.follow(student,study.camera,study.overlay.ui_scale())
		elif cell.x == 1 and member_pages > 1:
			var alert := online and hidden_attention
			var count := "%d/%d"%[member_page+1,member_pages]
			pager.display(("!  " if alert else "")+count+"  ›",alert,count)
			pager.follow(student,study.camera,study.overlay.ui_scale())

func turn(member: bool, direction := 1) -> bool:
	if member and not expanded.is_empty():
		if member_pages <= 1:
			return false
		member_page += 1
	else:
		if page_count <= 1:
			return false
		collapse()
		page = posmod(page+direction,page_count)
	rebuild()
	return true

func toggle(index: int, pos: Vector2) -> bool:
	var seat: Dictionary = seats[index]
	if groups[seat.projectId].size() == 1:
		return false
	if expanded != seat.projectId:
		expanded = seat.projectId
		pinned = seat.id
		member_page = 0
	elif cells[index].x == 1 and pager.visible and pager.get_rect().has_point(pos):
		return turn(true)
	else:
		return false
	rebuild()
	return true
