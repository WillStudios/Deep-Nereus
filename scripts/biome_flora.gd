extends RefCounted
## Flora e geologia exclusiva de cada bioma, agrupada em MultiMesh (poucos draw calls).
##  Recife  : floresta de laminária gigante
##  Cristais: relva luminosa + aglomerados de cristal
##  Abismo  : tubos abissais bioluminescentes + orbes pulsantes

const SHADER := preload("res://shaders/flora_bio.gdshader")
const MISS_Y := -30.0
const CULL_RANGE := 150.0


static func build(parent: Node3D, ground: Callable) -> Node3D:
	var root := Node3D.new()
	root.name = "FloraDosBiomas"
	parent.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	_kelp_forest(root, ground, rng)
	_glow_grass(root, ground, rng)
	_crystal_clusters(root, ground, rng)
	_tube_worms(root, ground, rng)
	_glow_orbs(root, ground, rng)
	return root


static func _sample(ground: Callable, x: float, z: float, min_depth: float) -> Vector3:
	var g: Vector3 = ground.call(x, z)
	if is_equal_approx(g.y, MISS_Y) or g.y > -min_depth:
		return Vector3.INF
	return g


static func _material(sway: float, speed: float, height: float, glow: Color, base: float, tip: float,
		rough: float, translucency: float = 0.0, wave_speed: float = 0.9) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("sway_speed", speed)
	m.set_shader_parameter("height_ref", height)
	m.set_shader_parameter("glow_color", Vector3(glow.r, glow.g, glow.b))
	m.set_shader_parameter("glow_base", base)
	m.set_shader_parameter("glow_tip", tip)
	m.set_shader_parameter("roughness_v", rough)
	m.set_shader_parameter("translucency", translucency)
	m.set_shader_parameter("wave_speed", wave_speed)
	return m


static func _emit(parent: Node3D, mesh: Mesh, transforms: Array[Transform3D], colors: Array[Color], label: String) -> MultiMeshInstance3D:
	var data := MultiMesh.new()
	data.transform_format = MultiMesh.TRANSFORM_3D
	data.use_colors = true
	data.mesh = mesh
	data.instance_count = transforms.size()
	for i in transforms.size():
		data.set_instance_transform(i, transforms[i])
		data.set_instance_color(i, colors[i])
	var inst := MultiMeshInstance3D.new()
	inst.name = label
	inst.multimesh = data
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.visibility_range_end = CULL_RANGE
	parent.add_child(inst)
	return inst


