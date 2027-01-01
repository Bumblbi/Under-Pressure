shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, fog_disabled;

uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D turbulence : repeat_enable, filter_linear_mipmap;
uniform vec3 extent;
uniform vec3 center;
uniform float pressure;
uniform float speed;
uniform float seed;

float cloud(vec3 p){
	float a = textureLod(turbulence, p.xy*.18+p.z*.075,1.).r;
	float b = textureLod(turbulence, p.zy*.26+p.x*.095+a*.19,1.).r;
	float c = textureLod(turbulence, p.xy*.54+p.z*.26+b*.21,1.).r;
	return smoothstep(.34,.69,a*.41+b*.36+c*.23);
}

void fragment(){
	vec3 dir=normalize(VERTEX);
	vec3 ray=mat3(INV_VIEW_MATRIX)*dir;
	vec3 origin=CAMERA_POSITION_WORLD-center;
	vec3 near_t=(-extent*.5-origin)/ray;
	vec3 far_t=(extent*.5-origin)/ray;
	vec3 enter=min(near_t,far_t);
	float begin=max(0.,max(enter.x,max(enter.y,enter.z)));
	float z=textureLod(scene_depth,SCREEN_UV,0.).x;
	vec4 solid=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,z,1.);
	float end=min(length(VERTEX),length(solid.xyz/solid.w));
	float step_len=(end-begin)/32.;
	if(step_len<=0.)discard;
	float t=TIME*speed;
	float scatter=0.;
	float dither=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
	for(int i=0;i<32;i++){
		vec3 rel=origin+ray*(begin+(float(i)+dither)*step_len);
		float edge=1.-smoothstep(.15,.98,length(2.*rel/extent));
		vec3 p=rel+center+vec3(seed+.19*sin(t+rel.y*2.),-t,seed*.78);
		float f=cloud(p);
		scatter+=f*f*edge;
	}
	ALBEDO=mix(vec3(.41,.5,.75),vec3(.69,.51,.55),smoothstep(2.4,6.6,center.y));
	ALPHA=1.-exp(-scatter*pressure*step_len);
}
