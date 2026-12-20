uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic;
uniform vec4 base_color : source_color = vec4(1.0);
uniform float roughness_value = 1.0;
uniform float metallic_value = 1.0;
uniform float normal_strength = 1.0;
uniform vec4 emission_color : source_color = vec4(0.0);
uniform float emission_energy = 0.0;
uniform bool has_normal = true;
uniform bool has_orm = true;
uniform int motion_kind = 0;
uniform float swim_time = 0.0;
uniform int roughness_channel = 1;
instance uniform float fish_hue_angle = 0.0;
varying vec2 skin_coord;
varying float skin_side;

// Escamas sobrepostas em fileiras alternadas. A filtragem evita cintilação à distância.
vec3 fish_scales(vec2 uv) {
	vec2 q = uv * vec2(84.0, 48.0);
	vec2 footprint = fwidth(q);
	float visibility = 1.0 - smoothstep(0.20, 0.75, max(footprint.x, footprint.y));
	float row = floor(q.y);
	vec2 cell = vec2(fract(q.x + mod(row, 2.0) * 0.5) - 0.5, fract(q.y) - 0.5);
	vec2 radial = vec2(cell.x, cell.y + 0.32);
	float d = max(length(radial), 0.001);
	float edge = (d - 0.62) * 13.0;
	float fade = smoothstep(-0.50, -0.34, cell.y) * (1.0 - smoothstep(0.30, 0.50, cell.y));
	float ridge = exp(-edge * edge) * fade * visibility;
	vec2 slope = clamp(radial / d * edge * ridge, vec2(-0.55), vec2(0.55));
	return vec3(slope, ridge);
}

vec3 fish_hue(vec3 color, float angle) {
	vec3 axis = normalize(vec3(1.0));
	return max(color * cos(angle) + cross(axis, color) * sin(angle)
		+ axis * dot(axis, color) * (1.0 - cos(angle)), vec3(0.0));
}

void vertex() {
	vec3 p = VERTEX;
	skin_coord = p.xy;
	skin_side = abs(NORMAL.z);
	float t = motion_kind == 1 ? swim_time : TIME;
	if (motion_kind == 1) {
		// As pontas dos braços recebem fases diferentes ao longo da malha.
		float w = (1.0 - smoothstep(0.05, 0.40, p.y))
			* smoothstep(0.15, 0.85, length(p.xz - vec2(0.0, 0.08)));
		VERTEX.x += 0.13 * w * sin(t * 1.7 + p.y * 4.0 + p.z * 3.0);
		VERTEX.z += 0.16 * w * cos(t * 1.55 + p.x * 3.5 + p.y * 3.0);
		VERTEX.y += 0.10 * w * sin(t * 2.1 + p.x * 4.0 + p.z * 4.0);
	} else if (motion_kind == 2) {
		float tail = 1.0 - smoothstep(-0.85, 0.15, p.z);
		VERTEX.x += 0.14 * tail * sin(t * 4.5 + p.z * 4.0);
	} else if (motion_kind == 3) {
		float fin = smoothstep(0.25, 0.90, abs(p.x));
		VERTEX.y += 0.22 * fin * sin(t * 2.8 + abs(p.x) * 2.0);
	} else if (motion_kind == 4) {
		float tentacle = 1.0 - smoothstep(-0.85, 0.30, p.y);
		VERTEX.x += 0.13 * tentacle * sin(t * 2.0 + p.z * 4.0 + p.y * 3.0);
		VERTEX.z += 0.10 * tentacle * cos(t * 1.8 + p.x * 5.0);
	} else if (motion_kind == 5) {
		float leg = smoothstep(0.30, 0.90, abs(p.x));
		VERTEX.y += 0.07 * leg * sin(t * 5.0 + p.z * 9.0);
	} else if (motion_kind == 6 || motion_kind == 8 || motion_kind == 9) {
		float tail = 1.0 - smoothstep(-1.25, 0.15, p.x);
		VERTEX.z += 0.16 * tail * sin(t * 6.8 + p.x * 4.0);
	}
}

