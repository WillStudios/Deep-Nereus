extends RefCounted
## Detalhes de recife agrupados em MultiMeshes para reduzir draw calls.

static var _caustic: ShaderMaterial

static func add_caustics(root: Node) -> void:
	if _caustic == null:
		_caustic = ShaderMaterial.new()
		_caustic.shader = preload("res://shaders/causticas_deep.gdshader")
	if root is MeshInstance3D:
		var mesh := root as MeshInstance3D
		if mesh.material_overlay == null:
			mesh.material_overlay = _caustic
	for child in root.get_children():
		add_caustics(child)

static func make_gardens(parent: Node3D, ground: Callable) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 72841
	var branches: Array[Transform3D] = []
	var tips: Array[Transform3D] = []
	var fans: Array[Transform3D] = []
	var fan_colors: Array[Color] = []
	var colors: Array[Color] = []
	var tip_colors: Array[Color] = []
	var palette := [Color(0.88, 0.28, 0.34), Color(0.98, 0.55, 0.22),
		Color(0.32, 0.64, 0.72), Color(0.64, 0.34, 0.78)]
	for patch in 52:
		var center := Vector2(rng.randf_range(-88.0, 25.0), rng.randf_range(-40.0, 40.0))
		if patch < 18:
			var bearing := float(patch) * TAU / 18.0
			center = Vector2(-75.0, 0.0) + Vector2(cos(bearing), sin(bearing)) * rng.randf_range(11.0, 24.0)
		var color: Color = palette[patch % palette.size()]
		for plant in 3:
			var x := center.x + rng.randf_range(-2.5, 2.5)
			var z := center.y + rng.randf_range(-2.5, 2.5)
			# A mesma amostragem do terreno usada pelo populador.
			var base: Vector3 = ground.call(x, z)
			if base.y > -2.0:
				continue
			var height := rng.randf_range(0.9, 2.25)
			if plant == 0:
				var fan_basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled_local(Vector3.ONE * height)
				fans.append(Transform3D(fan_basis, base))
				fan_colors.append(color.lerp(Color(0.96, 0.48, 0.34), 0.3))
			var top := base + Vector3(rng.randf_range(-0.18, 0.18), height * 0.62, 0.0)
			_add_branch(branches, colors, base - Vector3.UP * 0.08, top, height * 0.09, color)
			for arm in 4:
				var angle := float(arm) * TAU / 4.0 + rng.randf_range(-0.35, 0.35)
				var out := Vector3(cos(angle), 0.0, sin(angle))
				var elbow := top + out * height * 0.27 + Vector3.UP * height * 0.18
				var end := elbow + out * height * 0.10 + Vector3.UP * height * rng.randf_range(0.18, 0.39)
				_add_branch(branches, colors, top - Vector3.UP * height * 0.20, elbow, height * 0.052, color)
				_add_branch(branches, colors, elbow, end, height * 0.035, color)
				tips.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * height * 0.063), end))
				tip_colors.append(color.lerp(Color(0.65, 0.95, 0.86), 0.38))
	var stem := CylinderMesh.new()
	stem.top_radius = 0.72
	stem.bottom_radius = 1.0
	stem.height = 1.0
	stem.radial_segments = 7
	stem.rings = 1
	var stem_mat := StandardMaterial3D.new()
	stem_mat.vertex_color_use_as_albedo = true
	stem_mat.roughness = 0.68
	stem.material = stem_mat
	_batch(parent, stem, branches, colors, "CoraisRamificados")
	var bead := SphereMesh.new()
	bead.radius = 1.0
	bead.height = 2.0
	bead.radial_segments = 8
	bead.rings = 4
	var glow := StandardMaterial3D.new()
	glow.vertex_color_use_as_albedo = true
	glow.emission_enabled = true
	glow.emission = Color(0.14, 0.36, 0.30)
	glow.emission_energy_multiplier = 0.35
	bead.material = glow
	_batch(parent, bead, tips, tip_colors, "PontasBioluminescentes")
	_batch(parent, _fan_mesh(), fans, fan_colors, "CoraisLeque")
	_make_kelp(parent, ground, rng)
	_make_light_shafts(parent)

