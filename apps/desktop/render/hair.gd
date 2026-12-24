extends RefCounted

# Each cut is a continuous surface. Angles start at the forehead, with the
# two temples at +/- PI/2. The hem rolls back inside the shell.
const BASE := Color(.97,.97,.97,1)
const RIBBON := Color(.84,.34,.25,0)

static func hairline(kind: int, u: float) -> float:
	var a := absf(u)
	var side := 5.18-.66*smoothstep(1.58,2.88,a)
	var bang := 5.93
	match kind:
		2: bang = 5.54+.72*smoothstep(-.47,.69,u)+.41*smoothstep(.42,.98,-u)
		3:
			bang = 5.81-.075*cos(5.*u)-.065*cos(12.*u)
		4: bang = 5.75+.39*exp(-pow((u+.27)*3.6,2.))+.075*sin(9.*u)
		5: bang = 6.05+.19*cos(4.*u)-.16*sin(3.*u)
		6: bang = 5.59+.58*exp(-pow(u*3.8,2.))
		7: bang = 5.67+.038*cos(6.*u)+.12*exp(-pow((u-.35)*16.,2.))
		8: bang = 5.72-.21*u*u+.043*sin(6.*u)
		10: bang = 5.6+.56*exp(-pow((u+.14)*3.1,2.))
		11: bang = 5.81+.28*smoothstep(-.27,.52,u)+.065*cos(9.*u)
		12: bang = 6.13-.17*a*a
		13: bang = 6.18-.16*pow(sin(u*2.3),2.)
		15: bang = 5.92+.17*cos(u*3.)
		14: bang = 5.82+.112*cos(12.*u+.4)+.05*sin(7.*u)
		16: bang = 6.08+.058*cos(6.*u)
		17: bang = 5.71+.077*cos(5.*u)+.066*sin(12.*u)
	if kind == 9:
		# The edge steps down behind the cheek panels, not across the face.
		return 5.728 if a < .88 else 3.33+.134*cos(2.*u)
	if kind in [8,10]:
		var hem := 4.028+.043*cos(2.*u) if kind == 8 else 3.24+.10*cos(7.*u)
		if kind == 10:
			hem += .11*cos(5.*u+.3)
		# Raise the centre of the nape behind the neck.
		hem += (.025 if kind == 8 else .42)*smoothstep(2.12,3.07,a)
		return lerpf(bang,hem,smoothstep(.70,1.09,a))
	if kind in [14,15]:
		side -= .112+.065*cos(9.*u)
	if kind in [2,3,6,7,11,17]:
		side -= .26*exp(-pow((a-1.11)*8.,2.))
	return lerpf(bang,side,smoothstep(.64,1.19,a))

