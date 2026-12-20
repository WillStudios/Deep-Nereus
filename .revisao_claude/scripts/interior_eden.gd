extends Node3D
## Cabine modular. A abertura frontal fica alinhada à escotilha em Z positivo.

var _wall: StandardMaterial3D
var _trim: StandardMaterial3D
var _floor: StandardMaterial3D
var _light: StandardMaterial3D
var _solid: StaticBody3D

func _ready() -> void:
	name = "CabineEDEN"
	_wall = _mat(Color(0.19, 0.28, 0.32), 0.78, 0.08)
	_trim = _mat(Color(0.24, 0.32, 0.34), 0.53, 0.45)
	_floor = _mat(Color(0.075, 0.10, 0.12), 0.86, 0.18)
	_light = _mat(Color(0.30, 0.78, 0.72), 0.45, 0.08)
	_light.emission_enabled = true
	_light.emission = Color(0.18, 0.70, 0.62)
	_light.emission_energy_multiplier = 0.8
	_solid = StaticBody3D.new()
	_solid.name = "ColisaoCabineModular"
	_solid.add_to_group("cabine_estrutura")
	add_child(_solid)
	var disk := CylinderMesh.new()
	disk.top_radius = 3.85
	disk.bottom_radius = 3.85
	disk.height = 0.12
	var deck := MeshInstance3D.new()
	deck.mesh = disk
	deck.material_override = _floor
	deck.position.y = 1.69
	add_child(deck)
	_collision(Vector3(6.0, 0.12, 6.0), Vector3(0, 1.69, 0))
	var roof := CylinderMesh.new()
	roof.top_radius = 3.8
	roof.bottom_radius = 3.8
	roof.height = 0.12
	var ceiling := MeshInstance3D.new()
	ceiling.mesh = roof
	ceiling.material_override = _wall
	ceiling.position.y = 5.45
	add_child(ceiling)
	for i in 24:
		# Três painéis ficam abertos para o corredor.
		if i == 0 or i == 1 or i == 23:
			continue
		var angle := float(i) * TAU / 24.0
		var radial := Vector3(sin(angle), 0, cos(angle))
		var pos := radial * 3.50 + Vector3.UP * 3.58
		var rot := Vector3(0, angle, 0)
		_panel(Vector3(0.94, 3.70, 0.16), pos, rot, _wall, true)
		_panel(Vector3(0.96, 0.09, 0.20), radial * 3.39 + Vector3.UP * 2.0, rot, _trim)
		_panel(Vector3(0.82, 0.045, 0.05), radial * 3.37 + Vector3.UP * 4.95, rot, _light)
	_panel(Vector3(2.65, 0.12, 1.8), Vector3(0, 1.69, 4.17), Vector3.ZERO, _floor, true)
	_panel(Vector3(0.15, 3.7, 1.85), Vector3(-1.30, 3.58, 4.17), Vector3.ZERO, _wall, true)
	_panel(Vector3(0.15, 3.7, 1.85), Vector3(1.30, 3.58, 4.17), Vector3.ZERO, _wall, true)
	_panel(Vector3(2.75, 1.55, 0.15), Vector3(0, 4.68, 3.5), Vector3.ZERO, _wall, true)
	_panel(Vector3(2.75, 0.12, 1.85), Vector3(0, 5.4, 4.17), Vector3.ZERO, _wall)
	for side: float in [-1.0, 1.0]:
		_panel(Vector3(0.05, 0.055, 1.7), Vector3(side * 1.19, 3.85, 4.18), Vector3.ZERO, _light)
	# Console de navegação voltado para o centro da cabine.
	_panel(Vector3(0.72, 1.05, 1.7), Vector3(-2.65, 2.30, 0), Vector3.ZERO, _trim, true)
	_panel(Vector3(0.12, 0.57, 1.38), Vector3(-2.23, 2.75, 0), Vector3.ZERO, _floor)
	_panel(Vector3(0.035, 0.42, 1.20), Vector3(-2.15, 2.75, 0), Vector3.ZERO, _light)
	for i in 3:
		var z := -1.15 + float(i) * 1.15
		_panel(Vector3(0.78, 1.35, 0.86), Vector3(2.55, 2.43, z), Vector3.ZERO, _trim, true)
		_panel(Vector3(0.04, 0.08, 0.36), Vector3(2.13, 2.75, z), Vector3.ZERO, _light)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 4.9, 0)
	lamp.light_color = Color(0.65, 0.87, 0.84)
	lamp.light_energy = 5.0
	lamp.omni_range = 10.0
	lamp.shadow_enabled = false
	add_child(lamp)
	for x: float in [-2.2, 2.2]:
		var fill := OmniLight3D.new()
		fill.position = Vector3(x, 3.9, 0)
		fill.light_color = Color(0.66, 0.87, 0.92)
		fill.light_energy = 3.0
		fill.omni_range = 6.0
		fill.shadow_enabled = false
		add_child(fill)

func _mat(color: Color, rough: float, metal: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	mat.metallic = metal
	return mat

func _panel(size: Vector3, pos: Vector3, rot: Vector3, mat: Material, solid: bool = false) -> void:
	var box := BoxMesh.new()
	box.size = size
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	mesh.material_override = mat
	mesh.position = pos
	mesh.rotation = rot
	add_child(mesh)
	if solid:
		_collision(size, pos, rot)

func _collision(size: Vector3, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = pos
	collision.rotation = rot
	_solid.add_child(collision)
