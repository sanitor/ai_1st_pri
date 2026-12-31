shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D surface_data : filter_linear, repeat_disable;
uniform float eyelid = 1.;
uniform float worry = 0.;
#include "res://render/portrait.gdshaderinc"
#include "res://render/crown.gdshaderinc"
uniform bool close_crop = false;
uniform bool sculpted_hair = false;
uniform vec3 petal_ink = vec3(0.);
uniform vec3 shirt_color = vec3(0.);
uniform vec3 pants_color = vec3(0.);
uniform vec3 shoe_color = vec3(0.);
varying vec3 trim_normal;
uniform bool blue_uniform = false;
uniform bool warm_skin = false;
uniform bool dark_hair = false;
uniform bool silhouette = false;
uniform bool seamless_shirt = false;
uniform bool neck_skin = false;
uniform bool neckline = false;
uniform mat4 torso_pose = mat4(1.);
uniform mat4 neck_pose = mat4(1.);
uniform mat4 skull = mat4(1.);
varying vec2 neck_weights;
varying vec4 cloth;

uniform mat4 arm_inverse;
uniform mat4 upper_arm = mat4(1.);
varying float shoulder_weight;
uniform mat4 band_local;
varying float anchor;
varying float band_weight;
uniform bool use_baked = true;
uniform bool paper = false;
// Per desk only. A zero scale leaves the original small plate on member desks.
instance uniform vec4 nameplate = vec4(0.);
uniform float palm_open = 0.;
uniform vec3 tip;
uniform float raise = 0.;
varying float torso_weight;
varying vec3 coord;
#include "res://render/uniform.gdshaderinc"
void vertex() {
	trim_normal = NORMAL;
	if (nameplate.x > 0. && VERTEX.z > 2.39 && distance(COLOR.rgb,vec3(255.,226.,175.)/255.) < .01) {
		vec3 local = VERTEX - vec3(0.,2.05,2.45);
		VERTEX = vec3(0.,nameplate.z,2.49) + local*vec3(nameplate.xy,.20/.105);
		if (nameplate.w > .5) { COLOR.rgb = vec3(1.,.69,.30); }
	}
	// Recess the original laces under the strap or boot.
	if (uniform_cut.z >= 2 && VERTEX.y < .9 && distance(COLOR.rgb,vec3(255.,226.,175.)/255.) < .01) {
		VERTEX.z -= .29;
	}
	if (uniform_cut.y != 0 && distance(COLOR.rgb,vec3(149.,92.,54.)/255.) < .01) {
		VERTEX = trouser_shape(VERTEX);
	}
	coord = VERTEX;
	if (portrait) {
		VERTEX.x *= crown_profile(coord.y).x;
		// Fill the underside of the jaw behind the chin, fading before the ears.
		vec3 jaw = jaw_weight(jaw_blend(coord));
		VERTEX.z -= .36*jaw.x*jaw.y*jaw.z;
	}
	if (close_crop && coord.z < 0.) {
		// Restore volume behind the ears under the close-fitting cap.
		float rear = smoothstep(.08,.76,-coord.z)*(1.-smoothstep(.65,1.15,abs(coord.x)));
		VERTEX.z -= .28*rear*smoothstep(4.06,5.09,coord.y)*(1.-smoothstep(5.7,6.65,coord.y));
	}
	if (portrait && COLOR.g < .4 && coord.z > .9 &&
			((smile > 0 && coord.y < 4.5) || (eyebrow > 0 && coord.y > 5.))) {
		VERTEX.z -= .50;
	}
	neck_weights = vec2(0.);
	if (neck_skin) {
		// Pin the base inside the shirt and join the upper neck to the skull.
		neck_weights.x = smoothstep(3.62,3.94,coord.y);
		neck_weights.y = smoothstep(3.94,4.24,coord.y);
	} else if (neckline) {
		// Collar tips and the bow follow less than the rim. Buttons stay put.
		neck_weights.x = .84*smoothstep(3.36,3.94,coord.y);
	} else if (seamless_shirt) {
		neck_weights.x = .55*smoothstep(3.24,3.96,coord.y)*(1.-smoothstep(.52,1.22,abs(coord.x)));
	}
	torso_weight = 0.;
	if (neck_skin || neckline) {
		torso_weight = 1.;
	} else if (seamless_shirt) {
		// Keep the planted elbows in place while the upper back bends.
		torso_weight = smoothstep(2.27,3.73,coord.y)*(1.-smoothstep(.18,.78,coord.z)*smoothstep(.7,1.,abs(coord.x)));
	}
	vec4 torso = mix(vec4(coord,1.),torso_pose*vec4(coord,1.),torso_weight);
	vec4 dressed = mix(torso,neck_pose*vec4(coord,1.),neck_weights.x);
	if (neck_skin || neckline) {
		VERTEX = mix(dressed,skull*vec4(coord,1.),neck_weights.y).xyz;
	}
	// Only the head receives this parameter. Move the brown lip and brows
	// along the surface of the cheek and forehead.
	if (worry > 0. && COLOR.g < .4 && coord.z > .9) {
		float x = abs(coord.x);
		if (coord.y < 4.5) {
			float dy = worry*(.107-2.54*x*x);
			VERTEX.y += dy;
			VERTEX.z += (.70-.38*x)*dy+.006*worry;
		} else {
			float dy = worry*(.52-x)*.64;
			VERTEX.y += dy;
			VERTEX.z += .14*dy;
		}
	}
	anchor = 0.;
	shoulder_weight = 0.;
	band_weight = 0.;
	cloth = vec4(0.);
	if (seamless_shirt) {
		cloth = textureLod(surface_data,UV,0.);
		anchor = 1.-smoothstep(.02,.625,coord.z)*smoothstep(.854,1.125,-coord.x)*smoothstep(2.76,2.94,coord.y)*(1.-smoothstep(3.61,3.78,coord.y));
		// The wrist section must follow the cuff across its full diameter.
		anchor *= 1.-smoothstep(.49,.72,coord.z)*smoothstep(.69,.85,-coord.x);
		band_weight = smoothstep(.54,.93,coord.z)*smoothstep(.72,.84,-coord.x);
		vec3 sleeve = mix(coord,(band_local*vec4(coord,1.)).xyz,band_weight);
		// Fade shoulder rotation across the armpit without lifting the hem.
		shoulder_weight = smoothstep(.92,1.16,-coord.x)*smoothstep(-.48,.06,coord.z)*smoothstep(2.54,2.83,coord.y);
		vec4 upper = mix(dressed,upper_arm*vec4(coord,1.),shoulder_weight);
		VERTEX = mix(sleeve, (arm_inverse*upper).xyz, anchor);
	}
}
void fragment() {
	vec4 baked = seamless_shirt ? cloth : texture(surface_data,UV);
	if (palm_open > 0.) {
		baked = mix(baked,texture(surface_data,UV2),palm_open);
	}
	bool trim = COLOR.a < .85;
	vec3 normal = COLOR.a < .95 ? normalize(trim_normal) : baked.rgb*2.-1.;
	if (trim) { baked.a = 0.; }
	if (portrait) { normal = crown_normal(jaw_normal(normal,coord),coord); }
	vec3 back_normal = mix(normal,mat3(torso_pose)*normal,torso_weight);
	vec3 dressed_normal = mix(back_normal,mat3(neck_pose)*normal,neck_weights.x);
	if (neck_skin || neckline) {
		normal = mix(dressed_normal,mat3(skull)*normal,neck_weights.y);
	}
	if (seamless_shirt) {
		vec3 sleeve_normal = mix(normal,mat3(band_local)*normal,band_weight);
		vec3 upper_normal = mix(dressed_normal,mat3(upper_arm)*normal,shoulder_weight);
		normal = mix(sleeve_normal,mat3(arm_inverse)*upper_normal,anchor);
	}
	vec3 n = normalize(mat3(VIEW_MATRIX * MODEL_MATRIX)*normal);
	float k = dot(n, normalize(vec3(-.38,.80,.53)));
	float fill = max(0.,dot(n,normalize(vec3(.86,.40,.23))));
	float rim = pow(1.-max(0.,n.z),3.);
	float shade = 1.-smoothstep(-.85,.62,k+.32*fill);
	vec3 base = COLOR.rgb;
	if (petal_ink.r > 0. && base.b > .6) { base = petal_ink; }
	if (distance(base,vec3(255.,202.,145.)/255.) < .01) {
		if (skin_ink.r > 0.) { base = skin_ink; }
		else if (warm_skin) { base = vec3(.854,.536,.347); }
	}
	// The classic eyes are a separate sculpt, outside draw_face().
	if (skin_ink.r > 0. && skin_ink.r < .7 && distance(base,vec3(83.,48.,29.)/255.) < .01) {
		base *= mix(.33,1.,smoothstep(.4,.7,skin_ink.r));
	}
	if (shirt_color.r > 0.) {
		if (trim) {
			if (COLOR.a > .4) { base *= COLOR.a > .65 ? shoe_color : shirt_color; }
		} else if (seamless_shirt) {
			base = top_pattern(coord);
		} else if (distance(base,vec3(156.,139.,41.)/255.) < .01) {
			base = shirt_color;
		} else if (distance(base,vec3(162.,141.,40.)/255.) < .01 ||
				distance(base,vec3(153.,134.,40.)/255.) < .01 ||
				distance(base,vec3(144.,131.,49.)/255.) < .01) {
			base = shirt_color*.85;
		} else if (distance(base,vec3(149.,92.,54.)/255.) < .01) {
			base = pants_pattern(coord);
		} else if (distance(base,vec3(113.,68.,41.)/255.) < .01) {
			base = shoe_color;
			if (uniform_cut.z == 1 && abs(coord.y-.43+.22*(coord.z-1.))<.063) { base = ivory; }
			if (uniform_cut.z == 2 && coord.y > .53) { base = ivory; }
		} else if (uniform_cut.z > 0 && coord.y < .9) {
			if (distance(base,vec3(245.,208.,155.)/255.) < .01) { base = uniform_cut.z == 1 ? ivory : shoe_color*.54; }
		}
	} else if (blue_uniform && (seamless_shirt || distance(base,vec3(162.,141.,40.)/255.) < .01)) {
		base = seamless_shirt ? vec3(.266,.563,.777) : vec3(.205,.464,.698);
	}
	if (hair_ink.r > 0.) {
		base = hair_ink*base.r/.64;
	} else if (dark_hair) {
		base = vec3(.339,.212,.203)*base.r/.64;
	}
	vec3 pigment = base * (.9+.24*k+.108*fill) + .053*max(k,0.);
	pigment *= exp(-shade*vec3(.028,.142,.324));
	pigment += rim*vec3(.061,.032,.012);
	// The baked contact shadow of the open eyes must fade during blinks.
	float eye_mask = 1.-smoothstep(.12,.36,length(vec3(abs(coord.x),coord.yz)-vec3(.50,4.735,1.15)));
	float ao = float(use_baked)*baked.a*(1.-eye_mask*(1.-eyelid));
	if (close_crop && COLOR.g > .52) {
		// The old atlas contains a long fringe and sideburns. Shade the new
		// hairline instead, including the exposed skin above the ears.
		ao = 0.;
		float front = smoothstep(.18,.88,normalize(coord.xz+vec2(.0001)).y);
		float edge = 5.30+.67*front;
		if (!sculpted_hair && use_baked && coord.z > 0.) {
			ao = .18*smoothstep(edge-.24,edge,coord.y);
		}
	}
	// Replacement markings must not inherit the old sculpt's baked shadows.
	if (portrait && coord.z > .32 && COLOR.g > .52) {
		vec2 f = vec2(abs(coord.x),coord.y);
		if (eyes_kind > 0) { ao *= 1.-eye_mask; }
		if (eyebrow > 0) { ao *= smoothstep(.09,.25,abs(f.y-5.32)); }
		if (smile > 0) { ao *= smoothstep(.22,.46,length(f-vec2(0.,4.34))); }
	}
	// Preserve open surfaces and deepen local folds and contact shadows.
	float density = ao*(.63+.41*smoothstep(.14,.62,ao));
	pigment *= exp(-density*vec3(1.08,1.64,2.36));
	if (use_baked && paper && coord.x<0.) {
		vec2 offset = coord.xz-tip.xz;
		vec2 palm = offset + vec2(.47,.18);
		float occlusion = .43*exp(-dot(palm,palm)*7.)+.32*exp(-dot(offset,offset)*125.);
		pigment *= 1.-occlusion*(1.-.65*raise);
	}
	if (coord.y < 3.0 && COLOR.r > .78 && COLOR.g < .72) {
		float along = abs(coord.x)>1.61 && coord.y<2.52 ? coord.x : coord.y;
		pigment *= 1.0+.019*sin(along*86.+sin(coord.x*6.+coord.y*4.))+.009*cos(along*163.);
	}
	float face_aa = max(.003,.55*length(fwidth(coord.xy)));
	if (portrait && coord.z > .32 && COLOR.g > .52) {
		pigment = draw_face(pigment,coord.xy,face_aa);
	}
	if (sleeping > 0. && coord.z > .32 && COLOR.g > .52) {
		vec2 e = vec2(abs(coord.x)-eye_spacing,coord.y-4.705);
		float lid = length(vec2(max(abs(e.x)-.148,0.),e.y+.032-2.05*e.x*e.x))-.033;
		pigment = mix(pigment,vec3(.19,.09,.065),smoothstep(.5,1.,sleeping)*ink_mask(lid,face_aa));
	}
	float grain = fract(sin(dot(coord.xy*123.+coord.z,vec2(12.98,78.23)))*43758.54);
	pigment += (grain-.5)*.017;
	ALBEDO = silhouette ? vec3(0.) : pow(max(pigment,vec3(0.)),vec3(2.2));
}
