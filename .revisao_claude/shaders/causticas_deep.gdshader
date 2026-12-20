shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;

uniform vec4 tint : source_color = vec4(0.20, 0.82, 0.75, 1.0);
uniform float strength = 0.16;
varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 p = world_pos.xz * 1.65 + world_pos.y * vec2(0.43, 0.27);
	float t = TIME * 0.65;
	float a = sin(p.x + sin(p.y * 1.31 + t) + t * 0.74);
	float b = sin(p.y * 1.17 + sin(p.x * 0.91 - t * 0.83) - t * 0.6);
	float ridge = pow(clamp(1.0 - abs(a + b) * 0.8, 0.0, 1.0), 12.0);
	float down = 1.0 - smoothstep(-1.5, 0.0, world_pos.y);
	float depth = mix(0.18, 1.0, smoothstep(-70.0, -8.0, world_pos.y));
	float facing = 0.25 + 0.75 * max(world_normal.y, 0.0);
	ALBEDO = tint.rgb * ridge;
	ALPHA = strength * down * depth * facing * ridge;
}
