shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform float view_height;
uniform vec2 clip_planes;
uniform float distance_to_target;
void vertex() {
	POSITION = vec4(VERTEX.xy,1.,1.);
}
float height(vec2 p) {
	float raw = textureLod(depth_map,p,0.).r;
	if (distance_to_target>0.) {
		float near_z = clip_planes.x;
		float far_z = clip_planes.y;
		return far_z - near_z*far_z/(mix(near_z,far_z,raw));
	}
	return raw*(clip_planes.y-clip_planes.x);
}
float slope(float a, float b) {
	return abs(a)<abs(b) ? a : b;
}
void fragment() {
	// Reverse-Z. Distances and sample offsets are in world units.
	vec2 pixel = 1./VIEWPORT_SIZE;
	float scale = view_height*pixel.y;
	float z = height(SCREEN_UV);
	if (z < .001) { discard; }
	if (distance_to_target>0.) {
		scale *= (clip_planes.y-z)/distance_to_target;
	}
	float dx = slope(height(SCREEN_UV+vec2(pixel.x,0))-z,z-height(SCREEN_UV-vec2(pixel.x,0)));
	float dy = slope(height(SCREEN_UV+vec2(0,pixel.y))-z,z-height(SCREEN_UV-vec2(0,pixel.y)));
	vec3 normal = normalize(vec3(-dx,-dy,scale));
	float occlusion = 0.;
	// Four complementary strata resolve into one output pixel at 2x.
	vec2 tile = mod(floor(FRAGCOORD.xy),2.);
	float phase = (tile.x+2.*tile.y)*.25;
	for (int i=0; i<12; i++) {
		float angle = (float(i)+phase)*.523598776;
		vec2 dir = vec2(cos(angle),sin(angle));
		float horizon = 0.;
		for (int j=0; j<7; j++) {
			float t = (float(j)+fract(phase+float(i)*.618))/7.;
			vec2 offset = round(dir*(1.4+1.21*t*t/scale));
			float dz = height(SCREEN_UV+offset*pixel)-z;
			vec3 delta = vec3(scale*offset,dz);
			float dist = length(delta);
			float above = max(0.,dot(delta,normal)/dist-.055);
			horizon = max(horizon,above*(1.-smoothstep(.05,1.53,dist)));
		}
		occlusion += horizon;
	}
	// Keep broad shade light and roll off gently inside tight folds.
	float weight = .215+.073*smoothstep(.9,3.4,occlusion);
	ALBEDO = vec3(.092,.021,.001);
	ALPHA = .91*tanh(occlusion*weight/.91);
}
