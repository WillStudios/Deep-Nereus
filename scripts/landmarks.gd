class_name Landmarks
extends RefCounted
## Marcos geológicos e vivos do mapa, no espírito de Subnautica:
##  Arcos de pedra e colunas de basalto, agulhas rochosas, fumarolas hidrotermais (aquecem o mergulhador)
##  e cogumelos gigantes bioluminescentes. Tudo procedural, com colisão convexa (sem trimesh extra).

const SHADER := preload("res://shaders/rocha_triplanar.gdshader")
const ROCK_A := preload("res://assets/mapa/texturas/rocha_albedo.webp")
const ROCK_N := preload("res://assets/mapa/texturas/rocha_normal.webp")
const MISS_Y := -30.0

static var heat_sources: Array[Dictionary] = []   # {pos: Vector3, radius: float}


static func _rock_mat(tint: Color, moss: float, moss_col := Color(0.12, 0.38, 0.30)) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("rock_albedo", ROCK_A)
	m.set_shader_parameter("rock_normal", ROCK_N)
	m.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b) * 1.35)
	m.set_shader_parameter("moss_amount", moss)
	m.set_shader_parameter("moss_color", Vector3(moss_col.r, moss_col.g, moss_col.b))
	return m


static func build(parent: Node3D, ground: Callable, avoid: Array[Vector3]) -> Node3D:
	heat_sources.clear()
	var root := Node3D.new()
	root.name = "MarcosGeologicos"
	parent.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	var noise := FastNoiseLite.new()
	noise.seed = 77
	noise.frequency = 0.9
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	var ctx := {"root": root, "ground": ground, "avoid": avoid, "rng": rng, "noise": noise}
	_arches(ctx)
	_spires(ctx)
	_basalt(ctx)
	_vents(ctx)
	_mushrooms(ctx)
	return root


# ----------------------------------------------------------------- terreno
## Procura um ponto plano e fundo perto de `around`. Retorna Vector3.INF se não achar.
static func _find_spot(ctx: Dictionary, around: Vector2, spread: float, min_depth: float, flat: float = 1.2) -> Vector3:
	var ground: Callable = ctx["ground"]
	var rng: RandomNumberGenerator = ctx["rng"]
	for attempt in 14:
		var p := around + Vector2(rng.randf_range(-spread, spread), rng.randf_range(-spread, spread))
		var g: Vector3 = ground.call(p.x, p.y)
		if is_equal_approx(g.y, MISS_Y) or g.y > -min_depth:
			continue
		var ok := true
		for a: Vector3 in ctx["avoid"]:
			if Vector2(a.x, a.z).distance_to(p) < 16.0:
				ok = false
		if not ok:
			continue
		# Plano: diferença de altura em 4 pontos a 2 m
		var lo := g.y
		var hi := g.y
		for o in [Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2)]:
			var q: Vector3 = ground.call(p.x + o.x, p.y + o.y)
			lo = minf(lo, q.y)
			hi = maxf(hi, q.y)
		if hi - lo > flat * 2.0:
			continue
		g.y = lo
		return g
	return Vector3.INF


static func _body(root: Node3D, pos: Vector3, yaw: float, mesh: ArrayMesh, mat: Material, hulls: Array) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = yaw
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.visibility_range_end = 170.0
	body.add_child(mi)
	for h in hulls:
		var cs := CollisionShape3D.new()
		var sh := ConvexPolygonShape3D.new()
		sh.points = h
		cs.shape = sh
		body.add_child(cs)
	root.add_child(body)
	return body