void fragment() {
	ALBEDO = texture(albedo_tex, UV).rgb * base_color.rgb;
	vec3 orm = has_orm ? texture(orm_tex, UV).rgb : vec3(1.0);
	ROUGHNESS = roughness_value * orm.g;
	METALLIC = metallic_value * orm.b;
	if (motion_kind == 7 && has_orm) {
		ROUGHNESS = roughness_value * orm[clamp(roughness_channel, 0, 3)];
	}
	EMISSION = emission_color.rgb * emission_energy;
#ifdef USE_NORMAL_MAP
	if (has_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
#endif
	if (motion_kind == 7) {
		vec3 scales = fish_scales(UV);
		ALBEDO = fish_hue(ALBEDO, fish_hue_angle) * (1.0 + 0.075 * scales.z);
		float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
		ALBEDO *= mix(vec3(1.0), vec3(0.91, 1.04, 1.10), rim * 0.40);
#ifdef USE_NORMAL_MAP
		vec3 n = has_normal ? texture(normal_tex, UV).rgb * 2.0 - 1.0 : vec3(0.0, 0.0, 1.0);
		n.xy += scales.xy * 0.22;
		NORMAL_MAP = normalize(n) * 0.5 + 0.5;
		NORMAL_MAP_DEPTH = has_normal ? normal_strength : 1.0;
#endif
		ROUGHNESS = clamp(ROUGHNESS * 0.82 - scales.z * 0.025, 0.22, 0.94);
		SPECULAR = 0.62;
	}
	if (motion_kind == 8) {
		float mask = smoothstep(0.30, 0.78, skin_side)
			* smoothstep(-0.95, -0.70, skin_coord.x)
			* (1.0 - smoothstep(0.40, 0.83, skin_coord.x));
		vec3 scales = fish_scales(skin_coord * vec2(15.0 / 84.0, 22.0 / 48.0));
		float ridge = scales.z * mask;
		// Dorso escuro e ventre claro, com escamas discretas.
		ALBEDO *= mix(vec3(0.62, 0.78, 0.73), vec3(0.20, 0.43, 0.44), smoothstep(-0.22, 0.18, skin_coord.y));
		ALBEDO *= 1.0 + ridge * 0.045;
		float stripe_y = 0.025 + 0.045 * sin((skin_coord.x + 0.35) * 2.7);
		float stripe = (1.0 - smoothstep(0.012, 0.028, abs(skin_coord.y - stripe_y))) * mask;
		ALBEDO = mix(ALBEDO, vec3(0.46, 0.69, 0.34), stripe * 0.62);
		ROUGHNESS = clamp(ROUGHNESS * 0.82 - ridge * 0.035, 0.24, 0.95);
		SPECULAR = 0.62;
		vec3 n = normalize(NORMAL);
		vec3 dx = dFdx(VERTEX);
		vec3 dy = dFdy(VERTEX);
		vec3 r1 = cross(dy, n);
		vec3 r2 = cross(n, dx);
		float det = dot(dx, r1);
		if (abs(det) > 0.0000000001) {
			NORMAL = normalize(abs(det) * n - sign(det) * 0.0006 * (dFdx(ridge) * r1 + dFdy(ridge) * r2));
		}
	}
	if (motion_kind == 9) {
		vec2 origin = skin_coord.x < -0.80 ? vec2(-0.80, 0.0) : vec2(-0.12, 0.0);
		vec2 ray_dir = skin_coord - origin;
		float angle = atan(ray_dir.y, ray_dir.x + 0.00001);
		float ray_phase = angle * 38.0;
		float ray = pow(0.5 + 0.5 * cos(ray_phase), 10.0)
			* (1.0 - smoothstep(0.5, 2.0, fwidth(ray_phase)));
		ALBEDO *= vec3(0.39, 0.76, 0.68) * (1.0 - ray * 0.26);
		ROUGHNESS = clamp(ROUGHNESS * 0.85, 0.28, 0.95);
		SPECULAR = 0.58;
	}
}
