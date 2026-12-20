shader_type canvas_item;
render_mode unshaded;

uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear;
uniform float contrast_strength : hint_range(0.0, 1.0) = 0.65;
uniform float outline_strength : hint_range(0.0, 1.0) = 0.32;

float luma(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE * 1.25;
	vec3 c = texture(scene_color, uv).rgb;
	float l = luma(c);
	float edge = max(
		max(abs(luma(texture(scene_color, uv + vec2(px.x, 0.0)).rgb) - l),
			abs(luma(texture(scene_color, uv - vec2(px.x, 0.0)).rgb) - l)),
		max(abs(luma(texture(scene_color, uv + vec2(0.0, px.y)).rgb) - l),
			abs(luma(texture(scene_color, uv - vec2(0.0, px.y)).rgb) - l)));
	vec3 graded = mix(c, smoothstep(vec3(0.015), vec3(0.985), c), contrast_strength);
	float gray = luma(graded);
	float band = floor(gray * 12.0 + 0.5) / 12.0;
	graded += vec3((band - gray) * 0.22);
	graded = mix(vec3(gray), graded, 1.16);
	// Sombras azul-petróleo e luzes quentes lembram a pintura da cápsula.
	graded *= mix(vec3(0.90, 0.99, 1.06), vec3(1.035, 1.005, 0.96), smoothstep(0.12, 0.85, gray));
	graded = mix(graded, vec3(0.035, 0.075, 0.085), smoothstep(0.13, 0.42, edge) * outline_strength);
	COLOR = vec4(clamp(graded, vec3(0.0), vec3(1.0)), 1.0);
}
