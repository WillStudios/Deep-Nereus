shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Flora estilizada: laminárias, relva luminosa, tubos abissais e cristais.
// UV.y = 0 na base e 1 na ponta. COLOR do MultiMesh = tinta da instância.
uniform float sway : hint_range(0.0, 2.0) = 0.5;
uniform float sway_speed = 0.8;
uniform float height_ref = 1.0;
uniform vec3 glow_color : source_color = vec3(0.2, 0.9, 0.7);
uniform float glow_base : hint_range(0.0, 3.0) = 0.15;
uniform float glow_tip : hint_range(0.0, 4.0) = 0.8;
uniform float wave_speed = 0.9;
uniform float wave_scale = 0.08;
uniform float roughness_v : hint_range(0.0, 1.0) = 0.45;
uniform float translucency : hint_range(0.0, 1.0) = 0.0;
varying vec4 tint;
varying vec3 world_p;

void vertex() {
	tint = COLOR;
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	world_p = wp;
	float h = clamp(UV.y, 0.0, 1.0);
	float bend = h * h;
	// Correnteza coerente: uma onda lenta atravessa o campo inteiro.
	float flow = sin(TIME * sway_speed + wp.x * 0.11 + wp.z * 0.07);
	float flutter = sin(TIME * sway_speed * 2.3 + wp.x * 0.7 + VERTEX.y * 1.4) * 0.25;
	VERTEX.x += (flow + flutter) * bend * sway * 0.35 * height_ref;
	VERTEX.z += cos(TIME * sway_speed * 0.7 + wp.z * 0.13) * bend * sway * 0.18 * height_ref;
}

void fragment() {
	float h = clamp(UV.y, 0.0, 1.0);
	float edge = smoothstep(0.30, 0.5, abs(UV.x - 0.5));
	float vein = 1.0 - smoothstep(0.02, 0.12, abs(UV.x - 0.5));
	// Pulso de luz que viaja pelo campo (bioluminescência em onda).
	float pulse = 0.55 + 0.45 * sin(TIME * wave_speed - (world_p.x + world_p.z) * wave_scale * 6.0);
	vec3 base = tint.rgb * mix(0.50, 1.15, h);
	ALBEDO = base + glow_color * vein * 0.05;
	ROUGHNESS = roughness_v;
	EMISSION = glow_color * tint.rgb * (glow_base + glow_tip * h * h * pulse + vein * 0.15 + edge * 0.1);
	BACKLIGHT = vec3(translucency) * tint.rgb;
}
