shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Keep the station's old painted walls independent of the new prop finishes.
uniform vec3 tint;
uniform float metal;
uniform float finish;
uniform float glow;
uniform float alarm;
uniform sampler2D lettering : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D coating : repeat_enable, filter_linear_mipmap_anisotropic;
uniform int kind;
uniform vec3 paints[15];
uniform vec3 properties[15];
// Component identifiers ride in the otherwise unused second hardware UV channel.
uniform vec4 pivot[40];
uniform vec4 state[40];
uniform sampler2D readouts : source_color, repeat_disable, filter_linear;
uniform bool live_crt = false;
varying vec3 p;
varying flat vec3 indicators;

void vertex() {
	indicators = vec3(0.);
	if (kind == 75 && UV.y > 0.5) {
		int id = clamp(int(round(UV.y)), 0, 39);
		vec4 a = pivot[id];
		vec4 s = state[id];
		indicators = s.yzw;
		if (a.w == 1.) {
			VERTEX.y += s.x;
		} else if (a.w >= 2.) {
			float c = cos(s.x);
			float b = sin(s.x);
			mat2 turn = mat2(vec2(c,b),vec2(-b,c));
			if (a.w == 2.) {
				VERTEX.yz = a.yz + turn * (VERTEX.yz-a.yz);
				NORMAL.yz = turn * NORMAL.yz;
			} else {
				VERTEX.xy = a.xy + turn * (VERTEX.xy-a.xy);
				NORMAL.xy = turn * NORMAL.xy;
			}
		}
	}
	p = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec3 base = tint;
	float r = finish;
	vec3 light = tint * glow;
	float metalness = metal;
	int finish_id = kind;
	if (kind == 75) {
		int slot = clamp(int(round(UV.x)),0,14);
		finish_id = slot + 60;
		base = paints[slot];
		r = properties[slot].x;
		metalness = properties[slot].y;
		light = base * properties[slot].z;
	}
	if (kind >= 84 && kind != 90) {
		base = texture(lettering,UV).rgb;
		light = base * glow * mix(1.,.82,alarm);
		if (kind==86) {
			vec3 grain = texture(coating,vec2(p.x + .68*p.z, p.y - .76*p.z)*.92).rgb;
			base *= 1. + (grain.r-.5)*.084;
			r += (grain.g-.5)*.1 + grain.b*.19;
			NORMAL = normalize(NORMAL + (mat3(VIEW_MATRIX)*vec3(grain.rg-.5,grain.r-.5))*.034);
			CLEARCOAT = .235;
			CLEARCOAT_ROUGHNESS = .33;
		}
	} else if (kind >= 82) {
		base = texture(lettering,UV).rgb;
		vec3 grain = texture(coating,vec2(p.x+.42*p.y, p.z-.8*p.y)*1.5).rgb;
		if (kind == 82 || kind == 90) {
			float paper = step(.344,base.r) * step(.306,base.g) * step(.16,base.b);
			float ink = step(.193,base.r) * (1.-step(.095,base.g));
			float py = UV.y * (kind==90 ? 4096. : 2048.);
			float stripe = fract((py-8.)/544.);
			float print_zone = step(.33,stripe) * step(stripe,.64) * step(py,3264.);
			float label = max(paper,ink)*print_zone;
			r += (grain.r-.5)*.11 + grain.b*.2 + label*.225;
			CLEARCOAT = .235 * (1.-label);
			CLEARCOAT_ROUGHNESS = .33;
			NORMAL = normalize(NORMAL + (mat3(VIEW_MATRIX)*vec3(grain.rg-.5,0.))*.019);
		} else {
			r += (grain.g-.5)*.19;
			NORMAL = normalize(NORMAL + (mat3(VIEW_MATRIX)*vec3(0.,grain.rg-.5))*.035);
		}
	} else if (kind >= 80) {
		base = texture(lettering,UV).rgb;
		light = base * glow * mix(1.0,0.82,alarm);
	} else if (finish_id != 69 && finish_id != 70) {
		// 0.9 m repeat in world space. Keep the tool marks on metal,
		// the baked enamel slightly pebbled and the grip comparatively smooth.
		vec2 uv = vec2(p.x + .68*p.z, p.y - .76*p.z) / .90;
		vec3 grain = texture(coating,uv).rgb;
		vec2 grain2 = texture(coating,uv.yx*1.41).rg;
		float pits = grain.r - .5;
		float brush = grain.g - .5;
		float cut = grain.b;
		if (finish_id==64 || finish_id==65) {
			r += brush*.29 + cut*.22;
			base *= 1. + brush*.12;
		} else if (finish_id==62 || finish_id==67) {
			r += pits*.12;
		} else if (finish_id==61 || finish_id==72) {
			r += pits*.037;
			CLEARCOAT = .32;
			CLEARCOAT_ROUGHNESS = .25;
		} else {
			float wear = (finish_id==60 || finish_id==68) ? cut : cut*.28;
			base = mix(base,vec3(.30,.26,.18),wear*.39);
			r += pits*.13 + wear*.24;
			NORMAL = normalize(NORMAL + (mat3(VIEW_MATRIX)*vec3(pits,grain2.r-.5,brush))*.030);
			CLEARCOAT = .16;
			CLEARCOAT_ROUGHNESS = .35;
		}
	}
	if (kind == 85 && live_crt) {
		vec2 uv = UV * vec2(4096.,2048.) - vec2(10.,510.);
		int slot = int(floor(uv.x/570.));
		int page = slot == 3 ? 2 : (slot == 5 ? 3 : slot);
		if (slot == 0 || slot == 1 || slot == 3 || slot == 5) {
			vec2 local = (uv - vec2(float(slot)*570.,0.)) / vec2(550.,316.);
			vec3 crt = texture(readouts,(local + vec2(float(page%2),float(page/2)))*.5).rgb;
			base = crt*.18;
			light = crt*1.28;
		}
	}
	if (indicators.z != 0.) {
		base = vec3(.022,.067,.061);
		light = vec3(.18,1.,.72)*max(0., indicators.z)*1.6;
	}
	light += vec3(.84,.80,.62)*indicators.x + vec3(1.,.48,.06)*indicators.y;
	ALBEDO = base;
	METALLIC = metalness;
	ROUGHNESS = clamp(r,.08,.92);
	EMISSION = light;
}
