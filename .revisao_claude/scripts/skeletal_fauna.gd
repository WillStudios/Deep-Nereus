class_name SkeletalFauna
extends Area3D
## Fauna com esqueleto animado (Quaternius Animated Fish Pack, CC0).
## Raia-manta, golfinho, tubarão, baleia e peixes de cardume. Cada espécie patrulha
## um circuito suave, mostra curiosidade pelo jogador, respeita fundo e superfície
## e se desliga (oculta e sem animação) quando fica longe da câmera.

enum Species { MANTA, GOLFINHO, TUBARAO, BALEIA, PEIXE_A, PEIXE_B, PEIXE_C }

const DIR := "res://assets/models/quaternius_fish/%s.fbx"
const DEFS := {
	Species.MANTA: {"file": "Manta_ray", "len": 4.6, "speed": 2.6, "id": &"manta", "name": "Raia-manta",
		"floor": 3.0, "ceil": 3.0, "cull": 170.0, "curious": true, "anim": 1.0},
	Species.GOLFINHO: {"file": "Dolphin", "len": 2.7, "speed": 5.2, "id": &"golfinho", "name": "Golfinho",
		"floor": 3.0, "ceil": 1.2, "cull": 170.0, "curious": true, "anim": 1.0, "leap": true},
	Species.TUBARAO: {"file": "Shark", "len": 4.4, "speed": 3.4, "id": &"tubarao", "name": "Tubarão do Abismo",
		"floor": 4.0, "ceil": 4.0, "cull": 170.0, "curious": false, "anim": 1.0},
	Species.BALEIA: {"file": "Whale", "len": 17.0, "speed": 2.4, "id": &"baleia", "name": "Baleia Antiga",
		"floor": 8.0, "ceil": 9.0, "cull": 280.0, "curious": false, "anim": 0.7},
	Species.PEIXE_A: {"file": "Fish1", "len": 0.9, "speed": 2.6, "id": &"", "name": "Peixe", "floor": 1.2, "ceil": 1.0, "cull": 70.0, "curious": false, "anim": 1.0},
	Species.PEIXE_B: {"file": "Fish2", "len": 0.8, "speed": 2.6, "id": &"", "name": "Peixe", "floor": 1.2, "ceil": 1.0, "cull": 70.0, "curious": false, "anim": 1.0},
	Species.PEIXE_C: {"file": "Fish3", "len": 0.85, "speed": 2.6, "id": &"", "name": "Peixe", "floor": 1.2, "ceil": 1.0, "cull": 70.0, "curious": false, "anim": 1.0},
}

var species: Species = Species.MANTA
var home_pos := Vector3.ZERO
var orbit_radius := 22.0
var phase := 0.0
var flees_player := false

var _def: Dictionary
var _model: Node3D
var _anim: AnimationPlayer
var _t := 0.0
var _heading := 0.0
var _pitch := 0.0
var _roll := 0.0
var _ground_y := -60.0
var _ground_timer := 0.0
var _cull_timer := 0.0
var _active := true
var _curiosity := 0.0
var _flee := Vector3.ZERO
var _player: Node3D
var _leap_cooldown := 8.0
var _leap_t := -1.0
var _last_pos := Vector3.ZERO
var _speed_now := 0.0
var _solid_body: AnimatableBody3D
var _skeleton: Skeleton3D
var _skeleton_to_body := Transform3D.IDENTITY
var _bone_shapes: Array[Dictionary] = []


func _ready() -> void:
	_def = DEFS[species]
	if _def["id"] != &"":
		add_to_group(&"deep_interactive")
	add_to_group(&"deep_fauna")
	monitorable = true
	monitoring = false
	# A área serve para interação. O corpo abaixo bloqueia fisicamente o jogador.
	collision_layer = 2
	_t = phase
	if home_pos == Vector3.ZERO:
		home_pos = global_position
	_ground_y = home_pos.y - 6.0
	_build_model()
	_build_solid_body()
	var shape := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = maxf(0.9, float(_def["len"]) * 0.42)
	shape.shape = sph
	add_child(shape)
	_leap_cooldown = 6.0 + fposmod(phase * 3.1, 9.0)
	_last_pos = global_position
	_heading = atan2(cos(phase), -sin(phase))

