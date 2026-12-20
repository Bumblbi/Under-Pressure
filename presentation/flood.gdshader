shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;

uniform float level = 0.0;
uniform float adjacent = 0.0;
uniform bool stream = false;
varying vec3 world;

void vertex() {
	if (stream) {
		// Parabolic path between flange and impact.
		float t = clamp(0.5 - VERTEX.y / 5.46, 0.0, 1.0);
		VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(0.0, 2.8 * t * (1.0 - t), 0.0);
	}
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz + vec2(world.y, world.y * 1.4);
	float waves = sin(6.0 * p.y + TIME * 1.9 + sin(p.x * 4.3 + TIME))
		+ sin(9.3 * p.x - TIME * 1.6 + sin(p.y * 5.2));
	float crest = smoothstep(1.65, 2.0, waves);
	float foam = 1.0 - smoothstep(0.01, 0.1, abs(length(world.xz - vec2(-3.3, -0.5)) - mod(TIME, 1.0)));
	ALBEDO = mix(vec3(0.025, 0.39, 0.57), vec3(0.47, 0.96, 0.98), 0.15 + waves * 0.06 + crest * 0.58 + foam * 0.1);
	// Sub-millimetre water coincides with floor depth at grazing angles.
	float wet = smoothstep(0.001, 0.018, level);
	float deep = smoothstep(0.0, 0.22, level);
	ALBEDO *= mix(vec3(1.0, 1.16, 1.1), vec3(0.46, 0.72, 0.92), deep);
	ALPHA = wet * (0.27 + 0.39 * deep + 0.18 * crest);
	if (!stream) {
		// The shared wall is visible only between the two free surfaces.
		float edge = 1.0 - smoothstep(0.0, 0.09, abs(world.z));
		float drop = smoothstep(0.004, 0.08, level - adjacent);
		float face = 1.0 - abs((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
		if (face > 0.5 && abs(world.z) < 0.001 && world.y < adjacent) {
			discard;
		}
		float lip = smoothstep(level - 0.025, level, world.y);
		ALBEDO = mix(ALBEDO, vec3(0.52, 0.92, 0.98), edge * drop * lip * 0.75);
		ALPHA = min(0.9, ALPHA + wet * edge * drop * 0.25);
	}
	if (stream) {
		float rush = sin(world.y * 16.0 + TIME * 24.0 + 1.7 * sin(p.x * 23.0));
		ALBEDO = vec3(0.25, 0.79, 0.96) + 0.13 * rush;
		ALPHA = 0.86;
	}
}
