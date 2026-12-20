shader_type canvas_item;
// Vinheta suave DREDGE + grão de filme leve + pulso de oxigênio acabando.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float low_oxygen : hint_range(0.0, 1.0) = 0.0;
uniform float blink : hint_range(0.0, 1.0) = 0.0;
uniform float cold : hint_range(0.0, 1.0) = 0.0;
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
	// Frio: bordas azuladas com geada nos cantos.
	float frost = smoothstep(0.30, 0.80, dist) * cold;
	float crystals = (hash12(floor(FRAGCOORD.xy / 3.0)) > 0.55 ? 1.0 : 0.35) * frost;
	col = mix(col, vec3(0.30, 0.55, 0.85), clamp(frost * 0.75, 0.0, 1.0));
	alpha = clamp(alpha + frost * 0.55 + crystals * 0.12, 0.0, 0.88);
	// Oxigênio < 10%: a visão pisca (olhos fechando) em ritmo crescente.
	float lid = smoothstep(0.55, 1.0, sin(TIME * (3.0 + blink * 5.0))) * blink;
	col = mix(col, vec3(0.0), lid);
	alpha = mix(alpha, 1.0, lid * 0.92);
	// Aberração cromática nas bordas + leve ondulação de refração debaixo d'água.
	vec2 suv = SCREEN_UV;
	suv += vec2(sin(suv.y * 38.0 + TIME * 1.7), cos(suv.x * 31.0 + TIME * 1.3)) * 0.0006 * underwater;
	vec2 ca = (SCREEN_UV - 0.5) * (0.0022 + 0.0030 * underwater + 0.004 * cold + 0.005 * low_oxygen);
	vec3 scene = vec3(texture(screen_tex, suv + ca).r, texture(screen_tex, suv).g, texture(screen_tex, suv - ca).b);
	COLOR = vec4(mix(scene, col + vec3(grain), alpha), 1.0);
}
