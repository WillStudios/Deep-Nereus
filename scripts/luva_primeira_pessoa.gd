extends RefCounted
## Luva e antebraço em escala de câmera, com peças separadas para a animação.

static func build() -> Node3D:
	var hand := Node3D.new()
	hand.name = "MalhaBraco"
	var suit := _material(Color(0.075, 0.15, 0.18), 0.78, 0.05)
	var rubber := _material(Color(0.035, 0.055, 0.065), 0.86, 0.02)
	var plate := _material(Color(0.18, 0.27, 0.29), 0.46, 0.35)
	var trim := _material(Color(0.78, 0.32, 0.10), 0.53, 0.25)
	var glow := _material(Color(0.16, 0.72, 0.65), 0.35, 0.1)
	glow.emission_enabled = true
	glow.emission = Color(0.10, 0.55, 0.45)
	glow.emission_energy_multiplier = 0.65
	_segment(hand, Vector3(0, -0.02, 0.11), Vector3(0, -0.06, 0.48), 0.072, 0.095, suit)
	_segment(hand, Vector3(0, -0.02, 0.075), Vector3(0, -0.025, 0.13), 0.075, 0.08, trim)
	_segment(hand, Vector3(0, -0.02, 0.065), Vector3(0, -0.02, 0.085), 0.077, 0.077, rubber)
	_oval(hand, Vector3(0, 0, -0.025), Vector3(0.145, 0.067, 0.18), rubber)
	_oval(hand, Vector3(0, 0.024, -0.045), Vector3(0.13, 0.038, 0.13), plate)
	for i in 4:
		var x := (float(i) - 1.5) * 0.034
		var length := [0.080, 0.095, 0.09, 0.073][i] as float
		var root := Vector3(x, 0.0, -0.09)
		var joint := Vector3(x * 1.08, -0.003, -0.09 - length * 0.58)
		var tip := Vector3(x * 1.08, -0.024, -0.09 - length)
		_segment(hand, root, joint, 0.018, 0.016, rubber)
		_segment(hand, joint, tip, 0.016, 0.013, rubber)
		_oval(hand, root + Vector3.UP * 0.028, Vector3(0.031, 0.022, 0.039), plate)
		_oval(hand, tip, Vector3.ONE * 0.026, rubber)
	_segment(hand, Vector3(-0.061, 0, 0.01), Vector3(-0.102, -0.014, -0.045), 0.025, 0.019, rubber)
	_segment(hand, Vector3(-0.102, -0.014, -0.045), Vector3(-0.09, -0.03, -0.077), 0.019, 0.015, rubber)
	_box(hand, Vector3(0, 0.048, 0.092), Vector3(0.087, 0.028, 0.08), plate)
	_box(hand, Vector3(0, 0.064, 0.092), Vector3(0.062, 0.007, 0.052), glow)
	for i in 3:
		_segment(hand, Vector3(0, -0.035, 0.18 + i * 0.055), Vector3(0, -0.038, 0.19 + i * 0.055),
			0.079 + i * 0.003, 0.079 + i * 0.003, rubber)
	return hand

static func _material(color: Color, rough: float, metal: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	mat.metallic = metal
	return mat

static func _add(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = pos
	part.material_override = mat
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

static func _segment(parent: Node3D, a: Vector3, b: Vector3, r0: float, r1: float, mat: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = r0
	mesh.top_radius = r1
	mesh.height = a.distance_to(b)
	mesh.radial_segments = 14
	var part := _add(parent, mesh, (a + b) * 0.5, mat)
	part.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))

static func _oval(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 16
	mesh.rings = 8
	var part := _add(parent, mesh, pos, mat)
	part.scale = size

static func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_add(parent, mesh, pos, mat)
