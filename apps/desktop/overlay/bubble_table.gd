extends RefCounted

# Only build native RichTextLabel cells. Never interpret provider text as BBCode.
static func cells(line: String) -> PackedStringArray:
	var clean := line.strip_edges().trim_prefix("|").trim_suffix("|")
	var parts := clean.replace("\\|","\u001f").split("|")
	for i in parts.size():
		parts[i] = parts[i].replace("\u001f","|").strip_edges()
	return parts

static func render(body: RichTextLabel, text: String) -> void:
	body.clear()
	body.text = ""
	if not text.contains("|") or not text.contains("---"):
		body.text = text
		return
	var lines := text.split("\n")
	var i := 0
	while i < lines.size():
		if i > 0:
			body.newline()
		if i+2 < lines.size() and lines[i].contains("|") and lines[i+1].contains("---"):
			var headings := cells(lines[i])
			var divider := cells(lines[i+1])
			var valid := headings.size() >= 2 and headings.size() == divider.size()
			for part in divider:
				var rule := part.trim_prefix(":").trim_suffix(":")
				if rule.length() < 3 or not rule.replace("-","").is_empty():
					valid = false
			if valid:
				var rows := [headings]
				var j := i+2
				while j < lines.size() and lines[j].contains("|"):
					var row := cells(lines[j])
					if row.size() != headings.size():
						break
					rows.append(row)
					j += 1
				if rows.size() > 1:
					draw_rows(body,rows)
					i = j
					continue
		body.add_text(lines[i])
		i += 1

static func draw_rows(body: RichTextLabel, rows: Array) -> void:
	var columns: int = rows[0].size()
	# A wide grid is illegible in a narrow hover panel. Group fields by row.
	if columns > 4:
		for r in range(1,rows.size()):
			if r > 1:
				body.newline()
			for c in columns:
				if c:
					body.newline()
				body.push_color(Color("995121"))
				body.add_text(rows[0][c]+"  ")
				body.pop()
				body.add_text(rows[r][c])
		return
	var inset := roundi(body.get_theme_font_size("normal_font_size")*.38)
	body.push_table(columns)
	for c in columns:
		body.set_table_column_expand(c,true)
	for r in rows.size():
		for value in rows[r]:
			body.push_cell()
			var color := Color("f4dba6") if r == 0 else (Color("fffaeb") if r%2 else Color("fbedce"))
			body.set_cell_row_background_color(color,color)
			body.set_cell_padding(Rect2(inset,inset*.6,inset,inset*.6))
			body.add_text(value if not value.is_empty() else " ")
			body.pop()
	body.pop()