func _build_solid_body() -> void:
	if _model == null:
		return
	var marine := preload("res://scripts/marine_model.gd")
	var bounds: AABB = marine._bounds(_model, Transform3D.IDENTITY)
	if bounds.size.z <= 0.0:
		return
	var skeletons := _model.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		_skeleton = skeletons[0] as Skeleton3D
		_skeleton_to_body = global_transform.affine_inverse() * _skeleton.global_transform
	_solid_body = marine.make_body(self)
	var center := bounds.get_center()
	var radius := minf(bounds.size.x, bounds.size.y) * 0.47
	if species == Species.MANTA:
		# O corpo é achatado. As asas recebem esferas pequenas ao longo da envergadura.
		for z in [-0.32, -0.16, 0.0, 0.16, 0.32]:
			_add_solid_sphere(center + Vector3(0, 0, bounds.size.z * float(z)), radius)
		for x in [-0.44, -0.30, -0.15, 0.15, 0.30, 0.44]:
			_add_solid_sphere(center + Vector3(bounds.size.x * float(x), 0, bounds.size.z * 0.26), radius * 0.86)
	else:
		for sample: Vector2 in [Vector2(-0.43, 0.27), Vector2(-0.31, 0.48), Vector2(-0.17, 0.76),
			Vector2(0.0, 1.0), Vector2(0.16, 0.97), Vector2(0.30, 0.74), Vector2(0.41, 0.38)]:
			_add_solid_sphere(center + Vector3(0, bounds.size.y * 0.08, bounds.size.z * sample.x), radius * sample.y)

func _add_solid_sphere(center: Vector3, radius: float) -> void:
	var marine := preload("res://scripts/marine_model.gd")
	marine.sphere(_solid_body, center, maxf(radius, 0.045))
	var collider := _solid_body.get_child(_solid_body.get_child_count() - 1) as CollisionShape3D
	if _skeleton == null:
		return
	# Vincula cada volume ao osso central mais próximo para acompanhar a cauda.
	var best := -1
	var distance := INF
	for bone_name in ["Root", "Spine1", "Spine2", "Spine3", "Spine4", "Tail", "Tail_end", "Head", "Head_end", "Face", "Face_end"]:
		var bone := _skeleton.find_bone(bone_name)
		if bone < 0:
			continue
		var point := _skeleton_to_body * _skeleton.get_bone_global_rest(bone).origin
		var d := point.distance_squared_to(center)
		if d < distance:
			distance = d
			best = bone
	if best >= 0:
		var offset := _skeleton.get_bone_global_rest(best).affine_inverse() * (_skeleton_to_body.affine_inverse() * center)
		_bone_shapes.append({"shape": collider, "bone": best, "offset": offset})

func _update_solid_pose() -> void:
	if _skeleton == null:
		return
	for binding: Dictionary in _bone_shapes:
		var collider := binding["shape"] as CollisionShape3D
		var pose := _skeleton.get_bone_global_pose(int(binding["bone"]))
		collider.position = _skeleton_to_body * (pose * (binding["offset"] as Vector3))


func _build_model() -> void:
	var path: String = DIR % _def["file"]
	var marine := preload("res://scripts/marine_model.gd")
	_model = marine.make(path, float(_def["len"]))
	if _model == null:
		return
	_model.name = "Modelo"
	add_child(_model)
	# Descobre qual extremo do corpo é a cabeça pelo osso da cauda (robusto a qualquer eixo de exportação).
	var skeletons := _model.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		var sk := skeletons[0] as Skeleton3D
		var tail := sk.find_bone("Tail_end")
		if tail < 0:
			tail = sk.find_bone("Tail")
		if tail >= 0:
			var rel := _model.global_transform.affine_inverse() * sk.global_transform
			var tail_local: Vector3 = rel * sk.get_bone_global_rest(tail).origin
			if tail_local.z > 0.0:
				_model.rotation.y = PI
	var players := _model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		_anim = players[0] as AnimationPlayer
		var list := _anim.get_animation_list()
		if not list.is_empty():
			var clip := _anim.get_animation(list[0])
			clip.loop_mode = Animation.LOOP_LINEAR
			_anim.play(list[0])
			_anim.seek(fposmod(phase * 0.37, clip.length), true)


