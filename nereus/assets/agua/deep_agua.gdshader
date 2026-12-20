// DEEP - superficie da agua (Godot 4.3+, Forward+ ou Mobile)
// Ondas Gerstner no vertex + normais de detalhe animadas + refracao + absorcao por profundidade
// + espuma (costa e cristas) + visao de baixo (janela de Snell). Use num PlaneMesh bem subdividido.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D normal_a : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D normal_b : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D foam_tex : repeat_enable, filter_linear_mipmap;

// 6 ondas Gerstner em direções e comprimentos primos/irregulares (quebra qualquer padrão listrado).
uniform vec4 wave_a = vec4(0.92, 0.39, 0.14, 31.7);
uniform vec4 wave_b = vec4(-0.47, 0.88, 0.12, 19.3);
uniform vec4 wave_c = vec4(0.28, -0.96, 0.10, 12.7);
uniform vec4 wave_d = vec4(-0.85, -0.52, 0.08, 7.9);
uniform vec4 wave_e = vec4(0.66, 0.75, 0.06, 4.7);
uniform vec4 wave_f = vec4(-0.91, 0.41, 0.05, 2.9);
uniform float wave_height : hint_range(0.0, 2.5) = 1.45;
uniform float wave_speed : hint_range(0.0, 2.5) = 0.95;

uniform float normal_tile_a = 11.3;
uniform float normal_tile_b = 4.7;
uniform float detail_strength : hint_range(0.0, 1.5) = 0.72;
uniform float refraction : hint_range(0.0, 0.2) = 0.055;

uniform vec4 shallow_color : source_color = vec4(0.14, 0.64, 0.70, 1.0);
uniform vec4 deep_color : source_color = vec4(0.04, 0.28, 0.38, 1.0);
uniform float absorption : hint_range(0.02, 2.0) = 0.22;  // maior = escurece mais rapido com a profundidade

uniform vec4 foam_color : source_color = vec4(0.95, 0.98, 1.0, 1.0);
uniform float foam_tile = 5.5;
uniform float foam_shore = 1.65;                          // largura da espuma branca na cápsula e pedras (m)
uniform float crest_threshold = 0.42;                     // altura da crista que gera espuma (m)
uniform float foam_amount : hint_range(0.0, 1.0) = 0.92;

uniform vec4 underside_color : source_color = vec4(0.03, 0.13, 0.15, 1.0);
uniform float window_boost = 1.1;                         // brilho da "janela" vista de baixo
uniform float snell_cos = 0.66;                           // cos do angulo critico da agua (~48,6 graus)
uniform vec3 sun_dir = vec3(0.35, 0.72, -0.58);
uniform vec4 sun_glint_color : source_color = vec4(1.0, 0.97, 0.88, 1.0);
uniform float sun_glint_strength : hint_range(0.0, 4.0) = 1.85;
uniform vec3 capsule_center = vec3(-75.0, 0.0, 0.0);
uniform float capsule_cutout_radius = 4.45;

varying vec3 w_normal;
varying vec3 w_pos;
varying float v_crest;

vec3 gerstner(vec2 pos, vec4 w, float t, inout vec3 tangent, inout vec3 binormal) {
	float steep = w.z * wave_height;
	float k = TAU / w.w;
	float c = sqrt(9.8 / k) * wave_speed;
	vec2 d = normalize(w.xy);
	float f = k * (dot(d, pos) - c * t);
	float a = steep / k;
	float s = sin(f);
	float co = cos(f);
	tangent += vec3(-d.x * d.x * steep * s, d.x * steep * co, -d.x * d.y * steep * s);
	binormal += vec3(-d.x * d.y * steep * s, d.y * steep * co, -d.y * d.y * steep * s);
	return vec3(d.x * a * co, a * s, d.y * a * co);
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Distorção orgânica suave da posição para quebrar linhas retas nas ondas.
	vec2 warp = vec2(
		sin(wp.z * 0.055 + TIME * 0.18) * 2.2 + cos(wp.x * 0.037 - TIME * 0.13) * 1.4,
		cos(wp.x * 0.061 + TIME * 0.16) * 2.2 + sin(wp.z * 0.043 + TIME * 0.11) * 1.4
	);
	vec2 p_irr = wp.xz + warp;
	vec3 tangent = vec3(1.0, 0.0, 0.0);
	vec3 binormal = vec3(0.0, 0.0, 1.0);
	vec3 disp = vec3(0.0);
	disp += gerstner(p_irr, wave_a, TIME, tangent, binormal);
	disp += gerstner(p_irr, wave_b, TIME, tangent, binormal);
	disp += gerstner(p_irr, wave_c, TIME, tangent, binormal);
	disp += gerstner(p_irr, wave_d, TIME, tangent, binormal);
	disp += gerstner(p_irr, wave_e, TIME, tangent, binormal);
	disp += gerstner(p_irr, wave_f, TIME, tangent, binormal);
	VERTEX += disp;
	vec3 n = normalize(cross(binormal, tangent));
	NORMAL = n;
	w_normal = normalize((MODEL_MATRIX * vec4(n, 0.0)).xyz);
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_crest = disp.y;
}

