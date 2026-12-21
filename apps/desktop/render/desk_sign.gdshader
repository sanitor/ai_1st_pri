shader_type spatial;
render_mode unshaded;
uniform bool alert = false;
varying vec3 wood_pos;

void vertex() {
	wood_pos = VERTEX;
}

void fragment() {
	vec3 p = wood_pos;
	float phase = 83.*p.y + 1.2*sin(3.7*p.x+4.*p.y) + .7*sin(7.1*p.x+p.y);
	float grain = (.027*sin(phase)+.012*sin(phase*2.27))*exp(-.14*fwidth(phase));
	float key = dot(normalize(NORMAL),normalize(vec3(-.38,.80,.53)));
	float edge = smoothstep(.015,.12,.135-p.z);
	vec3 maple = alert ? vec3(1.,.69,.30) : vec3(1.,.864,.595);
	vec3 pigment = maple*(.93+.16*key+grain);
	pigment *= mix(vec3(1.),vec3(.93,.76,.59),edge);
	pigment *= 1.-vec3(.04,.09,.14)*smoothstep(.18,.435,p.y);
	ALBEDO = pow(max(pigment,vec3(.0)),vec3(2.2));
}
