extends RefCounted

const Builder := preload("res://render/headwear.gd")
# Preview-only geometry uses vertex normals and the classroom's pigment IDs.
const SHIRT := Color("9c8b29e6")
const CUFF := Color(.84,.84,.84,.5)
const PANTS := Color("955c36e6")
const SKIN := Color("ffca91e6")
const WRIST := 1.38

# Rings run from bottom to top: height, lateral center, depth, half-width, half-depth.
static func rings(builder: Builder, profile: Array, color: Color, side := 1., power := .87) -> void:
	var steps := profile.size()-1
	builder.grid(40,steps,func(u: float,v: float):
		var r: Array = profile[roundi(v*steps)]
		var x := signf(sin(u))*pow(absf(sin(u)),power)
		var z := signf(cos(u))*pow(absf(cos(u)),power)
		return Vector3(side*r[1]+x*r[3],r[0],r[2]+z*r[4])
	,color)

static func shirt(tucked: bool) -> ArrayMesh:
	var b := Builder.new()
	# The shirt narrows inside the waistband. Outerwear wraps over the hips
	# with a rolled lower edge, including at the sides and back.
	var profile := [
		[2.19,0,0,.01,.01],[2.23,0,0,.79,.49],[2.36,0,0,.875,.555],
		[2.425,0,0,.925,.60],[2.50,0,0,.992,.642],[2.60,0,0,1.01,.653]
	] if tucked else [
		[1.99,0,0,.01,.01],[1.994,0,0,.958,.636],[2.01,0,0,1.039,.686],
		[2.045,0,0,1.075,.712],[2.10,0,0,1.087,.722],[2.23,0,0,1.083,.714],
		[2.49,0,0,1.055,.686]
	]
	profile.append_array([
		[2.82,0,0,1.,.626],[3.12,0,0,.97,.60],[3.35,0,0,.936,.605],
		[3.54,0,0,.887,.573],[3.69,0,-.015,.814,.532],
		[3.82,0,-.04,.69,.47],[3.91,0,-.07,.54,.42],[3.96,0,0,.01,.01]
	])
	rings(b,profile,SHIRT)
	for s in [-1.,1.]:
		# Trace a single arc from the collar to the outside of the cuff.
		rings(b,[
			[2.24,1.36,.065,.24,.255],[2.31,1.36,.055,.282,.31],
			[2.39,1.345,.04,.30,.332],[2.55,1.319,.01,.308,.347],
			[2.76,1.26,-.01,.326,.373],[2.98,1.188,-.022,.341,.389],
			[3.17,1.092,-.018,.36,.406],[3.34,.986,0,.36,.414],
			[3.49,.891,0,.344,.417],[3.62,.802,0,.307,.407],
			[3.73,.714,0,.254,.373],[3.82,.62,0,.19,.303],
			[3.88,.542,0,.107,.21],[3.91,.47,0,.02,.03]
		],SHIRT,s,1.)
		rings(b,[
			[2.15,WRIST,.08,.19,.20],[2.158,WRIST,.08,.243,.265],
			[2.19,1.372,.08,.265,.281],[2.29,1.36,.06,.278,.302],
			[2.33,1.36,.06,.24,.26]
		],CUFF,s)
	return b.finish()

static func hands() -> ArrayMesh:
	var b := Builder.new()
	for s in [-1.,1.]:
		# One continuous surface from rounded fingertips to inside the cuff.
		# The thumb sits toward the front and the fingers curl in toward the leg.
		b.grid(48,32,func(u: float,v: float):
			var a := PI*(v-.5)
			var h := sin(a)
			var w := pow(maxf(.0001,cos(a)),.68)*(1.-.16*smoothstep(.1,.74,h))
			var thumb := exp(-pow((h+.05)*2.9,2.)-8.*(1.-cos(u-.34)))
			var crease := exp(-pow((h+.39)*7.,2.)-5.*(1.-cos(u-.37)))
			var x := .201*w*sin(u)+.039*thumb-.014*crease-.062*pow(maxf(0.,-h),2.)
			var z := .248*w*cos(u)+.080*thumb-.026*crease
			return Vector3(s*(WRIST+x),1.97+.35*h+.028*cos(u)*w,.09+z-.032*h)
		,SKIN,s < 0.)
	return b.finish()

static func trousers(tucked: bool) -> ArrayMesh:
	var b := Builder.new()
	# Each round leg opens into half the hip at the inseam. Blend the two
	# cross sections gradually so there is no separate cap across the thighs.
	# Height, leg center, radius, depth, fraction of hip profile.
	var rows := [
		[.54,.495,.01,.01,0.],[.60,.495,.345,.379,0.],
		[.68,.495,.39,.424,0.],[.79,.496,.401,.441,0.],
		[.93,.50,.43,.472,0.],[1.13,.509,.477,.513,0.],
		[1.34,.516,.499,.546,0.],[1.49,.51,.51,.558,0.],
		[1.57,.51,.51,.566,.07],[1.66,.509,.509,.575,.26],
		[1.78,.505,.505,.587,.6],[1.93,.50,.50,.606,.89],
		[2.09,.491,.491,.616,1.],[2.23,.476,.476,.604,1.],
		[2.30,.46,.46,.59,1.],[2.33,.41,.41,.53,1.],[2.34,.01,.01,.01,1.]
	]
	const COLS := 48
	for s in [-1.,1.]:
		var start := b.vertices.size()
		b.grid(COLS,rows.size()-1,func(u: float,v: float):
			var r: Array = rows[roundi(v*(rows.size()-1))]
			var a := u*COLS/(COLS-1.)
			var x := lerpf(r[1]-r[2]*cos(a), (r[1]+r[2])*sin(a*.5),r[4])
			var z := lerpf(sin(a),cos(a*.5),r[4])*float(r[3])
			return Vector3(s*x,r[0],.8+z)
		,PANTS,s < 0.)
		# Match the front and back normals across the mirrored center seam.
		for j in range(8,rows.size()):
			for k in [0,COLS-1]:
				var idx: int = start+j*COLS+k
				var n := b.normals[idx]
				n.x = 0.
				b.normals[idx] = n.normalized()
	if tucked:
		rings(b,[
			[2.21,0,.8,.86,.54],[2.228,0,.8,.966,.623],
			[2.26,0,.8,.984,.645],[2.372,0,.8,.976,.638],
			[2.402,0,.8,.95,.617],[2.414,0,.8,.86,.54]
		],PANTS,1.,1.)
	return b.finish()
