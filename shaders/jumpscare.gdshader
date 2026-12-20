shader_type canvas_item;
// Rosto procedural do monstro: olhos brilhantes + mandíbulas serrilhadas que se abrem, com glitch.
uniform float t : hint_range(0.0, 1.0) = 0.0;
uniform vec3 eye_color : source_color = vec3(1.0, 0.25, 0.15);
uniform float aspect = 1.78;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV;
	// Glitch horizontal em faixas
	float band = floor(uv.y * 38.0);
	float g = step(0.86, hash(vec2(band, floor(TIME * 24.0)))) * (hash(vec2(band, 3.0)) - 0.5) * 0.12 * (0.4 + t);
	uv.x += g;
	// Zoom agressivo e tremor
	float zoom = mix(0.6, 1.25, pow(t, 0.6));
	vec2 shake = (vec2(hash(vec2(TIME * 31.0, 1.0)), hash(vec2(TIME * 29.0, 7.0))) - 0.5) * 0.03 * t;
	vec2 p = (uv - 0.5 + shake) / zoom;
	p.x *= aspect;
	p *= 1.8;
	p.y = -p.y;

	vec3 col = vec3(0.0);
	// Cabeça: massa escura com gradiente vermelho no fundo da garganta
	float head = smoothstep(1.25, 0.55, length(p * vec2(0.8, 1.0)));
	col += vec3(0.02, 0.0, 0.0) * head;

	// Mandíbulas: abertura cresce com t
	float gap = mix(0.02, 0.42, smoothstep(0.05, 0.6, t));
	float mouth_w = 0.95;
	float inside_x = step(abs(p.x), mouth_w);
	float curve = 0.10 * (p.x * p.x);
	float upper_edge = gap - curve;      // borda inferior do maxilar de cima
	float lower_edge = -gap + curve;     // borda superior do maxilar de baixo
	float throat = inside_x * step(lower_edge, p.y) * step(p.y, upper_edge);
	vec3 throat_col = mix(vec3(0.55, 0.0, 0.02), vec3(0.03, 0.0, 0.0), clamp(length(p - vec2(0.0, 0.0)) * 1.3, 0.0, 1.0));
	col = mix(col, throat_col, throat);

	// Dentes serrilhados (duas fileiras, tamanhos irregulares)
	float n_teeth = 15.0;
	float tx = (p.x + mouth_w) / (2.0 * mouth_w) * n_teeth;
	float id = floor(tx);
	float tooth = abs(fract(tx) - 0.5) * 2.0;
	float len = 0.16 + 0.14 * hash(vec2(id, 4.0));
	float up_tip = upper_edge - (1.0 - tooth) * len;
	float lo_tip = lower_edge + (1.0 - tooth) * (len * 0.9);
	float up_tooth = inside_x * step(up_tip, p.y) * step(p.y, upper_edge + 0.02);
	float lo_tooth = inside_x * step(lower_edge - 0.02, p.y) * step(p.y, lo_tip);
	vec3 tooth_col = mix(vec3(0.55, 0.50, 0.36), vec3(0.95, 0.92, 0.80), hash(vec2(id, 9.0)));
	col = mix(col, tooth_col, clamp(up_tooth + lo_tooth, 0.0, 1.0));

	// Olhos
	for (int i = 0; i < 2; i++) {
		float sx = i == 0 ? -1.0 : 1.0;
		vec2 e = p - vec2(sx * 0.46, 0.50 + gap * 0.30);
		e.y *= 1.8;
		float d = length(e);
		float core = smoothstep(0.16, 0.05, d);
		float halo = smoothstep(0.55, 0.0, d) * 0.55;
		float pupil = smoothstep(0.03, 0.0, abs(e.x) - 0.012) * step(abs(e.y), 0.14);
		col += eye_color * (halo + core * 2.2);
		col = mix(col, vec3(0.0), pupil * core);
	}

	// Flash branco/vermelho no impacto inicial e estática
	float flash = smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.05, 0.16, t));
	col += vec3(1.0, 0.85, 0.8) * flash * 0.9;
	float stat = (hash(FRAGCOORD.xy + floor(TIME * 60.0)) - 0.5) * 0.25 * (0.3 + t);
	col += stat;
	// Vinheta vermelha pulsante
	float v = smoothstep(0.35, 0.95, length(SCREEN_UV - 0.5));
	col = mix(col, vec3(0.5, 0.0, 0.0), v * 0.55);
	float alpha = smoothstep(0.0, 0.03, t);
	COLOR = vec4(col, alpha);
}