static func build(b, kind: int) -> void:
	var long := kind in [8,9,10]
	var curly := kind == 14
	var top := 7.13
	var width := 1.57
	var depth := 1.623
	match kind:
		3:
			top = 7.15
			width = 1.602
		13:
			top = 6.98
			width = 1.344
			depth = 1.487
		8,10: width = 1.663
		9: width = 1.592
		4,5,11,16,17:
			top = 7.01
			width = 1.48
			depth = 1.548
		12:
			top = 6.976
			width = 1.357
			depth = 1.49
		14:
			top = 7.26
			width = 1.625
			depth = 1.694
		15:
			top = 7.68
			width = 1.986
			depth = 1.876
	# Shade the valleys between locks without baking any light onto the face.
	var shades := PackedFloat32Array()
	var curls := PackedVector3Array()
	if curly:
		# Scatter centres over a sphere, rather than aligning them to rings.
		var count := 105
		for i in count:
			var h := 1.-2.*(i+.5)/count
			var angle := 2.39996323*i+.43+.092*cos(3.4*i)
			var radius := sqrt(1.-h*h)
			curls.append(Vector3(radius*sin(angle),h,radius*cos(angle)))
	b.grid(96,32,func(angle: float,v: float):
		var u := wrapf(angle,-PI,PI)
		var edge := hairline(kind,u)
		var t := maxf(0.,(v*32.-4.)/28.)
		var roll := minf(1.,v*8.)
		var y := lerpf(edge,top,sin(t*1.5707))
		var upper := maxf(0.,(y-5.58)/(top-5.58))
		var lower := maxf(0.,(5.58-y)/1.69)
		var r := pow(maxf(0.,1.-upper*upper),.44)
		if not long:
			r *= sqrt(maxf(.32,1.-.98*lower*lower))
			r -= .095*(1.-smoothstep(4.29,4.96,y))*smoothstep(.0,.8,-cos(u))
		var front := smoothstep(.02,.92,cos(u))
		var flow := u+.066*sin(3.*u+2.*t)
		var shift := 0.
		var lift := 0.
		var ripple := .054
		if kind in [2,11]:
			flow -= .98*t*front
			shift = .11*sin(PI*t)*front
		elif kind == 3:
			# Opposite flow at the temples, equal volume on either side of the crown.
			flow = u+.214*sin(3.*u)*sin(PI*t)-.045*sin(5.*u)*cos(PI*t)
			ripple = .053
			lift = -.142*sin(PI*t)*cos(5.*u)
			r += .061*cos(6.*u)*sin(PI*t)
		elif kind == 13:
			flow += .54*t
			ripple = .014
		elif kind in [6,10]:
			lift = -.17*exp(-pow(u*5.,2.))*sin(PI*t)
			flow += .5*t*tanh(5.*u)*front
		elif kind in [4,5,16,17]:
			flow += .56*t*sin(2.*u+.37)
			ripple = .039
		elif kind == 12:
			ripple = .006
			r = pow(maxf(0.,1.-pow(upper,3.5)),.32)*sqrt(maxf(.32,1.-.79*lower*lower))
		if long:
			var fall := smoothstep(.69,1.12,absf(u))
			shift = 0.
			var hem := 1.-smoothstep(edge,edge+.62,y)
			if kind == 8:
				r -= .165*fall*hem
			elif kind == 9:
				r += fall*(.032-.067*lower-.032*hem)
				ripple = .033
				flow = u+.052*sin(3.*u+1.2*t)
			elif kind == 10:
				var sway := .176*sin(3.57*y+.78*cos(u*3.))
				flow += sway*fall
				r += fall*(.022+.057*cos(6.*flow)-.121*hem)
				ripple = .052
			# Wrap the ears and taper the sides toward the jaw.
			r += .032*fall*exp(-pow((y-4.97)*2.6,2.))
		var grooves := 9.*flow+.79*sin(4.*u+.4)+.31*sin(6.*u+4.*t)
		if kind in [7,8,17]:
			grooves = 11.*flow+.78*sin(5.*u+3.*t)
			ripple *= .59
		if kind == 3:
			grooves = PI+12.*flow+.61*sin(4.*u)*cos(PI*t)
		elif kind == 13:
			grooves = 8.*flow+.49*cos(3.*u+.3)
		var valley := pow(.5+.5*cos(grooves),4.)
		var detail := ripple*(.85-1.52*valley)+.01*cos(15.*flow)
		var shade := 1.-minf(.178,2.93*ripple)*valley*r
		if kind in [2,3,6,7,8,10,11]:
			lift += .088*front*pow(.5+.5*cos(grooves),4.)*(1.-t)
		if kind in [4,5,16,17]:
			lift += .047*cos(grooves)*sin(PI*t)
		if curly:
			var direction := Vector3(r*sin(u),upper-lower,r*cos(u)).normalized()
			var nearest := 1.
			for center in curls:
				nearest = minf(nearest,direction.distance_squared_to(center))
			var valley_depth := smoothstep(.0,6.2,nearest*curls.size())
			detail = .068-.132*valley_depth+.029*sin(7.*u+y*3.)
			lift = detail*upper
			shade = 1.-.096*valley_depth
		if kind == 15:
			# A full, soft halo with the lower edge turning behind the ears.
			var start := -.957+1.018*smoothstep(.18,.952,cos(u))+.034*sin(8.*u+.8)
			var a := lerpf(start,PI*.5,t)
			y = 5.89+(top-5.89)*sin(a)
			r = cos(a)*(1.-.063*(1.-smoothstep(0.,.105,t))*(1.-front))
			var wave := sin(12.*u+2.8*y)*cos(8.*y+sin(5.*u))
			var fine := sin(23.*u+y*5.)*cos(15.*y+sin(9.*u))
			detail = .042*wave+.026*fine-.45*front*(1.-smoothstep(0.,.27,t))
			lift = (.037*wave+.021*fine)*r
			shade = .984+.021*fine+.018*wave
		var pad := (detail-.27*(1.-sin(roll*PI*.5)))*r
		if kind == 12:
			pad = -.138*(1.-sin(roll*PI*.5))*r
		var x := (width*r+pad)*sin(u)+shift
		if kind == 10:
			x += .107*sin(u)*sin(4.22*y+.45)*smoothstep(.46,1.28,absf(u))*(1.-smoothstep(4.54,6.21,y))
		var z := (depth*r+pad)*cos(u)
		if long:
			z -= .14*smoothstep(.8,1.6,absf(u))*(1.-smoothstep(edge,edge+.5,y))
		if kind == 15:
			z -= .23*(1.-front)
		shades.append(shade*(.78+.22*smoothstep(.0,.14,v)))
		return Vector3(x,y+lift-.059*sin(roll*PI),z)
	,BASE)
	for i in shades.size():
		b.colors[i] = Color(shades[i],shades[i],shades[i],1.)
	match kind:
		9: sidelocks(b)
		13: pompadour(b)
		4,16:
			for side in [-1.,1.]:
				bun(b,Vector3(1.17*side,6.72,-.57),.582 if kind == 4 else .713,kind == 16)
		5: bun(b,Vector3(.0,7.09,-.72),.683,false)
		11:
			b.grid(28,24,func(u: float,t: float):
				var r := pow(maxf(.001,sin(PI*t)),.56)*(.68-.28*t)
				return Vector3(.88+.78*t+r*sin(u),6.63-2.43*t+.39*sin(PI*t),-.66-.91*sin(t*2.25)+r*cos(u))
			,BASE,true)
		17:
			for side in [-1.,1.]:
				braid(b,side)

