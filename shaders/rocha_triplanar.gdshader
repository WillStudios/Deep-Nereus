shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Rocha triplanar com musgo/alga nas faces voltadas para cima, umidade e brilho de fumarola (COLOR.r).
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.55, 0.60, 0.62);
uniform vec3 moss_color : source_color = vec3(0.12, 0.38, 0.30);
uniform vec3 vent_color : source_color = vec3(1.0, 0.38, 0.08);
uniform float uv_scale = 0.16;
uniform float moss_amount : hint_range(0.0, 1.0) = 0.55;
uniform float normal_strength = 1.1;
varying vec3 w_pos;
varying vec3 w_nrm;
varying float vent;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vent = COLOR.r;
}

vec3 tri_w(vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	return w / (w.x + w.y + w.z);
}

void fragment() {
	vec3 w = tri_w(w_nrm);
	vec3 p = w_pos * uv_scale;
	vec3 ax = texture(rock_albedo, p.zy).rgb;
	vec3 ay = texture(rock_albedo, p.xz).rgb;
	vec3 az = texture(rock_albedo, p.xy).rgb;
	vec3 alb = ax * w.x + ay * w.y + az * w.z;
	vec3 nx = texture(rock_normal, p.zy).rgb;
	vec3 ny = texture(rock_normal, p.xz).rgb;
	vec3 nz = texture(rock_normal, p.xy).rgb;
	NORMAL_MAP = nx * w.x + ny * w.y + nz * w.z;
	NORMAL_MAP_DEPTH = normal_strength;
	float up = smoothstep(0.35, 0.85, w_nrm.y);
	float patch = smoothstep(0.35, 0.65, texture(rock_albedo, p.xz * 0.37).r + (alb.r - 0.5) * 0.5);
	float moss = up * moss_amount * mix(0.5, 1.0, patch);
	vec3 base = alb * tint;
	base = mix(base, moss_color * (0.6 + alb.r), clamp(moss, 0.0, 1.0));
	ALBEDO = base;
	ROUGHNESS = mix(0.82, 0.55, moss * 0.5);
	SPECULAR = 0.35;
	EMISSION = vent_color * vent * (0.6 + 0.4 * sin(TIME * 1.7 + w_pos.y * 2.0)) * 1.6;
}
