extends RefCounted
## Malhas de rocha irregulares, com faces planas e volumes compartilhados.

static func make(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var rings: Array[PackedVector3Array] = []
	var sides := 9
	for row in 5:
		var points := PackedVector3Array()
		var h := -1.0 + float(row) * 0.5
		var radius := [0.54, 0.94, 1.0, 0.80, 0.38][row] as float
		var lean := Vector2(rng.randf_range(-0.22, 0.22), rng.randf_range(-0.22, 0.22)) * float(row) / 4.0
		for i in sides:
			var angle := TAU * float(i) / sides + float(row % 2) * 0.16
			var r := radius * rng.randf_range(0.88, 1.10)
			points.append(Vector3(cos(angle) * r + lean.x, h + rng.randf_range(-0.07, 0.07), sin(angle) * r + lean.y))
		rings.append(points)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for row in 4:
		for i in sides:
			var j := (i + 1) % sides
			# Ordem horária vista de fora.
			_tri(st, rings[row][i], rings[row + 1][i], rings[row + 1][j])
			_tri(st, rings[row][i], rings[row + 1][j], rings[row][j])
	for i in sides:
		var j := (i + 1) % sides
		_tri(st, rings[4][i], Vector3(0, 1.03, 0), rings[4][j])
		_tri(st, rings[0][j], Vector3(0, -1.03, 0), rings[0][i])
	st.generate_normals()
	return st.commit()

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(b)

static func material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/rocha_abissal.gdshader")
	mat.set_shader_parameter("rock_tex", preload("res://assets/mapa/texturas/rocha_albedo.webp"))
	mat.set_shader_parameter("rock_normal", preload("res://assets/mapa/texturas/rocha_normal.webp"))
	return mat
