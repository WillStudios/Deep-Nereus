class_name ModuloEden
extends Node3D
## Módulos de pesquisa colocáveis, com colisão e materiais compartilhados por peça.

const HABITAT := 0
const AQUARIO := 1
const LUMINARIA := 2
const NAMES := ["Abrigo de pesquisa", "Aquário de amostras", "Luminária"]
const COSTS := [{&"ferro": 4, &"cobre": 2}, {&"cristal": 2, &"ferro": 2}, {&"cobre": 1, &"gel_bioluminescente": 1}]
const SIZES := [Vector3(6, 3.8, 6), Vector3(2.6, 2.4, 2.6), Vector3(1.0, 3.0, 1.0)]

var kind := HABITAT
var _display_fish: Node3D
var _phase := 0.0
var _solid: StaticBody3D
var _shell: StandardMaterial3D
var _trim: StandardMaterial3D
var _glow: StandardMaterial3D

func _ready() -> void:
	_solid = StaticBody3D.new()
	add_child(_solid)
	_shell = _material(Color(0.17, 0.29, 0.32), false)
	_trim = _material(Color(0.82, 0.33, 0.12), false)
	_glow = _material(Color(0.20, 0.88, 0.76), true)
	match kind:
		HABITAT:
			add_to_group(&"deep_built_habitat")
			_habitat()
		AQUARIO: _aquarium()
		LUMINARIA: _lamp()

func _material(color: Color, glow: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.6
	m.metallic = 0.22
	if glow:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 1.4
	return m

func _box(size: Vector3, pos: Vector3, mat: Material, solid := false, angle := 0.0) -> void:
	var box := BoxMesh.new()
	box.size = size
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	mesh.material_override = mat
	mesh.position = pos
	mesh.rotation.y = angle
	add_child(mesh)
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position = pos
		col.rotation.y = angle
		_solid.add_child(col)

func _habitat() -> void:
	_box(Vector3(5.7, 0.20, 5.7), Vector3(0, 0.05, 0), _shell, true)
	_box(Vector3(5.7, 0.18, 5.7), Vector3(0, 3.65, 0), _shell, true)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.18, 3.5, 5.7), Vector3(side * 2.76, 1.85, 0), _shell, true)
		_box(Vector3(1.85, 3.5, 0.18), Vector3(side * 1.93, 1.85, 2.76), _shell, true)
		_box(Vector3(0.10, 2.6, 0.10), Vector3(side * 0.96, 1.48, 2.76), _trim)
		_box(Vector3(0.05, 0.10, 5.1), Vector3(side * 2.64, 3.25, 0), _glow)
	_box(Vector3(5.7, 3.5, 0.18), Vector3(0, 1.85, -2.76), _shell, true)
	_box(Vector3(2.1, 0.65, 0.18), Vector3(0, 3.27, 2.76), _shell, true)
	_box(Vector3(1.8, 0.06, 0.13), Vector3(0, 2.91, 2.65), _glow)
	_box(Vector3(1.3, 0.70, 0.65), Vector3(0, 0.5, -2.12), _trim, true)
	_box(Vector3(1.1, 0.07, 0.55), Vector3(0, 0.88, -2.12), _glow)
	_add_light(Vector3(0, 3.25, 0), 3.0, 8.0)
	# Campo na entrada do abrigo de pesquisa.
	var field := StandardMaterial3D.new()
	field.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	field.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	field.albedo_color = Color(0.15, 0.74, 0.72, 0.12)
	field.cull_mode = BaseMaterial3D.CULL_DISABLED
	_box(Vector3(1.8, 2.65, 0.015), Vector3(0, 1.52, 2.76), field)

func _aquarium() -> void:
	_box(Vector3(2.5, 0.45, 2.5), Vector3(0, 0.22, 0), _shell, true)
	_box(Vector3(2.5, 0.18, 2.5), Vector3(0, 2.28, 0), _trim, true)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.12, 0.64, 0.67, 0.24)
	glass.roughness = 0.18
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.035, 1.65, 2.3), Vector3(side * 1.14, 1.32, 0), glass)
		_box(Vector3(2.3, 1.65, 0.035), Vector3(0, 1.32, side * 1.14), glass)
	_display_fish = Node3D.new()
	_display_fish.position.y = 1.35
	add_child(_display_fish)
	var fish := SphereMesh.new()
	fish.radius = 0.5
	fish.height = 1
	var model := MeshInstance3D.new()
	model.mesh = fish
	model.scale = Vector3(0.88, 0.31, 0.27)
	model.material_override = _glow
	_display_fish.add_child(model)
	_add_light(Vector3(0, 2.04, 0), 1.5, 4.0)

func _lamp() -> void:
	_box(Vector3(0.85, 0.2, 0.85), Vector3(0, 0.1, 0), _shell, true)
	_box(Vector3(0.18, 2.6, 0.18), Vector3(0, 1.4, 0), _trim, true)
	_box(Vector3(0.85, 0.25, 0.85), Vector3(0, 2.75, 0), _glow)
	_add_light(Vector3(0, 2.58, 0), 3.0, 12.0)

func _add_light(pos: Vector3, energy: float, radius: float) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = Color(0.50, 0.90, 0.86)
	light.light_energy = energy
	light.omni_range = radius
	add_child(light)

func _process(delta: float) -> void:
	if _display_fish != null:
		_phase += delta
		_display_fish.position.x = sin(_phase * 1.4) * 0.65
		_display_fish.position.z = cos(_phase * 1.4) * 0.55
		_display_fish.rotation.y = -_phase * 1.4

func breathable_at(world_pos: Vector3) -> bool:
	if kind != HABITAT:
		return false
	var p := to_local(world_pos)
	return absf(p.x) < 2.55 and absf(p.z) < 2.55 and p.y > 0.2 and p.y < 3.5