static func bun(b, center: Vector3, radius: float, puff: bool) -> void:
	b.grid(32,20,func(u: float,v: float):
		var a := (v-.5)*PI
		var r := radius*cos(a)
		r *= 1.+(.116*sin(7.*u+.91*cos(a*6.)) if puff else .052*cos(6.*u+4.*a))
		return center+Vector3(r*sin(u),radius*sin(a)*.92,r*cos(u))
	,BASE)

static func braid(b, side: float) -> void:
	for i in 2:
		b.grid(12,32,func(u: float,t: float):
			var a := PI*(4.5*t+i)
			var r := .252-.127*t
			var x := 1.208+.158*sin(PI*t)+.096*sin(a)-.25*pow(1.-t,4.)
			return Vector3(side*x+r*sin(u),5.38-1.82*t,-.68+.86*t+.091*cos(a)+r*cos(u))
		,BASE,true)
	b.oval(Vector3(side*1.224,3.61,.171),Vector3(.207,.081,.185),RIBBON)
	b.oval(Vector3(side*1.19,3.41,.17),Vector3(.145,.24,.155),BASE,-side*.27)

# The raised forelock has its own profile. It projects beyond the forehead,
# rounds over at the front and tapers all the way back to the crown.
static func pompadour(b) -> void:
	b.grid(40,56,func(u: float,v: float):
		var a := PI*(v-.5)
		var x := 1.16*sin(a)
		var r := pow(maxf(.0001,cos(a)),.845)
		var sweep := .17*cos(u)+.21*sin(u)
		var valley := pow(.5+.5*cos(13.*(x+sweep)),3.)*r
		var depth := (1.519-.049*valley)*r*cos(u)
		var y := 6.393+.288*depth+.089*x+(.817-.049*valley)*r*sin(u)
		return Vector3(x,y,.494+depth)
	,BASE,true)

# Blunt horizontal bangs meet a pair of straight cheek-length sidelocks.
static func sidelocks(b) -> void:
	for side in [-1.,1.]:
		b.grid(20,18,func(u: float,v: float):
			var t := .5-.5*cos(PI*v)
			var r := smoothstep(.0,.06,v)*(1.-smoothstep(.56,.98,v))
			var x: float = 1.183-.434*t*t+.224*b.rounded(sin(u),.53)*r
			var z: float = 1.037+.171*t-.605*t*t*t+.202*b.rounded(cos(u),.63)*r
			return Vector3(side*x,4.531+2.289*t,z-.63*(x-1.179))
		,BASE,side < 0.)