# ------------------------------------------------------------ geradores de malha
## Sólido de revolução com perfil radial e ruído. rings x seg; y de 0 a height.
static func _lathe(height: float, seg: int, rings: int, radius_fn: Callable, noise: FastNoiseLite, amp: float,
		lean: Vector2 = Vector2.ZERO, seed_off := 0.0, hull_rings := 3) -> Dictionary:
	var verts: Array[Vector3] = []
	var cols := PackedColorArray()
	for r in rings + 1:
		var t := float(r) / rings
		var base_r: float = radius_fn.call(t)
		for s in seg:
			var a := float(s) / seg * TAU
			var dir := Vector3(cos(a), 0.0, sin(a))
			var y := t * height
			var n := noise.get_noise_3d(dir.x * 1.3 + seed_off, y * 0.35, dir.z * 1.3 + seed_off)
			var rr := maxf(base_r * (1.0 + n * amp), 0.02)
			var p := dir * rr + Vector3(lean.x * t * t * height, y, lean.y * t * t * height)
			verts.append(p)
			cols.append(Color(0, 0, 0, 1))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rings:
		for s in seg:
			var s2 := (s + 1) % seg
			var i0 := r * seg + s
			var i1 := r * seg + s2
			var i2 := (r + 1) * seg + s
			var i3 := (r + 1) * seg + s2
			for idx in [i0, i1, i2, i1, i3, i2]:
				st.set_color(cols[idx])
				st.add_vertex(verts[idx])
	# tampa
	var top := verts[rings * seg]
	var ctr := Vector3.ZERO
	for s in seg:
		ctr += verts[rings * seg + s]
	ctr /= seg
	for s in seg:
		var s2 := (s + 1) % seg
		for v in [verts[rings * seg + s], verts[rings * seg + s2], ctr]:
			st.set_color(Color(0, 0, 0, 1))
			st.add_vertex(v)
	st.generate_normals()
	var mesh := st.commit()
	# Colisão: um casco por faixa de anéis (aproxima o perfil)
	var hulls: Array = []
	var step := maxi(rings / hull_rings, 1)
	var r0 := 0
	while r0 < rings:
		var r1 := mini(r0 + step, rings)
		var pts := PackedVector3Array()
		for r in range(r0, r1 + 1):
			for s in seg:
				pts.append(verts[r * seg + s])
		hulls.append(pts)
		r0 = r1
	return {"mesh": mesh, "hulls": hulls, "verts": verts}


# ------------------------------------------------------------------- arcos
static func _arches(ctx: Dictionary) -> void:
	var specs := [
		{"at": Vector2(-60, -40), "span": 9.0, "h": 8.0, "tint": Color(0.78, 0.74, 0.62), "moss": 0.75},
		{"at": Vector2(8, 38), "span": 12.0, "h": 11.0, "tint": Color(0.52, 0.58, 0.70), "moss": 0.45},
		{"at": Vector2(30, -30), "span": 10.0, "h": 9.0, "tint": Color(0.45, 0.52, 0.66), "moss": 0.4},
		{"at": Vector2(74, 22), "span": 13.0, "h": 12.0, "tint": Color(0.30, 0.26, 0.38), "moss": 0.1},
	]
	var noise: FastNoiseLite = ctx["noise"]
	var rng: RandomNumberGenerator = ctx["rng"]
	for spec: Dictionary in specs:
		var g := _find_spot(ctx, spec["at"], 7.0, float(spec["h"]) + 3.0, 1.6)
		if g == Vector3.INF:
			continue
		var depth := -g.y
		var h := minf(float(spec["h"]), depth - 2.0)
		var span: float = spec["span"]
		var R := span * 0.5
		var sx := h / R
		# varredura ao longo do semicírculo
		var segs := 22
		var ring_n := 9
		var verts: Array[Vector3] = []
		for i in segs + 1:
			var th := -0.18 + float(i) / segs * (PI + 0.36)
			var c := Vector3(cos(th) * R, sin(th) * R * sx, 0.0)
			var radial := Vector3(cos(th), sin(th) * sx, 0.0).normalized()
			var thick := lerpf(1.9, 1.2, sin(clampf(th, 0.0, PI)))
			for j in ring_n:
				var phi := float(j) / ring_n * TAU
				var n := noise.get_noise_3d(float(i) * 0.32, phi, float(spec["h"]))
				var rx := thick * (1.0 + n * 0.28)
				var rz := (thick * 1.25) * (1.0 + n * 0.22)
				verts.append(c + radial * cos(phi) * rx + Vector3(0, 0, sin(phi) * rz))
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in segs:
			for j in ring_n:
				var j2 := (j + 1) % ring_n
				var a := i * ring_n + j
				var b := i * ring_n + j2
				var c2 := (i + 1) * ring_n + j
				var d := (i + 1) * ring_n + j2
				for idx in [a, b, c2, b, d, c2]:
					st.set_color(Color(0, 0, 0, 1))
					st.add_vertex(verts[idx])
		st.generate_normals()
		var hulls: Array = []
		var chunk := 2
		var i0 := 0
		while i0 < segs:
			var i1 := mini(i0 + chunk, segs)
			var pts := PackedVector3Array()
			for ii in range(i0, i1 + 1):
				for j in ring_n:
					pts.append(verts[ii * ring_n + j])
			hulls.append(pts)
			i0 = i1
		var mat := _rock_mat(spec["tint"], spec["moss"])
		_body(ctx["root"], g + Vector3(0, -0.6, 0), rng.randf_range(0.0, TAU), st.commit(), mat, hulls)