static func _make_light_shafts(parent: Node3D) -> void:
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.65
	shaft.bottom_radius = 2.0
	shaft.height = 19.0
	shaft.radial_segments = 16
	shaft.cap_top = false
	shaft.cap_bottom = false
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/raios_subaquaticos.gdshader")
	shaft.material = mat
	for i in 12:
		var ray := MeshInstance3D.new()
		ray.mesh = shaft
		var angle := float(i) * TAU / 12.0
		ray.position = Vector3(-75.0 + cos(angle) * 22.0, -10.0, sin(angle) * 22.0)
		ray.rotation.z = -0.22
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(ray)

static func _make_kelp(parent: Node3D, ground: Callable, rng: RandomNumberGenerator) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for leaf in 8:
		var angle := float(leaf) * TAU / 8.0
		var radial := Vector3(cos(angle), 0.0, sin(angle))
		var lateral := Vector3(-sin(angle), 0.0, cos(angle))
		var height := 1.7 + float(leaf % 4) * 0.48
		for segment in 9:
			var t0 := float(segment) / 9.0
			var t1 := float(segment + 1) / 9.0
			for corner in [Vector2(0, t0), Vector2(1, t0), Vector2(1, t1),
					Vector2(0, t0), Vector2(1, t1), Vector2(0, t1)]:
				var t: float = corner.y
				var width := maxf(0.005, sin(PI * t) * 0.22)
				var p := radial * (t * t * 0.88) + Vector3.UP * t * height
				p += lateral * (corner.x * 2.0 - 1.0) * width
				surface.set_uv(corner)
				surface.add_vertex(p)
	surface.generate_normals()
	var mesh := surface.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/algas_bioluminescentes.gdshader")
	mesh.surface_set_material(0, mat)
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var shades := [Color(0.12, 0.78, 0.53), Color(0.16, 0.66, 0.83), Color(0.59, 0.35, 0.88)]
	for grove in 24:
		var center := Vector2(rng.randf_range(-95.0, 38.0), rng.randf_range(-43.0, 43.0))
		if grove < 10:
			var angle := float(grove) * TAU / 10.0
			center = Vector2(-75, 0) + Vector2(cos(angle), sin(angle)) * rng.randf_range(15, 28)
		for plant in 5:
			var base: Vector3 = ground.call(center.x + rng.randf_range(-3, 3), center.y + rng.randf_range(-3, 3))
			if base.y > -4.0:
				continue
			var basis := Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled_local(Vector3.ONE * rng.randf_range(0.7, 1.5))
			transforms.append(Transform3D(basis, base - Vector3.UP * 0.08))
			colors.append(shades[grove % shades.size()])
	_batch(parent, mesh, transforms, colors, "AlgasBioluminescentes")

static func _fan_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ray in 11:
		var angle := lerpf(-1.08, 1.08, float(ray) / 10.0)
		var tip := Vector3(sin(angle) * 0.72, cos(angle) * 1.12, sin(angle * 2.0) * 0.09)
		var mid := tip * 0.55 + Vector3(0.0, 0.04, 0.06)
		for pair in [[Vector3.ZERO, mid], [mid, tip]]:
			var a: Vector3 = pair[0]
			var b: Vector3 = pair[1]
			var side := Vector3(0.018, 0.0, 0.012)
			for vertex in [a - side, a + side, b + side * 0.4, a - side, b + side * 0.4, b - side * 0.4]:
				surface.add_vertex(vertex)
	surface.generate_normals()
	var mesh := surface.commit()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.75
	material.emission_enabled = true
	material.emission = Color(0.16, 0.06, 0.04)
	material.emission_energy_multiplier = 0.25
	mesh.surface_set_material(0, material)
	return mesh

static func _add_branch(transforms: Array[Transform3D], colors: Array[Color], a: Vector3, b: Vector3, radius: float, color: Color) -> void:
	var direction := b - a
	var basis := Basis(Quaternion(Vector3.UP, direction.normalized()))
	basis = basis.scaled_local(Vector3(radius, direction.length(), radius))
	transforms.append(Transform3D(basis, (a + b) * 0.5))
	colors.append(color)

static func _batch(parent: Node3D, mesh: Mesh, transforms: Array[Transform3D], colors: Array[Color], label: String) -> void:
	var data := MultiMesh.new()
	data.transform_format = MultiMesh.TRANSFORM_3D
	data.use_colors = true
	data.mesh = mesh
	data.instance_count = transforms.size()
	for i in transforms.size():
		data.set_instance_transform(i, transforms[i])
		data.set_instance_color(i, colors[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = label
	instance.multimesh = data
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
