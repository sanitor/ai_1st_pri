extends RefCounted

# Index order is part of the saved project settings.
const STYLES := [
	["翻领","圆领蝴蝶结","学院毛衣","连帽衫","运动套装","水手套装"],
	["直筒裤","短裤长袜","卷边牛仔裤","运动裤","格纹裤"],
	["系带鞋","运动鞋","搭扣鞋","短靴"]]
const SETS := {4:3,5:4}
const PALETTES := [
	["9c8b29","4490c6","c15c45","354e83","459680","e4aa40","9974aa"],
	["955c36","5582aa","344264","687949","793c47","544c62"],
	["714429","e9cf9c","364363","ad403e","3c3436","407868"]]
const Portrait := preload("res://render/portrait.gd")
const Builder := preload("res://render/headwear.gd")
static var trims := {}

static func apply(parts: Dictionary, cuts: Array, colors: Array) -> void:
	var shirt := Portrait.ink(PALETTES[0][colors[0]])
	var pants := Portrait.ink(PALETTES[1][colors[1]])
	var shoes := Portrait.ink(PALETTES[2][colors[2]])
	if cuts[0] == 4:
		pants = shirt*.74
	elif cuts[0] == 5:
		pants = Portrait.ink("35436b")
	for node in [parts.body,parts.shirt,parts.collar]:
		var material: ShaderMaterial = node.material_override
		material.set_shader_parameter("shirt_color",shirt)
		material.set_shader_parameter("pants_color",pants)
		material.set_shader_parameter("shoe_color",shoes)
		material.set_shader_parameter("uniform_cut",Vector3i(cuts[0],cuts[1],cuts[2]))
	parts.blouse.visible = cuts[0] == 1
	parts.collar.visible = cuts[0] in [0,2]
	attach(parts.get("shirt_anchor",parts.body),"NeckTrim",cuts[0] if cuts[0] >= 2 else 0,parts.collar.material_override)
	attach(parts.body,"FootTrim",cuts[2],parts.body.material_override)

static func attach(parent: Node3D, key: String, style: int, material: ShaderMaterial) -> void:
	var node := parent.get_node_or_null(key) as MeshInstance3D
	if style == 0:
		if node:
			node.hide()
		return
	if not node:
		node = MeshInstance3D.new()
		node.name = key
		parent.add_child(node)
	var id := key+str(style)
	if not trims.has(id):
		var builder := Builder.new()
		if key == "NeckTrim":
			collar(builder,style)
		else:
			footwear(builder,style)
		trims[id] = builder.finish()
	node.mesh = trims[id]
	node.material_override = material
	node.show()

# Alpha below one identifies the added geometry, which has real vertex normals.
const IVORY := Color(.99,.94,.81,0.)
const RED := Color(.82,.23,.19,0.)
const CLOTH := Color(.88,.88,.88,.5)
const DARK := Color(.16,.22,.38,0.)
const LEATHER := Color(.9,.9,.9,.75)

static func collar(b: Builder, style: int) -> void:
	if style == 2:
		b.oval(Vector3(0,3.32,.637),Vector3(.105,.28,.057),RED,0,.65,12)
		b.oval(Vector3(0,3.57,.66),Vector3(.137,.115,.087),RED,0,.7,12)
		return
	# Rolled neck opening, dipping toward the zipper.
	b.grid(32,10,func(u: float,v: float):
		var a := TAU*v
		var front := cos(u)
		var r := .58 + (.18 if style == 3 else .09)*cos(a)
		return Vector3(sin(u)*r,3.88-.20*front+.16*sin(a),front*r-.035)
	,CLOTH if style != 5 else IVORY)
	if style == 3:
		b.oval(Vector3(0,3.64,-.69),Vector3(.89,.48,.47),CLOTH)
		for s in [-1,1]:
			b.oval(Vector3(.21*s,3.39,.638),Vector3(.038,.31,.039),IVORY,s*.14,1.,10)
			b.oval(Vector3(.25*s,3.12,.635),Vector3(.057,.074,.052),IVORY,0,.8,10)
	elif style == 4:
		b.oval(Vector3(0,3.51,.66),Vector3(.068,.114,.05),IVORY,0,.6,10)
	else:
		for s in [-1,1]:
			b.oval(Vector3(.41*s,3.62,.516),Vector3(.49,.154,.116),IVORY,s*.53,.72,16)
			b.oval(Vector3(.15*s,3.22,.638),Vector3(.094,.27,.046),RED,s*.48,.64,12)
		b.oval(Vector3(0,3.43,.676),Vector3(.157,.14,.087),RED,0,.75,12)

static func footwear(b: Builder, style: int) -> void:
	for s in [-1,1]:
		var x: float = s*.495
		if style == 1:
			b.oval(Vector3(x,.35,1.47),Vector3(.424,.208,.236),IVORY,0,.72,12)
		elif style == 2:
			b.oval(Vector3(x,.615,1.394),Vector3(.397,.095,.19),LEATHER,0,.7,12)
			b.oval(Vector3(x+s*.32,.612,1.525),Vector3(.086,.085,.056),Color(.99,.69,.22,0.),0,.7,10)
		else:
			b.oval(Vector3(x,.733,.823),Vector3(.519,.38,.566),LEATHER,0,.46,16)
			b.oval(Vector3(x,1.043,.8),Vector3(.549,.117,.585),IVORY,0,.54,16)