# ------------------------------------------------------------------ agulhas
static func _spires(ctx: Dictionary) -> void:
	var noise: FastNoiseLite = ctx["noise"]
	var rng: RandomNumberGenerator = ctx["rng"]
	var spots := [Vector2(-40, 20), Vector2(-85, 40), Vector2(0, -12), Vector2(22, 6), Vector2(45, -44),
		Vector2(62, -10), Vector2(70, 44), Vector2(88, 8), Vector2(58, 30), Vector2(92, -40)]
	for i in spots.size():
		var g := _find_spot(ctx, spots[i], 5.0, 10.0, 1.8)
		if g == Vector3.INF:
			continue
		var depth := -g.y
		var h := minf(rng.randf_range(9.0, 24.0), depth - 3.0)
		if h < 5.0:
			continue
		var base := rng.randf_range(2.0, 3.6)
		var lean := Vector2(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.12, 0.12))
		var res := _lathe(h, 10, 14, func(t: float) -> float: return base * pow(1.0 - t, 0.85) + 0.18, noise, 0.32, lean, float(i) * 3.1, 4)
		var abyss := g.x > Biome.EDGE_CRISTAIS
		var tint := Color(0.30, 0.27, 0.36) if abyss else Color(0.60, 0.64, 0.70)
		_body(ctx["root"], g + Vector3(0, -0.8, 0), rng.randf_range(0.0, TAU), res["mesh"], _rock_mat(tint, 0.05 if abyss else 0.5), res["hulls"])


# ------------------------------------------------------------------- basalto
static func _basalt(ctx: Dictionary) -> void:
	var noise: FastNoiseLite = ctx["noise"]
	var rng: RandomNumberGenerator = ctx["rng"]
	var mat := _rock_mat(Color(0.26, 0.28, 0.32), 0.12, Color(0.10, 0.30, 0.28))
	for cluster in [Vector2(36, 12), Vector2(-24, -30), Vector2(48, 38)]:
		var c := _find_spot(ctx, cluster, 6.0, 8.0, 1.4)
		if c == Vector3.INF:
			continue
		for k in 9:
			var off := Vector2(rng.randf_range(-3.6, 3.6), rng.randf_range(-3.6, 3.6))
			var h := minf(rng.randf_range(3.0, 9.5), -c.y - 2.0)
			if h < 2.0:
				continue
			var r := rng.randf_range(0.55, 1.0)
			var res := _lathe(h, 6, 3, func(t: float) -> float: return r * (1.0 - t * 0.04), noise, 0.05, Vector2.ZERO, float(k) * 1.7, 1)
			_body(ctx["root"], c + Vector3(off.x, -1.2, off.y), rng.randf_range(0.0, TAU), res["mesh"], mat, res["hulls"])


