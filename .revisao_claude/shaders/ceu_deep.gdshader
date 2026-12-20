shader_type sky;
// Céu estilizado: dia azul claro vivo em degradê com nuvens brancas macias e sol brilhante,
// entardecer laranja suave, noite quase preta com estrelas fracas e LUA GIGANTE no horizonte.

uniform vec3 top_color : source_color = vec3(0.08, 0.42, 0.90);
uniform vec3 horizon_color : source_color = vec3(0.68, 0.90, 1.00);
uniform vec3 ground_color : source_color = vec3(0.03, 0.06, 0.08);
uniform vec3 sun_dir = vec3(0.35, 0.72, -0.58);
uniform vec3 sun_color : source_color = vec3(1.0, 0.97, 0.88);
uniform vec3 moon_dir = vec3(-0.35, 0.24, -0.90);
uniform vec3 moon_color : source_color = vec3(0.76, 0.86, 0.96);
uniform float night_amount : hint_range(0.0, 1.0) = 0.0;
uniform float underwater_amount : hint_range(0.0, 1.0) = 0.0;
uniform float water_depth : hint_range(0.0, 1.0) = 0.0;
uniform vec4 water_horizon_color : source_color = vec4(0.14, 0.42, 0.48, 1.0);
uniform float cloud_speed = 0.008;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p *= 2.04;
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = clamp(d.y, 0.0, 1.0);
	// Degradê vivo: mais claro perto do horizonte, azul mais forte no topo.
	vec3 col = mix(horizon_color, top_color, pow(h, 0.62));
	if (d.y < 0.0) {
		col = mix(horizon_color * 0.72, ground_color, clamp(-d.y * 3.0, 0.0, 1.0));
	}

	// Sol claro e brilhante (dia e entardecer).
	vec3 sdir = normalize(sun_dir);
	float sd = dot(d, sdir);
	float day_vis = 1.0 - night_amount;
	float sun_disc = smoothstep(0.9968, 0.9990, sd) * day_vis;
	float sun_inner = pow(max(sd, 0.0), 48.0) * 0.85 * day_vis;
	float sun_halo = pow(max(sd, 0.0), 10.0) * 0.36 * day_vis;
	col += sun_color * (sun_disc * 3.4 + sun_inner + sun_halo);

	// Estrelas fracas à noite.
	if (night_amount > 0.05 && d.y > 0.02) {
		vec2 suv = floor(d.xz / (d.y + 0.35) * 140.0);
		float st = hash21(suv);
		float star = smoothstep(0.995, 0.9995, st) * night_amount * smoothstep(0.02, 0.25, d.y);
		col += vec3(0.78, 0.86, 0.96) * star * 0.85;
	}

	// LUA GIGANTE bem perto no horizonte à noite (identidade visual de Nereus!).
	if (night_amount > 0.02) {
		vec3 mdir = normalize(moon_dir);
		float md = dot(d, mdir);
		float moon_disc = smoothstep(0.962, 0.968, md);
		float moon_glow = pow(max(md, 0.0), 10.0) * 0.38;
		vec2 muv = (d.xy - mdir.xy) * 14.0;
		float craters = 0.84 + 0.16 * fbm(muv * 2.5);
		float limb = smoothstep(0.962, 0.985, md);
		vec3 moon_surface = moon_color * craters * (0.75 + 0.45 * limb) * 1.45;
		col += moon_color * moon_glow * night_amount;
		col = mix(col, moon_surface, moon_disc * night_amount * smoothstep(-0.02, 0.04, d.y));
	}

	// Nuvens brancas macias e bem definidas de dia; escuras e ameaçadoras à noite.
	if (d.y > 0.015) {
		vec2 cuv = d.xz / (d.y + 0.24) * 0.82 + vec2(TIME * cloud_speed, TIME * cloud_speed * 0.42);
		float c = fbm(cuv);
		float c_detail = fbm(cuv * 2.1 + vec2(3.1, -1.7));
		float shape = c * 0.78 + c_detail * 0.22;
		float cloud_mask = smoothstep(0.50, 0.64, shape) * smoothstep(0.015, 0.14, d.y) * (1.0 - smoothstep(0.72, 0.96, d.y));
		// Sombra macia na base + topo branco brilhante iluminado pelo sol.
		float lit = smoothstep(0.52, 0.74, shape + max(sd, 0.0) * 0.12);
		vec3 cloud_day = mix(vec3(0.82, 0.90, 0.97), vec3(1.0, 1.0, 1.0), lit);
		vec3 cloud_night = vec3(0.04, 0.08, 0.13);
		vec3 cloud_col = mix(cloud_day, cloud_night, night_amount);
		col = mix(col, cloud_col, cloud_mask * mix(0.88, 0.55, night_amount));
	}

	// Névoa suave no horizonte.
	float haze = exp(-abs(d.y) * 15.0);
	vec3 haze_col = mix(horizon_color * 1.04, vec3(0.02, 0.04, 0.07), night_amount);
	col = mix(col, haze_col, haze * 0.46);

	// O horizonte submerso continua em azul, com luz difusa vinda da superfície.
	float up = smoothstep(-0.45, 0.85, d.y);
	vec3 water_horizon = water_horizon_color.rgb;
	vec3 water_sky = water_horizon * mix(0.65, 1.65, up);
	water_sky = mix(water_horizon, water_sky, smoothstep(0.0, 0.55, abs(d.y)));
	water_sky += vec3(0.04, 0.19, 0.20) * pow(max(d.y, 0.0), 5.0) * (1.0 - water_depth);
	COLOR = mix(col, water_sky, underwater_amount);
}
