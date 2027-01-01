shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 tint;
uniform float metal;
uniform float finish;
uniform float glow;
uniform float alarm;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
uniform sampler2D occlusion : repeat_disable, filter_linear_mipmap;
uniform int kind;
varying vec3 world_p;
varying vec3 world_n;

void vertex() {
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 n = normalize(world_n);
	vec3 w = pow(abs(n),vec3(5.0));
	w /= max(dot(w,vec3(1.)), 0.0001);
	vec3 q = world_p * 0.38;
	float coarse = texture(patina,q.xz).r*w.y + texture(patina,q.xy).r*w.z + texture(patina,q.yz).r*w.x;
	vec2 uv = vec2(q.x + q.y*.71,q.z + q.y*.86);
	vec3 detail = texture(patina,uv*7.71).rgb - vec3(.5);
	float fine = texture(patina,uv*32.).r-.5;
	float cloud = coarse - .5;
	bool floor_panel = kind == 15 || kind == 16;
	float grain = (floor_panel || kind==10 || kind==28) ? .50 : .34;
	vec3 albedo = tint*(1.0+grain*(.42*cloud+.29*detail.r+.24*fine));
	float rough = finish+grain*(.28*cloud+.18*detail.r+.12*fine);
	if (floor_panel) {
		float spill = smoothstep(.2,.8,coarse+.22*detail.r);
		rough = mix(.425+.13*spill, .212+.055*spill, alarm);
		albedo *= 1.-alarm*(.16-.07*spill);
	}
	if (kind==3 || kind==6 || kind==7 || kind==11 || kind==12 || kind==13) {
		float seam = smoothstep(.02,.36,length(fwidth(n))) * smoothstep(.06,.42,detail.r+.3*fine);
		albedo = mix(albedo,vec3(.48,.43,.33),seam*.34);
	}
	NORMAL = normalize(NORMAL + (mat3(VIEW_MATRIX)*((detail.gbr+vec3(fine*.31))*grain*.054)));
	SPECULAR = (kind==1 || kind==18 || kind==9) ? .135 : .32;
	if (world_p.y<.03 && n.y>.93 && world_p.x>-44. && world_p.x<40. && abs(world_p.z)<16.){
		float bounce = texture(occlusion,(world_p.xz+vec2(44.,16.))/vec2(84.,32.)).r;
		albedo *= mix(.18,1.,bounce);
	}
	METALLIC = metal;
	ROUGHNESS = clamp(rough,.065,.97);
	ALBEDO = albedo;
	EMISSION = tint*glow;
	if (kind==20) { EMISSION = mix(tint*glow, vec3(.085,.17,.33),alarm); }
	if (kind==21) { EMISSION = mix(tint*glow,vec3(6.,.27,.065),alarm); }
	if (kind==19) { EMISSION = mix(tint*glow*.52,vec3(.044,1.,.79),alarm); }
}
