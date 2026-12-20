class_name PredatorAngler
extends Node3D
## Etapa 6 — Peixe-Lanterna (peixe-lanterna.obj) na zona de cristais.
## Patrulha com isca branca acesa balançando; se o jogador chegar a < 8m,
## acelera na direção dele com a boca abrindo e dentes à mostra; desiste na luz rasa (< 18m).
## Nunca atravessa o terreno (raycast contínuo suave contra o Trimesh).

const DETECT_RANGE := 8.0
const SHALLOW_SAFE_DEPTH := 18.0
const PATROL_SPEED := 2.4
const CHASE_SPEED := 6.8

var use_goblin_shark := false
var home_pos := Vector3.ZERO
var patrol_radius := 14.0

var _body_mesh: Node3D
var _solid_body: AnimatableBody3D
var _jaw_pivot: Node3D
var _lure_pivot: Node3D
var _lure_light: OmniLight3D
var _eye_mat: StandardMaterial3D
var _player: DeepPlayer
var _t := 0.0
var _chasing := false
var _hit_cooldown := 0.0
var _ground_y := -65.0
var _ground_timer := 0.0


func _ready() -> void:
	add_to_group(&"deep_predator")
	home_pos = global_position
	_ground_y = global_position.y - 6.0
	_build_visual()
	var marine := preload("res://scripts/marine_model.gd")
	_solid_body = marine.make_body(self)
	if use_goblin_shark:
		marine.sphere(_solid_body, Vector3(0, 0, -0.8), 0.65)
		marine.sphere(_solid_body, Vector3.ZERO, 0.72)
		marine.sphere(_solid_body, Vector3(0, 0, 0.9), 0.53)
		marine.sphere(_solid_body, Vector3(0, 0, 1.65), 0.34)
	else:
		marine.sphere(_solid_body, Vector3(0, -0.1, -0.35), 0.92)
		marine.sphere(_solid_body, Vector3(0, 0, 0.55), 0.65)


func _build_visual() -> void:
	var path := "res://assets/models/marine_cc0/goblin-shark.glb" if use_goblin_shark else "res://assets/models/marine_cc0/anglerfish.glb"
	_body_mesh = preload("res://scripts/marine_model.gd").make(path, 4.8 if use_goblin_shark else 3.5, PI)
	if _body_mesh != null:
		_body_mesh.name = "ModeloPredador"
		add_child(_body_mesh)
		preload("res://scripts/marine_model.gd").enable_swim(_body_mesh, 2)
	if not use_goblin_shark:
		# A isca já faz parte do modelo. A luz ilumina a água ao redor dela.
		_lure_pivot = Node3D.new()
		_lure_pivot.position = Vector3(0.0, 1.05, -0.75)
		add_child(_lure_pivot)
		_lure_light = OmniLight3D.new()
		_lure_light.light_color = Color(0.72, 0.94, 1.0)
		_lure_light.light_energy = 2.6
		_lure_light.omni_range = 12.0
		_lure_pivot.add_child(_lure_light)


func _sample_ground_y(x: float, z: float) -> float:
	return preload("res://scripts/marine_model.gd").ground_y(self, x, z, _ground_y)


func _physics_process(delta: float) -> void:
	_t += delta
	_hit_cooldown = maxf(_hit_cooldown - delta, 0.0)
	if _player == null or not is_instance_valid(_player):
		var root := get_tree().current_scene
		if root != null:
			_player = root.get_node_or_null("Jogador") as DeepPlayer

	_ground_timer -= delta
	if _ground_timer <= 0.0:
		_ground_timer = 0.30
		_ground_y = _sample_ground_y(global_position.x, global_position.z)

	var player_in_shallow := _player == null or _player.inside_capsule or _player.depth_m < SHALLOW_SAFE_DEPTH
	var dist := global_position.distance_to(_player.global_position) if _player != null else 999.0

	if not player_in_shallow and dist < DETECT_RANGE:
		_chasing = true
	elif player_in_shallow or dist > 22.0:
		_chasing = false

	var swim_freq := 7.5 if _chasing else 2.6
	var swim_amp := 0.17 if _chasing else 0.07
	if _lure_pivot != null:
		_lure_pivot.rotation.y = sin(_t * swim_freq * 0.85) * (0.34 if _chasing else 0.22)
		_lure_pivot.rotation.x = cos(_t * swim_freq * 0.65) * 0.14
	if _lure_light != null:
		_lure_light.light_energy = (3.6 + sin(_t * 9.0) * 0.6) if _chasing else (2.4 + sin(_t * 2.2) * 0.3)
	if _eye_mat != null:
		_eye_mat.emission = Color(1.0, 0.28, 0.22) if _chasing else Color(1.0, 0.85, 0.25)
		_eye_mat.emission_energy_multiplier = 5.4 if _chasing else 3.2
	if _jaw_pivot != null:
		# Boca abre suavemente mostrando os dentes durante a perseguição!
		var jaw_target := (0.62 + sin(_t * 10.0) * 0.10) if _chasing else 0.06
		_jaw_pivot.rotation.x = lerpf(_jaw_pivot.rotation.x, jaw_target, clampf(6.5 * delta, 0.0, 1.0))
		_jaw_pivot.visible = _chasing or _jaw_pivot.rotation.x > 0.10
	if _body_mesh != null:
		_body_mesh.rotation.y = sin(_t * swim_freq) * swim_amp
		_body_mesh.rotation.z = cos(_t * swim_freq) * (swim_amp * 0.45)
		_body_mesh.rotation.x = lerpf(_body_mesh.rotation.x, -0.14 if _chasing else 0.0, clampf(4.0 * delta, 0.0, 1.0))

	var target := home_pos
	var speed := PATROL_SPEED
	if _chasing and _player != null:
		target = _player.global_position
		speed = CHASE_SPEED
		if dist < 2.1 and _hit_cooldown <= 0.0:
			_hit_cooldown = 2.5
			_player.oxygen = maxf(_player.oxygen - 14.0, 0.0)
			Inventory.notify.emit("Peixe-Lanterna atacou! Fuja para a luz rasa!", Color(1.0, 0.42, 0.35))
	else:
		var ang := _t * 0.28
		target = home_pos + Vector3(cos(ang) * patrol_radius, sin(_t * 0.7) * 2.5, sin(ang) * patrol_radius)

	target.y = minf(maxf(target.y, _ground_y + 2.2), -16.5)

	var to_target := target - global_position
	if to_target.length_squared() > 0.04:
		var dir := to_target.normalized()
		# Desvio de obstáculos (pedras, destroços, cápsula) para nunca atravessar nem ficar preso.
		var world := get_world_3d()
		if world != null and world.direct_space_state != null:
			var rq := PhysicsRayQueryParameters3D.create(global_position, global_position + dir * 2.6, 1)
			rq.collide_with_areas = false
			rq.collide_with_bodies = true
			var excluded: Array[RID] = []
			if _solid_body != null:
				excluded.append(_solid_body.get_rid())
			if _player != null:
				excluded.append(_player.get_rid())
			rq.exclude = excluded
			var rhit := world.direct_space_state.intersect_ray(rq)
			if not rhit.is_empty():
				var n: Vector3 = rhit["normal"]
				dir = (dir + n * 1.4 + Vector3.UP * 0.35).normalized()
		preload("res://scripts/marine_model.gd").swim_move(self, _solid_body, dir * speed * delta)
		var desired_yaw := atan2(-dir.x, -dir.z)
		rotation.y = lerp_angle(rotation.y, desired_yaw, clampf(4.0 * delta, 0.0, 1.0))