void fragment() {
	// Zona seca da cápsula: recorta a superfície da água dentro do casco (zero água na cabine!).
	if (capsule_cutout_radius > 0.1 && length(w_pos.xz - capsule_center.xz) < capsule_cutout_radius) {
		discard;
	}

	// 3 camadas de detalhe em escalas e ângulos cruzados (mar agitado e irregular).
	vec2 uva = w_pos.xz / normal_tile_a + TIME * vec2(0.024, 0.015);
	vec2 rot_xz = vec2(w_pos.x * 0.76 - w_pos.z * 0.65, w_pos.x * 0.65 + w_pos.z * 0.76);
	vec2 uvb = rot_xz / normal_tile_b + TIME * vec2(-0.028, 0.034);
	vec2 uvc = w_pos.xz / 2.15 + TIME * vec2(0.042, -0.037);
	vec2 da = texture(normal_a, uva).xy * 2.0 - 1.0;
	vec2 db = texture(normal_b, uvb).xy * 2.0 - 1.0;
	vec2 dc = texture(normal_b, uvc).xy * 2.0 - 1.0;
	vec2 dn = (da * 0.50 + db * 0.35 + dc * 0.25) * detail_strength;

	vec3 Nw = normalize(normalize(w_normal) + vec3(dn.x, 0.0, dn.y));
	bool top = FRONT_FACING;
	if (!top) {
		Nw = -Nw;
	}
	vec3 Nv = normalize((VIEW_MATRIX * vec4(Nw, 0.0)).xyz);
	vec3 V = normalize(VIEW);
	float ndv = clamp(dot(Nv, V), 0.0, 1.0);

	// profundidade da agua atras da superficie
	float depth_raw = texture(depth_tex, SCREEN_UV).r;
	vec4 vw = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth_raw, 1.0);
	vw.xyz /= vw.w;
	float diff = max(-vw.z + VERTEX.z, 0.0);

	if (top) {
		float ab = 1.0 - exp(-diff * absorption);
		// Cor chapada estilizada azul-turquesa (cartoon) com leve transparência no raso.
		vec3 flat_col = mix(shallow_color.rgb, deep_color.rgb, smoothstep(0.08, 0.85, ab));
		float fresnel = pow(1.0 - ndv, 3.0);
		vec3 water_col = mix(flat_col, flat_col * 1.18 + vec3(0.06, 0.14, 0.18), fresnel * 0.45);
		vec3 refr = water_col * mix(0.82, 1.0, ab);

		float fn = texture(foam_tex, w_pos.xz / foam_tile + TIME * vec2(0.022, -0.014)).r;
		float shore = 1.0 - smoothstep(0.0, foam_shore, diff);
		// Anel de espuma branca cartoon bem definido ao redor da cápsula e das pedras!
		float shore_ring = smoothstep(0.20, 0.42, shore * 0.95 + fn * 0.32);
		float crest = smoothstep(crest_threshold, crest_threshold + 0.22, v_crest) * smoothstep(0.48, 0.72, fn);
		float foam = clamp(shore_ring + crest * 0.75, 0.0, 1.0) * foam_amount;

		// Caminho de luz especular forte do sol (ou da lua à noite) dançando nas ondas!
		vec3 L = normalize(sun_dir);
		vec3 Vw = normalize(CAMERA_POSITION_WORLD - w_pos);
		vec3 H = normalize(L + Vw);
		float ndh = max(dot(Nw, H), 0.0);
		float sparkle_tight = pow(ndh, 220.0) * 3.4;
		float sparkle_wide = pow(ndh, 36.0) * 0.65;
		vec3 sun_path = sun_glint_color.rgb * (sparkle_tight + sparkle_wide) * sun_glint_strength * (1.0 - foam * 0.85);

		// Faixas finas de luz quebram o reflexo nas ondulações.
		float ripple_line = sin(w_pos.x * 2.4 + w_pos.z * 1.3 + TIME * 1.1 + dn.x * 5.0);
		float glimmer = smoothstep(0.91, 1.0, ripple_line) * smoothstep(0.25, 0.8, fresnel);
		ALBEDO = mix(water_col * 0.42, foam_color.rgb, foam);
		EMISSION = mix(refr * 0.88, foam_color.rgb * 0.45, foam) + sun_path
			+ vec3(0.10, 0.30, 0.27) * glimmer * (1.0 - foam) * 0.16;
		ROUGHNESS = mix(0.06, 0.82, foam);
		SPECULAR = mix(0.85, 0.1, foam);
	} else {
		// Visto de baixo: janela de Snell viva com ondas em movimento, luz do céu e borda espelhada escura.
		float wave_ripple = clamp(0.5 + 0.5 * (dn.x * 1.8 + dn.y * 1.8) + v_crest * 0.45, 0.0, 1.0);
		float window = smoothstep(snell_cos - 0.14, snell_cos + 0.08, ndv + (wave_ripple - 0.5) * 0.14);
		vec3 sky_lit = vec3(0.30, 0.58, 0.63) * (0.85 + 0.35 * wave_ripple);
		vec3 dark_mirror = underside_color.rgb * (0.75 + 0.55 * wave_ripple);
		vec3 col = mix(dark_mirror, sky_lit * window_boost, window);
		ALBEDO = vec3(0.0);
		EMISSION = col;
		ROUGHNESS = 0.08;
		SPECULAR = 0.35;
	}
	METALLIC = 0.0;
	ALPHA = top ? mix(0.68, 0.94, pow(1.0 - ndv, 2.0)) : 0.88;
	NORMAL = Nv;
}
