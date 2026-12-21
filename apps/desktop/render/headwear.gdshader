shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://render/crown.gdshaderinc"
uniform vec3 tint;
uniform bool crop = false;
void vertex() {
	if (crop) {
		NORMAL = crown_normal(NORMAL,VERTEX);
		VERTEX.x *= crown_profile(VERTEX.y).x;
	}
}

void fragment() {
	vec3 n = normalize(NORMAL)*(FRONT_FACING ? 1. : -1.);
	float key = dot(n, normalize(vec3(-.38,.8,.53)));
	float fill = max(0.,dot(n,normalize(vec3(.86,.40,.23))));
	float shade = 1.-smoothstep(-.85,.62,key+.32*fill);
	vec3 base = mix(COLOR.rgb,tint*COLOR.r,COLOR.a);
	vec3 c = base*(.9+.24*key+.108*fill)+.045*max(key,0.);
	c *= exp(-shade*vec3(.028,.142,.324));
	ALBEDO = pow(max(c,vec3(0.)),vec3(2.2));
}