# ---------------------------------------------------------------- fumarolas
static func _vents(ctx: Dictionary) -> void:
	var noise: FastNoiseLite = ctx["noise"]
	var rng: RandomNumberGenerator = ctx["rng"]
	var mat := _rock_mat(Color(0.20, 0.17, 0.20), 0.0)
	var spots := [Vector2(66, 0), Vector2(78, -22), Vector2(84, 30), Vector2(94, 12), Vector2(60, -36), Vector2(72, 48), Vector2(56, 14), Vector2(88, -8)]
	for i in spots.size():
		var g := _find_spot(ctx, spots[i], 10.0, 9.0, 2.4)
		if g == Vector3.INF:
			continue
		var h := minf(rng.randf_range(3.5, 7.0), -g.y - 3.0)
		if h < 2.2:
			continue
		var base := rng.randf_range(1.5, 2.3)
		var res := _lathe(h, 12, 8, func(t: float) -> float: return base * (1.0 - 0.62 * t) + 0.1 * sin(t * 18.0), noise, 0.22, Vector2.ZERO, float(i) * 5.3, 3)
		# brilho incandescente perto da boca (cor de vértice R)
		var mesh: ArrayMesh = res["mesh"]
		var arr := mesh.surface_get_arrays(0)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var cs := PackedColorArray()
		for v in vs:
			cs.append(Color(smoothstep(h * 0.78, h, v.y), 0, 0, 1))
		arr[Mesh.ARRAY_COLOR] = cs
		var glow_mesh := ArrayMesh.new()
		glow_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var body := _body(ctx["root"], g + Vector3(0, -0.7, 0), rng.randf_range(0.0, TAU), glow_mesh, mat, res["hulls"])
		var mouth := Vector3(0, h - 0.6, 0)
		var light := OmniLight3D.new()
		light.position = mouth + Vector3(0, 1.4, 0)
		light.light_color = Color(1.0, 0.45, 0.12)
		light.light_energy = 2.6
		light.omni_range = 16.0
		light.shadow_enabled = false
		body.add_child(light)
		body.add_child(_smoke(mouth))
		heat_sources.append({"pos": g + Vector3(0, h * 0.5, 0), "radius": 11.0})


