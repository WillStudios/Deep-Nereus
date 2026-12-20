shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
varying vec4 tint;

void vertex() {
	float bend = UV.y * UV.y;
	float phase = MODEL_MATRIX[3].x * 0.19 + MODEL_MATRIX[3].z * 0.12;
	VERTEX.x += sin(TIME * 0.85 + phase + VERTEX.y * 0.7) * bend * 0.22;
	VERTEX.z += cos(TIME * 0.63 + phase) * bend * 0.12;
	tint = COLOR;
}

void fragment() {
	float vein = 1.0 - smoothstep(0.02, 0.13, abs(UV.x - 0.5));
	float edge = smoothstep(0.36, 0.5, abs(UV.x - 0.5));
	float pulse = 0.8 + 0.2 * sin(TIME * 1.4 + UV.y * 6.0);
	ALBEDO = tint.rgb * mix(0.58, 1.15, UV.y) + vec3(0.08, 0.16, 0.10) * vein;
	ROUGHNESS = 0.38;
	EMISSION = tint.rgb * (0.10 + vein * 0.55 + edge * 0.30) * UV.y * pulse;
}
