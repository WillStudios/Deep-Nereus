shader_type canvas_item;
// Vinheta suave DREDGE + grão de filme leve + pulso de oxigênio acabando.

uniform float low_oxygen : hint_range(0.0, 1.0) = 0.0;
uniform float underwater : hint_range(0.0, 1.0) = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - vec2(0.5);
	float dist = length(d * vec2(1.15, 1.0));

	// Vinheta cinematográfica suave (mais presente debaixo d'água).
	float vig = smoothstep(0.42, 0.92, dist) * mix(0.28, 0.42, underwater);

	// Pulso de alerta quando oxigênio está acabando (< 25s).
	float pulse = 0.55 + 0.45 * sin(TIME * 4.5);
	float oxy_vig = smoothstep(0.26, 0.85, dist) * low_oxygen * (0.45 + 0.35 * pulse);

	// Grão de filme muito leve.
	float grain = (hash12(FRAGCOORD.xy + vec2(fract(TIME) * 173.0)) - 0.5) * 0.032;

	vec3 col = mix(vec3(0.01, 0.02, 0.03), vec3(0.45, 0.06, 0.05), clamp(low_oxygen * 1.2, 0.0, 1.0));
	float alpha = clamp(vig + oxy_vig + abs(grain) * 0.5, 0.0, 0.82);
	COLOR = vec4(col + vec3(grain), alpha);
}
