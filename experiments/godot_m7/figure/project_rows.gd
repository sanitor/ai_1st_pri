extends RefCounted

var row_limit := 1
const MEMBER_SLOTS := 4
var groups := {}
var attention_counts := {}
var expanded := ""
var pinned := ""
var page := 0
var member_page := 0
var seats := []
var cells := [] # x counts leftward from the rightmost desk
var height := 1
var width := 1
var settings := ConfigFile.new()
var path := ""
var signs := []
var pager: Label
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
	for i in row_limit:
		var sign := Label.new()
		sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sign.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sign.clip_text = true
		sign.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sign.add_theme_font_override("font",font)
		sign.add_theme_color_override("font_color",Color("603718"))
		var paper := StyleBoxFlat.new()
		paper.bg_color = Color("fff0c5")
		paper.border_color = Color("b67433")
		paper.set_border_width_all(1)
		paper.set_corner_radius_all(4)
		sign.add_theme_stylebox_override("normal",paper)
		root.add_child(sign)
		sign.hide()
		signs.append(sign)
	pager = signs[0].duplicate()
	root.add_child(pager)

func resize(capacity: int) -> void:
	var anchor := page*row_limit
	row_limit = capacity
	page = floori(float(anchor)/row_limit)
	while signs.size() < row_limit:
		var sign: Label = signs[0].duplicate()
		signs[0].get_parent().add_child(sign)
		sign.hide()
		signs.append(sign)
	if not expanded.is_empty():
		page = floori(groups.keys().find(expanded)/float(row_limit))
	rebuild()

func appearance(seat: Dictionary, default_blue: bool) -> Array:
	var uniform = settings.get_value("projects",seat.projectId,default_blue)
	var person = settings.get_value("seats",seat.id,default_blue)
	return [uniform if uniform is bool else default_blue,person if person is bool else default_blue]

func change(seat: Dictionary, uniform: bool, default_blue: bool) -> bool:
	var current := appearance(seat,default_blue)
	var section := "projects" if uniform else "seats"
	var key: String = seat.projectId if uniform else seat.id
	settings.set_value(section,key,not current[0 if uniform else 1])
	return path.is_empty() or settings.save(path) == OK

func priority(seat: Dictionary) -> int:
	if not seat.linked:
		return 3
	return 0 if seat.attention else (1 if seat.mode == "write" else 2)

func representative(members: Array) -> Dictionary:
	var best: Dictionary = members[0]
	for seat in members:
		if seat.projectId == expanded and seat.id == pinned:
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
	attention_counts.clear()
	for id in groups:
		fresh[id] = []
	for seat in rows:
		if not fresh.has(seat.projectId):
			fresh[seat.projectId] = []
		fresh[seat.projectId].append(seat)
		if seat.attention:
			attention_counts[seat.projectId] = attention_counts.get(seat.projectId,0)+1
	for id in fresh.keys():
		if fresh[id].is_empty():
			fresh.erase(id)
	groups = fresh
	if groups.get(expanded,[]).size() < 2:
		collapse()
	page = mini(page,maxi(0,ceili(groups.size()/float(row_limit))-1))
	if not expanded.is_empty():
		page = floori(groups.keys().find(expanded)/float(row_limit))
	rebuild()

func hover_text(seat: Dictionary, status: String) -> String:
	var members: Array = groups[seat.projectId]
	var count: int = attention_counts.get(seat.projectId,0)
	var summary := "%d/%d  %s"%[members.find(seat)+1,members.size(),status]
	if count:
		summary += " · %d人待关注"%count
	return summary+"\n"+str(seat.agent)+" · "+str(seat.workspace).replace("\n"," ")

func rebuild() -> void:
	seats = []
	cells = []
	width = 1
	member_pages = 1
	hidden_attention = false
	var ids := groups.keys().slice(page*row_limit,(page+1)*row_limit)
	height = maxi(1,ids.size())
	for i in ids.size():
		var members: Array = groups[ids[i]]
		var lead := representative(members)
		seats.append(lead)
		cells.append(Vector2i(0,i))
		if ids[i] == expanded:
			pinned = lead.id
			var rest := members.filter(func(s): return s.id != pinned)
			member_pages = ceili(rest.size()/float(MEMBER_SLOTS))
			member_page %= member_pages
			var start := member_page*MEMBER_SLOTS
			for j in rest.size():
				if (j < start or j >= start+MEMBER_SLOTS) and rest[j].attention:
					hidden_attention = true
					break
			for seat in rest.slice(start,start+MEMBER_SLOTS):
				seats.append(seat)
				cells.append(Vector2i(width,i))
				width += 1
	last_size = Vector2i.ZERO

func layout(size: Vector2i, step: int, online: bool) -> void:
	if last_size == size and last_online == online:
		return
	last_size = size
	last_online = online
	pager.hide()
	var cell := Vector2(float(size.x)/width,size.y-(height-1)*step)
	for sign in signs:
		sign.hide()
	for i in seats.size():
		var cell_index: Vector2i = cells[i]
		if cell_index.x != 0:
			continue
		var sign: Label = signs[cell_index.y]
		var seat: Dictionary = seats[i]
		var is_open: bool = expanded == seat.projectId
		sign.text = ("收起 · " if is_open else "")+str(seat.projectName)
		sign.add_theme_font_size_override("font_size",maxi(10,roundi(cell.y*.057)))
		sign.size = Vector2(cell.x*.54,cell.y*.086)
		var center := Vector2(width-.5,cell_index.y*step/cell.y+.69+.016*(cell_index.y-(height-1)*.5)/maxf(1.,height/3.))
		sign.position = (center*cell-sign.size*.5).round()
		sign.show()
		if is_open and member_pages > 1:
			# The first member desk stays beside the pinned representative on every page.
			var alert := online and hidden_attention
			pager.text = ("!  " if alert else "")+"%d/%d  ›"%[member_page+1,member_pages]
			pager.modulate = Color("ffb066") if alert else Color.WHITE
			pager.add_theme_font_size_override("font_size",sign.get_theme_font_size("font_size"))
			pager.size = sign.size
			pager.position = sign.position-Vector2(cell.x,0)
			pager.show()

func turn(member: bool) -> bool:
	if member and not expanded.is_empty():
		if member_pages <= 1:
			return false
		member_page += 1
	else:
		if groups.size() <= row_limit:
			return false
		collapse()
		page = (page+1)%maxi(1,ceili(groups.size()/float(row_limit)))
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
	elif cells[index].x == 0 and signs[cells[index].y].get_rect().has_point(pos):
		collapse()
	else:
		return false
	rebuild()
	return true
