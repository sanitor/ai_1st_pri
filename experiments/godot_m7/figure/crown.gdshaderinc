// Widen the temples gradually above the ears. Return width and its y derivative
// so both the baked skin normals and the cap normals follow the new profile.
vec2 crown_profile(float y) {
	float t = clamp((y-5.10)/1.60,0.,1.);
	return vec2(1.+.23*t*t*(1.5-.5*t), .23*t*(3.-1.5*t)/1.60);
}

// The jaw displacement is along -Z. Return the three smooth falloffs
// together so the skin shading can use the very same surface.
vec3 jaw_blend(vec3 p) {
	return clamp((vec3(abs(p.x),p.y,p.z)-vec3(.70,4.10,-.18))/vec3(.46,.76,.90),0.,1.);
}

vec3 jaw_weight(vec3 t) {
	return 1.-t*t*(3.-2.*t);
}

vec3 jaw_normal(vec3 n, vec3 p) {
	vec3 t = jaw_blend(p);
	vec3 w = jaw_weight(t);
	vec3 gradient = -.36*6.*t*(1.-t)*w.yzx*w.zxy*vec3(sign(p.x),1.,1.)/vec3(.46,.76,.90);
	n.z /= 1.-gradient.z;
	n.xy += n.z*gradient.xy;
	return n;
}

vec3 crown_normal(vec3 n, vec3 p) {
	vec2 profile = crown_profile(p.y);
	n.x /= profile.x;
	n.y -= n.x*p.x*profile.y;
	return normalize(n);
}
