shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 stone_tint : source_color = vec3(0.42, 0.49, 0.56);
varying vec3 world_p;
varying vec3 world_n;

void vertex() {
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = normalize(world_n);
	vec3 w = pow(abs(n), vec3(5.0));
	w /= max(w.x + w.y + w.z, 0.0001);
	vec2 ux = world_p.zy * 0.37;
	vec2 uy = world_p.xz * 0.37;
	vec2 uz = world_p.xy * 0.37;
	vec4 rock = texture(rock_tex, ux) * w.x + texture(rock_tex, uy) * w.y + texture(rock_tex, uz) * w.z;
	vec2 nx = texture(rock_normal, ux).xy * 2.0 - 1.0;
	vec2 ny = texture(rock_normal, uy).xy * 2.0 - 1.0;
	vec2 nz = texture(rock_normal, uz).xy * 2.0 - 1.0;
	vec3 bump = vec3(0.0, nx.y, nx.x) * w.x + vec3(ny.x, 0.0, ny.y) * w.y
		+ vec3(nz.x, nz.y, 0.0) * w.z;
	float strata = sin(world_p.y * 5.2 + sin(world_p.x * 0.8 + world_p.z * 0.6) * 1.7);
	float seam = smoothstep(0.76, 0.98, strata);
	float weather = smoothstep(0.52, 0.92, n.y) * (0.55 + 0.45 * rock.g);
	vec3 base = rock.rgb * mix(vec3(0.72), stone_tint * 2.0, 0.55);
	base = mix(base, base * vec3(1.22, 1.10, 0.90), seam * 0.32);
	ALBEDO = mix(base, base * vec3(0.72, 1.14, 0.89), weather * 0.6);
	EMISSION = base * 0.06;
	ROUGHNESS = clamp(0.78 + rock.a * 0.15 - seam * 0.12, 0.4, 1.0);
	METALLIC = 0.04;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + bump * 0.65), 0.0)).xyz);
}
