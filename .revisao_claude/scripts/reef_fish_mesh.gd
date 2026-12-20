extends RefCounted
## Peixe do recife com corpo arredondado, nadadeiras e olhos dos dois lados.

static var _body_cache: ArrayMesh
static var _materials: Dictionary = {}
static var _fins: Dictionary = {}
static var _eyes: Dictionary = {}

static func make() -> Node3D:
	var fish := Node3D.new()
	fish.rotation.y = -PI * 0.5
	fish.scale = Vector3.ONE * 0.47
	var skin := Node3D.new()
	fish.add_child(skin)
	var body := MeshInstance3D.new()
	body.name = "geometry_0"
	body.mesh = _body_mesh()
	body.material_override = _material("Reef fish | jade", Color(0.47, 0.77, 0.69), 0.48)
	# A rotina de materiais trabalha com materiais por superfície.
	body.mesh.surface_set_material(0, body.material_override)
	body.material_override = null
	skin.add_child(body)
	var fins := _material("Fish markings | pale seafoam", Color(0.66, 0.86, 0.75), 0.52)
	_add_fin(skin, [Vector3(-0.79, 0, 0), Vector3(-1.34, 0.43, 0), Vector3(-1.22, 0, 0), Vector3(-1.34, -0.43, 0)], fins)
	_add_fin(skin, [Vector3(-0.75, 0.10, 0), Vector3(-0.57, 0.46, 0), Vector3(-0.20, 0.61, 0), Vector3(0.18, 0.49, 0), Vector3(0.48, 0.29, 0)], fins)
	_add_fin(skin, [Vector3(-0.68, -0.10, 0), Vector3(-0.45, -0.45, 0), Vector3(-0.08, -0.48, 0), Vector3(0.19, -0.32, 0)], fins)
	for side in [-1.0, 1.0]:
		_add_fin(skin, [Vector3(0.30, -0.03, side * 0.23), Vector3(-0.20, -0.27, side * 0.43), Vector3(-0.28, -0.09, side * 0.39)], fins)
		_eye(fish, Vector3(0.59, 0.085, side * 0.205), 0.103, Color(0.84, 0.60, 0.20))
		_eye(fish, Vector3(0.606, 0.088, side * 0.271), 0.064, Color(0.018, 0.035, 0.043))
		_eye(fish, Vector3(0.626, 0.114, side * 0.312), 0.018, Color(0.75, 0.98, 0.94))
	preload("res://scripts/marine_model.gd").enable_swim(skin, 6)
	return fish

static func _material(label: String, color: Color, roughness: float) -> StandardMaterial3D:
	var key := label + str(color) + str(roughness)
	if _materials.has(key):
		return _materials[key]
	var mat := StandardMaterial3D.new()
	mat.resource_name = label
	mat.albedo_color = color
	mat.roughness = roughness
	_materials[key] = mat
	return mat

static func _profile(t: float) -> Vector2:
	var fullness := pow(maxf(sin(PI * clampf(t, 0.0, 1.0)), 0.001), 0.72)
	return Vector2(0.38 * fullness * lerpf(0.72, 1.17, t) + 0.025 * (1.0 - t), 0.245 * fullness + 0.018 * (1.0 - t))

static func _point(t: float, a: float) -> Vector3:
	var radius := _profile(t)
	return Vector3(lerpf(-0.93, 0.90, t), cos(a) * radius.x, sin(a) * radius.y)

static func _body_mesh() -> ArrayMesh:
	if _body_cache != null:
		return _body_cache
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 24
	var segments := 20
	for i in rings + 1:
		var t := float(i) / rings
		for j in segments:
			var a := TAU * float(j) / segments
			var tangent := _point(minf(t + 0.001, 1.0), a) - _point(maxf(t - 0.001, 0.0), a)
			var angular := _point(t, a + 0.001) - _point(t, a - 0.001)
			st.set_normal(angular.cross(tangent).normalized())
			st.add_vertex(_point(t, a))
	for i in rings:
		for j in segments:
			var a := i * segments + j
			var b := i * segments + (j + 1) % segments
			st.add_index(a)
			st.add_index(a + segments)
			st.add_index(b)
			st.add_index(b)
			st.add_index(a + segments)
			st.add_index(b + segments)
	_body_cache = st.commit()
	return _body_cache

static func _add_fin(parent: Node3D, outline: Array, material: StandardMaterial3D) -> void:
	var key := str(outline)
	if _fins.has(key):
		var cached := MeshInstance3D.new()
		cached.mesh = _fins[key]
		parent.add_child(cached)
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var curve := outline.duplicate()
	for step in 2:
		var rounded: Array = []
		for i in curve.size():
			var a: Vector3 = curve[i]
			var b: Vector3 = curve[(i + 1) % curve.size()]
			rounded.append(a.lerp(b, 0.25))
			rounded.append(a.lerp(b, 0.75))
		curve = rounded
	for i in range(1, curve.size() - 1):
		var a: Vector3 = curve[0]
		var b: Vector3 = curve[i]
		var c: Vector3 = curve[i + 1]
		var normal := (c - a).cross(b - a).normalized()
		for p: Vector3 in [a, b, c]:
			st.set_normal(normal)
			st.add_vertex(p)
		for p: Vector3 in [c, b, a]:
			st.set_normal(-normal)
			st.add_vertex(p)
	var mesh := st.commit()
	mesh.surface_set_material(0, material)
	_fins[key] = mesh
	var fin := MeshInstance3D.new()
	fin.mesh = mesh
	parent.add_child(fin)

static func _eye(parent: Node3D, pos: Vector3, radius: float, color: Color) -> void:
	var key := str(radius) + str(color)
	if not _eyes.has(key):
		var sphere := SphereMesh.new()
		sphere.radius = radius
		sphere.height = radius * 2.0
		sphere.radial_segments = 12
		sphere.rings = 6
		sphere.material = _material("Olho", color, 0.21)
		_eyes[key] = sphere
	var eye := MeshInstance3D.new()
	eye.mesh = _eyes[key]
	eye.position = pos
	parent.add_child(eye)
