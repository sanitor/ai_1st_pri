shader_type spatial;
render_mode unshaded;
varying vec3 wood_pos;

void vertex() {
	wood_pos = VERTEX;
}

void fragment() {
	vec3 p = wood_pos;
	float phase = 2.9*p.y + 1.15*sin(.16*p.x+.19*p.y) + .55*sin(.36*p.x-.2*p.y);
	float grain = .024*sin(phase) + .012*sin(phase*1.91) + .015*cos(.67*phase);
	vec3 n = normalize(NORMAL);
	float key = dot(n,normalize(vec3(-.38,.80,.53)));
	float fill = max(0.,dot(n,normalize(vec3(.86,.40,.23))));
	float shade = 1.-smoothstep(-.85,.62,key+.32*fill);
	vec3 base = vec3(.925,.665,.315);
	vec3 pigment = base*(.9+.24*key+.108*fill+grain) + .053*max(key,0.);
	pigment *= exp(-shade*vec3(.06,.20,.40));
	pigment += vec3(.12,.08,.04)*pow(max(dot(n,normalize(vec3(-.17,.48,.86))),0.),20.);
	ALBEDO = pow(max(pigment,vec3(.0)),vec3(2.2));
}
