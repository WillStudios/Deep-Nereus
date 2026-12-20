shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;
// Superfície da água em Y=0 — visual natural dessaturado, sem neon.
// Visível de cima (reflexo Fresnel) e de baixo (janela de Snell).

uniform vec3 shallow_color : source_color = vec3(0.18, 0.30, 0.28);
uniform vec3 deep_color : source_color = vec3(0.03, 0.07, 0.09);
uniform vec3 sky_tint : source_color = vec3(0.46, 0.56, 0.58);
uniform float wave_height = 0.16;
uniform float wave_speed = 0.65;
uniform float underwater : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world;

float wave_h(vec2 p, float t) {
	float h = 0.0;
	h += sin(dot(p, normalize(vec2(0.85, 0.52))) * 0.22 + t * 0.85) * 0.55;
	h += sin(dot(p, normalize(vec2(-0.42, 0.90))) * 0.38 + t * 1.15) * 0.30;
	h += sin(dot(p, normalize(vec2(0.30, -0.95))) * 0.72 + t * 1.45) * 0.15;
	return h * wave_height;
}

vec3 wave_normal(vec2 p, float t) {
	float e = 0.18;
	float h0 = wave_h(p, t);
	float hx = wave_h(p + vec2(e, 0.0), t);
	float hz = wave_h(p + vec2(0.0, e), t);
	vec3 n = normalize(vec3(h0 - hx, e, h0 - hz));
	// Micro-ondulação fina para quebrar o brilho suave da luz de cima.
	float r1 = cos(p.x * 2.1 + p.y * 1.7 + t * 1.8) * 0.035;
	float r2 = sin(p.x * 1.4 - p.y * 2.6 + t * 2.2) * 0.030;
	return normalize(n + vec3(r1, 0.0, r2));
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = wave_h(v_world.xz, TIME * wave_speed);
	VERTEX.y += h;
	v_world.y += h;
}

void fragment() {
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec3 n = wave_normal(v_world.xz, TIME * wave_speed);
	if (!FRONT_FACING) {
		n = -n;
	}
	NORMAL = (VIEW_MATRIX * vec4(n, 0.0)).xyz;

	vec3 view_dir = normalize(eye - v_world);
	float cosv = abs(dot(n, view_dir));
	float fresnel = clamp(0.04 + 0.96 * pow(1.0 - cosv, 4.5), 0.0, 1.0);

	if (underwater > 0.5 || !FRONT_FACING) {
		// Visto de baixo: janela translúcida para a luz de cima, escurecendo nos ângulos rasos.
		float janela = smoothstep(0.35, 0.78, cosv);
		ALBEDO = mix(deep_color * 1.4, sky_tint * 0.78, janela);
		ALPHA = mix(0.86, 0.42, janela);
		ROUGHNESS = 0.16;
		SPECULAR = 0.35;
	} else {
		// Visto de cima: verde-acinzentado natural com reflexo suave do céu.
		ALBEDO = mix(shallow_color, sky_tint, fresnel * 0.65);
		ALPHA = mix(0.68, 0.92, fresnel);
		ROUGHNESS = 0.14;
		SPECULAR = 0.45;
	}
}
