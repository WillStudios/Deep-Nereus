// DEEP - material do terreno (Godot 4.x, renderer Forward+ ou Mobile)
// 4 camadas (areia, rocha, lodo, alga) misturadas por um splatmap pintado por bioma.
// Areia/lodo/alga: projecao planar (XZ). Rocha: triplanar (nao estica nas paredes).
// Nao precisa de UV: usa a posicao no mundo. O mapa cobre 260x260 m com origem em (-130, -130).
shader_type spatial;
render_mode cull_back;

uniform sampler2D splat_map : hint_default_black, filter_linear_mipmap, repeat_disable;   // R=areia G=rocha B=lodo (alga = 1-soma)
uniform sampler2D macro_map : hint_default_white, filter_linear_mipmap, repeat_disable;   // R=variacao de cor G=oclusao

uniform sampler2D sand_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;   // A = rugosidade
uniform sampler2D sand_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D silt_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D silt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D algae_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D algae_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec2 map_origin = vec2(-130.0, -130.0);
uniform float map_size = 260.0;

// metros do mundo que cada repeticao da textura cobre
uniform float sand_tile = 6.0;
uniform float rock_tile = 5.0;
uniform float silt_tile = 7.0;
uniform float algae_tile = 4.0;

uniform float blend_sharpness : hint_range(1.0, 4.0) = 1.6;
uniform float triplanar_sharpness : hint_range(1.0, 8.0) = 4.0;
uniform float normal_strength : hint_range(0.0, 3.0) = 1.0;
uniform float macro_strength : hint_range(0.0, 1.0) = 0.55;
uniform float ao_strength : hint_range(0.0, 1.0) = 1.0;
uniform float roughness_mul : hint_range(0.2, 1.5) = 1.0;
uniform vec3 tint : source_color = vec3(1.0, 1.0, 1.0);

varying vec3 w_pos;
varying vec3 w_nrm;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 geo_n = normalize(w_nrm);

	vec2 suv = (w_pos.xz - map_origin) / map_size;
	vec3 sp = texture(splat_map, suv).rgb;
	vec4 w4 = vec4(sp, max(0.0, 1.0 - sp.r - sp.g - sp.b));   // areia, rocha, lodo, alga
	w4 = pow(w4, vec4(blend_sharpness));
	w4 /= max(w4.x + w4.y + w4.z + w4.w, 0.0001);
	vec4 mac = texture(macro_map, suv);

	// --- areia / lodo / alga: planar em XZ
	vec2 uv_s = w_pos.xz / sand_tile;
	vec2 uv_l = w_pos.xz / silt_tile;
	vec2 uv_a = w_pos.xz / algae_tile;
	vec4 c_sand = texture(sand_albedo, uv_s);
	vec4 c_silt = texture(silt_albedo, uv_l);
	vec4 c_alg = texture(algae_albedo, uv_a);
	vec2 n_sand = texture(sand_normal, uv_s).xy * 2.0 - 1.0;
	vec2 n_silt = texture(silt_normal, uv_l).xy * 2.0 - 1.0;
	vec2 n_alg = texture(algae_normal, uv_a).xy * 2.0 - 1.0;

	// --- rocha: triplanar
	vec3 tw = pow(abs(geo_n), vec3(triplanar_sharpness));
	tw /= (tw.x + tw.y + tw.z);
	vec2 uv_rx = vec2(w_pos.z, -w_pos.y) / rock_tile;
	vec2 uv_ry = w_pos.xz / rock_tile;
	vec2 uv_rz = vec2(w_pos.x, -w_pos.y) / rock_tile;
	vec4 c_rock = texture(rock_albedo, uv_rx) * tw.x + texture(rock_albedo, uv_ry) * tw.y + texture(rock_albedo, uv_rz) * tw.z;
	vec2 n_rx = texture(rock_normal, uv_rx).xy * 2.0 - 1.0;
	vec2 n_ry = texture(rock_normal, uv_ry).xy * 2.0 - 1.0;
	vec2 n_rz = texture(rock_normal, uv_rz).xy * 2.0 - 1.0;

	// --- normais: converte cada normal map (OpenGL, Y+ = cima na imagem) para um desvio em espaco do mundo
	// planar XZ: direita = +X, cima da imagem = -Z  | projecao X: direita = +Z, cima = +Y | projecao Z: direita = +X, cima = +Y
	vec3 off_sand = vec3(n_sand.x, 0.0, -n_sand.y);
	vec3 off_silt = vec3(n_silt.x, 0.0, -n_silt.y);
	vec3 off_alg = vec3(n_alg.x, 0.0, -n_alg.y);
	vec3 off_rock = vec3(0.0, n_rx.y, n_rx.x) * tw.x + vec3(n_ry.x, 0.0, -n_ry.y) * tw.y + vec3(n_rz.x, n_rz.y, 0.0) * tw.z;
	vec3 off = off_sand * w4.x + off_rock * w4.y + off_silt * w4.z + off_alg * w4.w;
	vec3 wn = normalize(geo_n + off * normal_strength);

	vec4 col = c_sand * w4.x + c_rock * w4.y + c_silt * w4.z + c_alg * w4.w;
	float variation = mix(1.0, 0.62 + 0.76 * mac.r, macro_strength);

	ALBEDO = col.rgb * variation * tint;
	ROUGHNESS = clamp(col.a * roughness_mul, 0.05, 1.0);
	METALLIC = 0.0;
	SPECULAR = 0.4;
	AO = mix(1.0, mac.g, ao_strength);
	AO_LIGHT_AFFECT = 0.6;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
