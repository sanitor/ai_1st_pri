shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D surface_data : filter_linear, repeat_disable;
uniform float eyelid = 1.;
uniform bool silhouette = false;
uniform bool seamless_shirt = false;
varying vec4 cloth;

uniform mat4 arm_inverse;
uniform mat4 band_local;
varying float anchor;
varying float band_weight;
uniform bool use_baked = true;
uniform bool paper = false;
uniform float palm_open = 0.;
uniform vec3 tip;
uniform float raise = 0.;
varying vec3 coord;
void vertex() {
	coord = VERTEX;
	anchor = 0.;
	band_weight = 0.;
	cloth = vec4(0.);
	if (seamless_shirt) {
		cloth = textureLod(surface_data,UV,0.);
		anchor = 1.-smoothstep(.02,.625,coord.z)*smoothstep(.854,1.125,-coord.x)*smoothstep(2.76,2.94,coord.y)*(1.-smoothstep(3.61,3.78,coord.y));
		// The wrist section must follow the cuff across its full diameter.
		anchor *= 1.-smoothstep(.49,.72,coord.z)*smoothstep(.69,.85,-coord.x);
		band_weight = smoothstep(.54,.93,coord.z)*smoothstep(.72,.84,-coord.x);
		vec3 sleeve = mix(coord,(band_local*vec4(coord,1.)).xyz,band_weight);
		VERTEX = mix(sleeve, (arm_inverse*vec4(coord,1.)).xyz, anchor);
	}
}
void fragment() {
	vec4 baked = seamless_shirt ? cloth : texture(surface_data,UV);
	if (palm_open > 0.) {
		baked = mix(baked,texture(surface_data,UV2),palm_open);
	}
	vec3 normal = baked.rgb*2.-1.;
	if (seamless_shirt) {
		vec3 sleeve_normal = mix(normal,mat3(band_local)*normal,band_weight);
		normal = mix(sleeve_normal,mat3(arm_inverse)*normal,anchor);
	}
	vec3 n = normalize(mat3(VIEW_MATRIX * MODEL_MATRIX)*normal);
	float k = dot(n, normalize(vec3(-.38,.80,.53)));
	float fill = max(0.,dot(n,normalize(vec3(.86,.40,.23))));
	float rim = pow(1.-max(0.,n.z),3.);
	float shade = 1.-smoothstep(-.85,.62,k+.32*fill);
	vec3 pigment = COLOR.rgb * (.9+.24*k+.108*fill) + .053*max(k,0.);
	pigment *= exp(-shade*vec3(.028,.142,.324));
	pigment += rim*vec3(.061,.032,.012);
	// The baked contact shadow of the open eyes must fade during blinks.
	float eye_mask = 1.-smoothstep(.12,.36,length(vec3(abs(coord.x),coord.yz)-vec3(.50,4.735,1.15)));
	float ao = float(use_baked)*baked.a*(1.-eye_mask*(1.-eyelid));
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
	float grain = fract(sin(dot(coord.xy*123.+coord.z,vec2(12.98,78.23)))*43758.54);
	pigment += (grain-.5)*.017;
	ALBEDO = silhouette ? vec3(0.) : pow(max(pigment,vec3(0.)),vec3(2.2));
}