func _physics_process(delta: float) -> void:
	_cull_timer -= delta
	if _cull_timer <= 0.0:
		_cull_timer = 0.4
		_update_culling()
	if not _active:
		return
	_update_solid_pose()
	_t += delta
	_ground_timer -= delta
	if _ground_timer <= 0.0:
		_ground_timer = 0.6
		_ground_y = preload("res://scripts/marine_model.gd").ground_y(self, global_position.x, global_position.z, _ground_y)

	var pos := global_position
	var spd: float = _def["speed"]
	var radius := orbit_radius
	var center := home_pos
	var player_dist := 999.0
	if _player != null and is_instance_valid(_player):
		player_dist = pos.distance_to(_player.global_position)
	# Curiosidade: manta e golfinho se aproximam e circulam o jogador.
	var want_curious: float = 1.0 if (_def["curious"] and player_dist < 38.0 and player_dist > 3.0) else 0.0
	_curiosity = move_toward(_curiosity, want_curious, delta * 0.35)
	if _curiosity > 0.01 and _player != null:
		center = home_pos.lerp(_player.global_position + Vector3(0.0, 1.0, 0.0), _curiosity * 0.85)
		radius = lerpf(orbit_radius, 8.0, _curiosity)
	var ang := _t * spd / maxf(radius, 2.0)
	var target := center + Vector3(cos(ang) * radius, sin(_t * 0.5 + phase) * 1.2, sin(ang) * radius)
	if flees_player and player_dist < 6.0:
		_flee = _flee.lerp((pos - _player.global_position).normalized() * 4.5, clampf(2.5 * delta, 0.0, 1.0))
	else:
		_flee = _flee.lerp(Vector3.ZERO, clampf(0.9 * delta, 0.0, 1.0))
	target += _flee

	var surface := OceanWaves.height_at(pos.x, pos.z)
	var lo := _ground_y + float(_def["floor"])
	var hi := surface - float(_def["ceil"])
	if hi < lo:
		hi = lo
	target.y = clampf(target.y, lo, hi)

	# Salto do golfinho: arco que cruza a superfície.
	if _def.get("leap", false):
		_leap_cooldown -= delta
		if _leap_t < 0.0 and _leap_cooldown <= 0.0 and hi - lo > 4.0:
			_leap_t = 0.0
		if _leap_t >= 0.0:
			_leap_t += delta / 2.3
			var u := clampf(_leap_t, 0.0, 1.0)
			var arc := 1.0 - pow(2.0 * u - 1.0, 2.0)
			target.y = lerpf(surface - 2.2, surface + 4.2, arc) if u < 1.0 else target.y
			spd *= 1.7
			if _leap_t >= 1.0:
				_leap_t = -1.0
				_leap_cooldown = randf_range(14.0, 28.0)

	var to_target := target - pos
	var step := minf(to_target.length(), spd * delta * 1.25)
	var motion := to_target.normalized() * step if to_target.length_squared() > 0.0001 else Vector3.ZERO
	preload("res://scripts/marine_model.gd").swim_move(self, _solid_body, motion)
	var vel := (global_position - _last_pos) / maxf(delta, 0.0001)
	_last_pos = global_position
	_speed_now = lerpf(_speed_now, vel.length(), clampf(3.0 * delta, 0.0, 1.0))

	if Vector2(vel.x, vel.z).length() > 0.25:
		var want := atan2(vel.x, vel.z)
		var diff := angle_difference(_heading, want)
		_heading = lerp_angle(_heading, want, clampf(2.4 * delta, 0.0, 1.0))
		_roll = lerpf(_roll, clampf(-diff * 1.6, -0.5, 0.5), clampf(3.0 * delta, 0.0, 1.0))
	var pitch_target := -asin(clampf(vel.y / maxf(vel.length(), 0.1), -0.7, 0.7)) if vel.length() > 0.2 else 0.0
	_pitch = lerpf(_pitch, pitch_target, clampf(3.0 * delta, 0.0, 1.0))
	rotation = Vector3(_pitch, _heading, _roll)

	if _anim != null:
		var base_speed := float(_def["speed"])
		_anim.speed_scale = clampf(_speed_now / maxf(base_speed, 0.1), 0.5, 1.9) * float(_def["anim"])


func _update_culling() -> void:
	if _player == null or not is_instance_valid(_player):
		_player = ExplorationManager._find_player(self)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var dist := global_position.distance_to(cam.global_position)
	var active := dist < float(_def["cull"])
	if active == _active:
		return
	_active = active
	visible = active
	monitorable = active
	if _solid_body != null:
		_solid_body.collision_layer = 1 if active else 0
		_solid_body.collision_mask = 1 if active else 0
	if _anim != null:
		if active:
			_anim.play()
		else:
			_anim.pause()


func interact_label() -> String:
	var id: StringName = _def["id"]
	if id == &"":
		return ""
	if Inventory.species_found.has(id):
		return "%s — já registrado" % _def["name"]
	return "E — Escanear %s (+1 Dado Biológico)" % _def["name"]


func on_interact(_player_node: DeepPlayer) -> void:
	var id: StringName = _def["id"]
	if id == &"":
		return
	if not Inventory.register_species(id, _def["name"]):
		Inventory.notify.emit("%s já está no diário." % _def["name"], Color(0.62, 0.74, 0.74))
