shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

void fragment() {
	float vertical = smoothstep(0.0, 0.22, UV.y) * (1.0 - smoothstep(0.72, 1.0, UV.y));
	float facing = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.0);
	float drift = 0.78 + 0.22 * sin(UV.y * 13.0 + TIME * 0.65);
	ALBEDO = vec3(0.18, 0.70, 0.62);
	ALPHA = vertical * facing * drift * 0.065;
}
