// Facial markings use the unposed head coordinates so they follow every head pose.
uniform vec3 skin_ink = vec3(0.);
uniform bool portrait = false;
uniform vec3 hair_ink = vec3(0.);
uniform int haircut = 0;
uniform float sleeping = 0.;
uniform int eyes_kind = 0;
uniform float eye_scale = 1.;
uniform float eye_spacing = .514;
uniform int eyebrow = 0;
uniform int smile = 0;
uniform int cheeks = 0;
uniform vec3 iris = vec3(.27,.135,.07);

float ink_mask(float d, float aa) {
	return 1.-smoothstep(-aa,aa,d);
}

vec3 draw_face(vec3 c, vec2 p, float aa) {
	vec2 q = vec2(abs(p.x),p.y);
	vec3 cocoa = vec3(.34,.158,.083);
	vec2 cheek = q-vec2(.712,4.489);
	if (cheeks == 1 || cheeks == 3) {
		c = mix(c,vec3(1.,.39,.34),.51*exp(-dot(cheek*vec2(5.,8.),cheek*vec2(5.,8.))));
	}
	if (cheeks == 2 || cheeks == 3) {
		float specks = min(length(cheek),min(length(cheek-vec2(.105,.041)),length(cheek-vec2(-.106,.046))));
		c = mix(c,vec3(.62,.29,.137),.84*ink_mask(specks-.032,aa));
	}
	if (eyes_kind != 0 && sleeping < .95) {
		vec2 e = (q-vec2(eye_spacing,4.705))/eye_scale;
		float lid = max(eyelid,.09);
		e.y /= lid;
		vec2 radius = vec2(.137,.164);
		if (eyes_kind == 2) { radius = vec2(.095,.103); }
		if (eyes_kind == 3) { radius = vec2(.185,.115); e.y *= 1.+.45*abs(e.x)/radius.x; }
		if (eyes_kind == 4) { radius = vec2(.168,.189); }
		float d = (length(e/radius)-1.)*radius.x;
		if (eyes_kind == 5) {
			d = length(vec2(max(abs(e.x)-.116,0.),e.y-.04+3.8*e.x*e.x))-.033;
		}
		if (eyes_kind == 6) {
			d = length(vec2(max(abs(e.x)-.104,0.),e.y))-.049;
		}
		// Keep the pupil legible when skin and iris have similar luminance.
		float contrast = 1.-smoothstep(.4,.7,skin_ink.r);
		vec3 eye = iris*(.96-.95*e.y)*(1.-.55*contrast);
		if (eyes_kind == 4) {
			vec2 star = abs(e-vec2(-.035,.037));
			float sparkle = sqrt(star.x)+sqrt(star.y);
			eye = mix(eye,vec3(1.,.94,.76),ink_mask((sparkle-.303)*.35,aa));
			eye = mix(eye,vec3(.99,.86,.69),ink_mask(length(e-vec2(.066,-.06))-.025,aa));
		}
		if (eyes_kind == 1 || eyes_kind == 3 || (eyes_kind == 2 && contrast > .5)) {
			eye += .55*ink_mask(length(e-vec2(-.034,.046))-.029,aa);
		}
		c = mix(c,eye,ink_mask(d,aa));
	}
	if (eyebrow > 0) {
		float x = q.x-.52;
		float y = q.y-5.335-worry*(.52-q.x)*.6;
		if (eyebrow == 2) { y += 2.1*x*x-.054; }
		if (eyebrow == 3) { y -= .29*x; }
		if (eyebrow == 4) { y += .32*x; }
		float radius = (eyebrow == 3 ? .083 : .05);
		float d = length(vec2(max(abs(x)-.168,0.),y))-radius;
		c = mix(c,vec3(.4,.20,.10),ink_mask(d,aa));
	}
	if (smile > 0) {
		float x = q.x;
		float y = q.y-4.327-worry*(.054-1.28*x*x);
		float d = length(vec2(max(x-.186,0.),y-1.2*x*x))-.025;
		if (smile == 2) { d = length(vec2(max(x-.235,0.),y+.034-4.*(x-.117)*(x-.117)))-.028; }
		if (smile == 3) { d = (length(vec2(x*1.25,y))-.09); }
		if (smile == 4) { d = max(length(vec2(x,y*1.38))-.222,y-.043); }
		c = mix(c,vec3(.4,.145,.105),ink_mask(d,aa));
		if (smile == 4) { c = mix(c,vec3(.94,.44,.38),ink_mask(max(d+.032,length(vec2(x,y+.17))-.12),aa)); }
	}
	return c;
}
