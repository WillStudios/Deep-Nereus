shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - world_pos);
	float wave = sin(world_pos.x * 0.19 + world_pos.z * 0.13 + TIME * 0.6)
		* sin(world_pos.z * 0.24 - TIME * 0.43);
	float grazing = pow(1.0 - abs(view_dir.y), 3.0);
	vec3 sea = mix(vec3(0.025, 0.15, 0.20), vec3(0.22, 0.39, 0.43), grazing);
	sea += vec3(0.025, 0.045, 0.045) * wave * (1.0 - grazing);
	ALBEDO = sea;
}