static func _smoke(at: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.position = at
	p.amount = 70
	p.lifetime = 7.0
	p.visibility_aabb = AABB(Vector3(-6, -1, -6), Vector3(12, 22, 12))
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 14.0
	pm.initial_velocity_min = 1.4
	pm.initial_velocity_max = 2.6
	pm.gravity = Vector3(0.25, 0.35, 0)
	pm.damping_min = 0.3
	pm.damping_max = 0.6
	pm.scale_min = 0.7
	pm.scale_max = 2.2
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_scale = 1.2
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.3))
	curve.add_point(Vector2(1.0, 1.6))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.scale_curve = ct
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1.0, 0.45, 0.12, 0.55), Color(0.28, 0.22, 0.25, 0.4), Color(0.10, 0.10, 0.12, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(1.2, 1.2)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_texture = _soft_dot()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = mat
	p.draw_pass_1 = q
	return p


static var _dot: ImageTexture


static func _soft_dot() -> ImageTexture:
	if _dot != null:
		return _dot
	var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
	for y in 48:
		for x in 48:
			var d := Vector2(x - 23.5, y - 23.5).length() / 24.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	_dot = ImageTexture.create_from_image(img)
	return _dot


# --------------------------------------------------------------- cogumelos
static func _mushrooms(ctx: Dictionary) -> void:
	var noise: FastNoiseLite = ctx["noise"]
	var rng: RandomNumberGenerator = ctx["rng"]
	var hues := [Color(0.35, 0.75, 0.95), Color(0.70, 0.40, 0.95), Color(0.30, 0.95, 0.75), Color(0.95, 0.45, 0.80)]
	var mats: Array[StandardMaterial3D] = []
	for h: Color in hues:
		var m := StandardMaterial3D.new()
		m.albedo_color = h * 0.55
		m.roughness = 0.35
		m.rim_enabled = true
		m.rim = 0.7
		m.rim_tint = 0.6
		m.emission_enabled = true
		m.emission = h
		m.emission_energy_multiplier = 1.1
		m.backlight_enabled = true
		m.backlight = h * 0.5
		mats.append(m)
	var stalk_mat := _rock_mat(Color(0.75, 0.70, 0.80), 0.0)
	var lights := 0
	for k in 16:
		var around := Vector2(rng.randf_range(-2.0, 50.0), rng.randf_range(-48.0, 48.0))
		var g := _find_spot(ctx, around, 3.0, 9.0, 1.3)
		if g == Vector3.INF:
			continue
		var cap_r := rng.randf_range(2.2, 4.6)
		var stalk_h := minf(rng.randf_range(3.0, 7.0), -g.y - 3.0)
		if stalk_h < 2.0:
			continue
		var node := Node3D.new()
		node.position = g - Vector3(0, 0.3, 0)
		node.rotation.y = rng.randf_range(0.0, TAU)
		# caule
		var stalk := _lathe(stalk_h, 8, 5, func(t: float) -> float: return lerpf(0.55, 0.32, t) * (1.0 + 0.4 * pow(1.0 - t, 6.0)), noise, 0.15, Vector2(rng.randf_range(-0.05, 0.05), 0.0), float(k), 2)
		var body := StaticBody3D.new()
		var smi := MeshInstance3D.new()
		smi.mesh = stalk["mesh"]
		smi.material_override = stalk_mat
		body.add_child(smi)
		for hp in stalk["hulls"]:
			var cs := CollisionShape3D.new()
			var sh := ConvexPolygonShape3D.new()
			sh.points = hp
			cs.shape = sh
			body.add_child(cs)
		node.add_child(body)
		# chapéu + tentáculos
		var cap := MeshInstance3D.new()
		cap.mesh = _cap_mesh(cap_r, cap_r * 0.45, 22, 10, noise, float(k))
		cap.material_override = mats[k % mats.size()]
		cap.position = Vector3(0, stalk_h - 0.1, 0)
		cap.visibility_range_end = 150.0
		node.add_child(cap)
		if lights < 6:
			lights += 1
			var l := OmniLight3D.new()
			l.position = Vector3(0, stalk_h - cap_r * 0.35, 0)
			l.light_color = hues[k % hues.size()]
			l.light_energy = 2.2
			l.omni_range = cap_r * 3.2
			l.shadow_enabled = false
			node.add_child(l)
		ctx["root"].add_child(node)


static func _cap_mesh(radius: float, height: float, seg: int, rings: int, noise: FastNoiseLite, seed_off: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = []
	for r in rings + 1:
		var phi := float(r) / rings * PI * 0.5
		for s in seg:
			var a := float(s) / seg * TAU
			var rim_wobble := 1.0 + noise.get_noise_2d(a * 1.4 + seed_off, phi) * 0.12 * sin(phi)
			var rr := sin(phi) * radius * rim_wobble
			pts.append(Vector3(cos(a) * rr, cos(phi) * height, sin(a) * rr))
	for r in rings:
		for s in seg:
			var s2 := (s + 1) % seg
			var a := r * seg + s
			var b := r * seg + s2
			var c := (r + 1) * seg + s
			var d := (r + 1) * seg + s2
			for idx in [a, c, b, b, c, d]:
				st.add_vertex(pts[idx])
	# franja de tentáculos pendurados
	for s in seg:
		if s % 2 == 1:
			continue
		var a := float(s) / seg * TAU
		var rim := Vector3(cos(a) * radius * 0.96, 0.02, sin(a) * radius * 0.96)
		var tlen := radius * (0.9 + 0.6 * absf(noise.get_noise_2d(a * 3.0, seed_off)))
		var side := Vector3(-sin(a), 0, cos(a)) * 0.07
		var tip := rim + Vector3(cos(a) * -0.15, -tlen, sin(a) * -0.15)
		for v in [rim - side, rim + side, tip]:
			st.add_vertex(v)
		for v in [rim + side, rim - side, tip]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()
