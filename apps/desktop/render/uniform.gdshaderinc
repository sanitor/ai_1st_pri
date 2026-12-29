uniform ivec3 uniform_cut = ivec3(0);
const vec3 ivory = vec3(.99,.94,.82);

vec3 trouser_shape(vec3 p) {
	float center = sign(p.x)*.495;
	float width = 1.;
	if (uniform_cut.y == 1) {
		width = mix(.69,1.,smoothstep(1.27,1.44,p.y));
	} else if (uniform_cut.y == 2) {
		width += .065*(1.-smoothstep(.70,.76,p.y));
	} else if (uniform_cut.y == 3) {
		width = mix(.83,1.,smoothstep(.60,1.13,p.y));
	}
	p.xz = vec2(center,.8)+(p.xz-vec2(center,.8))*width;
	return p;
}

vec3 top_pattern(vec3 p) {
	float x = abs(p.x);
	float y = p.y;
	if (uniform_cut.x == 2) {
		float v = y-x*1.18;
		if (p.z > .25 && x < .75 && v > 2.94) {
			if (v > 3.09) return ivory;
			return v < 3.02 ? shirt_color*.55 : ivory;
		}
		if (y < 2.29) return shirt_color*.69;
		return shirt_color*(.98+.035*cos(p.x*80.));
	}
	if (uniform_cut.x == 3) {
		if (y < 2.26) return shirt_color*.72;
		if (p.z > .23 && y < 2.84 && x < .69-(y-2.26)*.52) return shirt_color*.86;
	}
	if (uniform_cut.x == 4) {
		if (x < .043 && p.z > .2) return ivory;
		if (abs(y-3.23-.36*x)<.10 && x < 1.06) return ivory;
		if (x > 1.27 && abs(x-1.39) < .081) return ivory;
		if (y < 2.27) return shirt_color*.6;
	}
	if (uniform_cut.x == 5) {
		if (y > 3.32-.01*x+.54*min(x,.72) && x < .85) return ivory;
		if (abs(y-2.26)<.058 || abs(y-2.44)<.033) return ivory;
	}
	return shirt_color;
}

vec3 pants_pattern(vec3 p) {
	float x = abs(p.x);
	if (uniform_cut.y == 1 && p.y < 1.36) {
		return abs(p.y-1.06)<.047 || abs(p.y-1.20)<.034 ? pants_color : ivory;
	}
	if (uniform_cut.y == 2) {
		if (p.y < .89) return mix(pants_color,ivory,.47);
		if (abs(x-.84)<.017) return ivory*.83;
	}
	if (uniform_cut.y == 3 && abs(x-.88)<.07) return ivory;
	if (uniform_cut.y == 4) {
		vec2 checks = abs(fract(vec2(p.x,p.y+p.z*.07)*2.7)-.5);
		if (min(checks.x,checks.y)<.038) return mix(pants_color,ivory,.45);
		if (max(checks.x,checks.y)<.28) return pants_color*.58;
	}
	return pants_color;
}