# ---------------------------------------------------------------- laminária
static func _kelp_mesh(segments: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in segments:
		var t0 := float(s) / segments
		var t1 := float(s + 1) / segments
		for quad in [[0.0, t0], [1.0, t0], [1.0, t1], [0.0, t0], [1.0, t1], [0.0, t1]]:
			var t: float = quad[1]
			var width := 0.16 + sin(PI * minf(t * 1.15, 1.0)) * 0.34
			var p: Vector3 = Vector3((quad[0] * 2.0 - 1.0) * width, t, sin(t * 5.0) * 0.12)
			st.set_uv(Vector2(quad[0], t))
			st.add_vertex(p)
	st.generate_normals()
	return st.commit()


static func _kelp_forest(root: Node3D, ground: Callable, rng: RandomNumberGenerator) -> void:
	var mesh := _kelp_mesh(14)
	mesh.surface_set_material(0, _material(1.0, 0.7, 6.0, Color(0.55, 1.0, 0.45), 0.04, 0.25, 0.5, 0.55))
	var tr: Array[Transform3D] = []
	var col: Array[Color] = []
	var greens := [Color(0.20, 0.52, 0.24), Color(0.34, 0.58, 0.20), Color(0.12, 0.44, 0.34), Color(0.46, 0.55, 0.16)]
	for grove in 34:
		var c := Vector2(rng.randf_range(-98.0, -9.0), rng.randf_range(-52.0, 52.0))
		for strand in 7:
			var g := _sample(ground, c.x + rng.randf_range(-2.6, 2.6), c.y + rng.randf_range(-2.6, 2.6), 5.0)
			if g == Vector3.INF:
				continue
			# A laminária nunca passa da superfície: altura máx. = profundidade - 1,2 m
			var h := minf(rng.randf_range(4.5, 10.5), -g.y - 1.2)
			if h < 2.0:
				continue
			var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled_local(Vector3(rng.randf_range(0.8, 1.35), h, 1.0))
			tr.append(Transform3D(b, g - Vector3.UP * 0.1))
			col.append(greens[(grove + strand) % greens.size()])
	_emit(root, mesh, tr, col, "FlorestaLaminaria")


# ---------------------------------------------------------- relva luminosa
static func _grass_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for blade in 5:
		var ang := float(blade) * TAU / 5.0 + 0.4
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var side := Vector3(-dir.z, 0.0, dir.x)
		var lean := 0.06 + float(blade % 3) * 0.05
		var blade_len := 0.55 + float(blade % 3) * 0.22
		var segs := 4
		for s in segs:
			var t0 := float(s) / segs
			var t1 := float(s + 1) / segs
			for q in [[0.0, t0], [1.0, t0], [1.0, t1], [0.0, t0], [1.0, t1], [0.0, t1]]:
				var t: float = q[1]
				var w := (1.0 - t) * 0.055 + 0.004
				var p: Vector3 = dir * (lean * t * t) * 1.6 + Vector3.UP * t * blade_len + side * (q[0] * 2.0 - 1.0) * w + dir * 0.12
				st.set_uv(Vector2(q[0], t))
				st.add_vertex(p)
	st.generate_normals()
	return st.commit()


static func _glow_grass(root: Node3D, ground: Callable, rng: RandomNumberGenerator) -> void:
	var mesh := _grass_mesh()
	mesh.surface_set_material(0, _material(0.55, 1.1, 0.7, Color(0.2, 1.0, 0.85), 0.25, 1.6, 0.4, 0.0, 1.3))
	var tr: Array[Transform3D] = []
	var col: Array[Color] = []
	var hues := [Color(0.10, 0.62, 0.56), Color(0.18, 0.50, 0.78), Color(0.45, 0.34, 0.82), Color(0.08, 0.70, 0.42)]
	for patch in 44:
		var c := Vector2(rng.randf_range(-12.0, 60.0), rng.randf_range(-50.0, 50.0))
		var hue: Color = hues[patch % hues.size()]
		for tuft in 16:
			var g := _sample(ground, c.x + rng.randf_range(-5.0, 5.0), c.y + rng.randf_range(-5.0, 5.0), 6.0)
			if g == Vector3.INF:
				continue
			var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled_local(Vector3.ONE * rng.randf_range(0.8, 1.9))
			tr.append(Transform3D(b, g - Vector3.UP * 0.05))
			col.append(hue.lerp(Color.WHITE, rng.randf_range(0.0, 0.18)))
	_emit(root, mesh, tr, col, "RelvaLuminosa")


# ---------------------------------------------------------------- cristais
static func _crystal_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 6
	var base_r := 0.5
	var shoulder := 0.72
	for i in sides:
		var a0 := float(i) * TAU / sides
		var a1 := float(i + 1) * TAU / sides
		var b0 := Vector3(cos(a0) * base_r, 0.0, sin(a0) * base_r)
		var b1 := Vector3(cos(a1) * base_r, 0.0, sin(a1) * base_r)
		var s0 := Vector3(cos(a0) * base_r * 0.9, shoulder, sin(a0) * base_r * 0.9)
		var s1 := Vector3(cos(a1) * base_r * 0.9, shoulder, sin(a1) * base_r * 0.9)
		var tip := Vector3(0.0, 1.0, 0.0)
		for v in [[b0, 0.0], [b1, 0.0], [s1, 0.72], [b0, 0.0], [s1, 0.72], [s0, 0.72]]:
			st.set_uv(Vector2(0.5 if v[1] == 0.0 else 0.5, v[1]))
			st.add_vertex(v[0])
		for v in [[s0, 0.72], [s1, 0.72], [tip, 1.0]]:
			st.set_uv(Vector2(0.5, v[1]))
			st.add_vertex(v[0])
	st.generate_normals()
	return st.commit()


static func _crystal_clusters(root: Node3D, ground: Callable, rng: RandomNumberGenerator) -> void:
	var mesh := _crystal_mesh()
	var m := _material(0.0, 1.0, 1.0, Color(0.45, 0.95, 1.0), 0.5, 1.8, 0.12, 0.0, 0.6)
	mesh.surface_set_material(0, m)
	var tr: Array[Transform3D] = []
	var col: Array[Color] = []
	var hues := [Color(0.30, 0.82, 0.95), Color(0.55, 0.42, 0.95), Color(0.25, 0.90, 0.72), Color(0.90, 0.40, 0.85)]
	var light_spots: Array[Vector3] = []
	for cluster in 20:
		var c := Vector2(rng.randf_range(-4.0, 54.0), rng.randf_range(-46.0, 46.0))
		var g := _sample(ground, c.x, c.y, 8.0)
		if g == Vector3.INF:
			continue
		var hue: Color = hues[cluster % hues.size()]
		var shards := rng.randi_range(4, 8)
		for s in shards:
			var tilt := Vector3(rng.randf_range(-0.55, 0.55), 0.0, rng.randf_range(-0.55, 0.55))
			var up := (Vector3.UP + tilt).normalized()
			var big := 1.0 if s == 0 else rng.randf_range(0.25, 0.65)
			var height := rng.randf_range(2.6, 5.6) * big
			var width := rng.randf_range(0.55, 0.95) * (0.5 + big * 0.5)
			var basis := Basis(Quaternion(Vector3.UP, up)) * Basis.from_scale(Vector3(width, height, width))
			var pos := g + Vector3(rng.randf_range(-1.1, 1.1), -0.15, rng.randf_range(-1.1, 1.1)) * (0.0 if s == 0 else 1.0)
			tr.append(Transform3D(basis, pos))
			col.append(hue.lerp(Color.WHITE, rng.randf_range(0.0, 0.25)))
		if light_spots.size() < 6:
			light_spots.append(g + Vector3(0.0, 1.6, 0.0))
			var l := OmniLight3D.new()
			l.name = "LuzCristal"
			l.position = g + Vector3(0.0, 1.8, 0.0)
			l.light_color = hue.lerp(Color.WHITE, 0.3)
			l.light_energy = 1.6
			l.omni_range = 12.0
			l.shadow_enabled = false
			root.add_child(l)
	_emit(root, mesh, tr, col, "AglomeradosCristal")


# ----------------------------------------------------------- tubos abissais
static func _tube_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 8
	var sides := 6
	for r in rings:
		var t0 := float(r) / rings
		var t1 := float(r + 1) / rings
		var r0 := lerpf(0.16, 0.07, t0)
		var r1 := lerpf(0.16, 0.07, t1)
		for i in sides:
			var a0 := float(i) * TAU / sides
			var a1 := float(i + 1) * TAU / sides
			var p00 := Vector3(cos(a0) * r0, t0, sin(a0) * r0)
			var p10 := Vector3(cos(a1) * r0, t0, sin(a1) * r0)
			var p01 := Vector3(cos(a0) * r1, t1, sin(a0) * r1)
			var p11 := Vector3(cos(a1) * r1, t1, sin(a1) * r1)
			for v in [[p00, t0], [p10, t0], [p11, t1], [p00, t0], [p11, t1], [p01, t1]]:
				st.set_uv(Vector2(0.5, v[1]))
				st.add_vertex(v[0])
	# Pluma luminosa na ponta
	for f in 5:
		var a := float(f) * TAU / 5.0
		var d := Vector3(cos(a), 0.0, sin(a))
		var c := Vector3(0, 1.0, 0)
		for v in [c, c + d * 0.28 + Vector3.UP * 0.16, c + Vector3(-d.z, 0, d.x) * 0.06 + d * 0.1 + Vector3.UP * 0.05]:
			st.set_uv(Vector2(0.5, 1.0))
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


static func _tube_worms(root: Node3D, ground: Callable, rng: RandomNumberGenerator) -> void:
	var mesh := _tube_mesh()
	mesh.surface_set_material(0, _material(0.35, 1.2, 1.5, Color(1.0, 0.25, 0.35), 0.05, 2.6, 0.35, 0.0, 1.6))
	var tr: Array[Transform3D] = []
	var col: Array[Color] = []
	var hues := [Color(0.62, 0.18, 0.30), Color(0.45, 0.20, 0.55), Color(0.78, 0.34, 0.22)]
	for field in 18:
		var c := Vector2(rng.randf_range(48.0, 98.0), rng.randf_range(-58.0, 58.0))
		for n in 12:
			var g := _sample(ground, c.x + rng.randf_range(-4.0, 4.0), c.y + rng.randf_range(-4.0, 4.0), 20.0)
			if g == Vector3.INF:
				continue
			var h := rng.randf_range(1.2, 3.4)
			var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled_local(Vector3(1.0, h, 1.0) * Vector3(rng.randf_range(0.8, 1.5), 1.0, rng.randf_range(0.8, 1.5)))
			tr.append(Transform3D(b, g - Vector3.UP * 0.1))
			col.append(hues[field % hues.size()])
	_emit(root, mesh, tr, col, "TubosAbissais")


# ------------------------------------------------------------ orbes pulsantes
static func _glow_orbs(root: Node3D, ground: Callable, rng: RandomNumberGenerator) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 10
	sphere.rings = 5
	var m := _material(0.0, 1.0, 1.0, Color(0.55, 0.45, 1.0), 1.1, 0.9, 0.2, 0.0, 1.0)
	sphere.material = m
	# SphereMesh: UV.y 0..1 de cima a baixo; inverte no shader via cor mais clara
	var tr: Array[Transform3D] = []
	var col: Array[Color] = []
	for n in 46:
		var x := rng.randf_range(44.0, 98.0)
		var z := rng.randf_range(-58.0, 58.0)
		var g := _sample(ground, x, z, 20.0)
		if g == Vector3.INF:
			continue
		var s := rng.randf_range(0.35, 1.0)
		tr.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s), g + Vector3(0, s * 0.35, 0)))
		col.append([Color(0.55, 0.40, 1.0), Color(0.30, 0.65, 1.0), Color(0.95, 0.35, 0.75)][n % 3])
	_emit(root, sphere, tr, col, "OrbesAbissais")
