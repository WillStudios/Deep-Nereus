class_name ReefCreature
extends Area3D
## Etapa 5 — Criaturas do recife com modelos cartoon:
## - Peixe de recife (peixe-recife.obj): cardumes de 8-15 em círculos, ondulação suave do corpo, fuga suave.
## - Água-viva (agua-viva.obj): sino pulsando com curva orgânica nos bolsões + luz roxo-rosa mais forte à noite.
## - Tartaruga (tartaruga.obj): natação lenta batendo nadadeiras.
## - Caranguejo (caranguejo.obj): andando de lado no fundo acompanhando o relevo do terreno.
## Nenhuma criatura atravessa o terreno (raycast contínuo suave contra o Trimesh).

enum Kind { PEIXE, AGUA_VIVA, TARTARUGA, CARANGUEJO, PEIXE_BOLSA }

var kind: Kind = Kind.PEIXE
var home_pos := Vector3.ZERO
var orbit_radius := 5.5
var orbit_speed := 0.45
var phase := 0.0

var _mesh_node: Node3D
var _jelly_mat: StandardMaterial3D
var _light: OmniLight3D
var _player: Node3D
var _capsule: Node3D
var _atmo: Node
var _t := 0.0
var _flee_offset := Vector3.ZERO
var _collected := false
var _ground_y := -40.0
var _ground_timer := 0.0
var _solid_body: AnimatableBody3D


func _ready() -> void:
	add_to_group(&"deep_interactive")
	add_to_group(&"deep_creature")
	monitorable = true
	monitoring = false
	if home_pos == Vector3.ZERO:
		home_pos = global_position
	_t = phase
	_ground_y = global_position.y - 3.0

	if not _is_fish():
		var path := ""
		var length := 1.0
		match kind:
			Kind.AGUA_VIVA:
				path = "res://assets/models/marine_cc0/pink-jellyfish.glb"
				length = 1.15
			Kind.TARTARUGA:
				path = "res://assets/models/marine_cc0/loggerhead-sea-turtle.glb"
				length = 2.1
			Kind.CARANGUEJO:
				path = "res://assets/models/marine_cc0/japanese-spider-crab.glb"
				length = 1.4
		_mesh_node = preload("res://scripts/marine_model.gd").make(path, length)
		if _mesh_node != null:
			_mesh_node.name = "Modelo"
			add_child(_mesh_node)
		var marine := preload("res://scripts/marine_model.gd")
		marine.enable_swim(_mesh_node, 4 if kind == Kind.AGUA_VIVA else (3 if kind == Kind.TARTARUGA else 5))
		_solid_body = marine.make_body(self)
		match kind:
			Kind.AGUA_VIVA:
				marine.sphere(_solid_body, Vector3(0, 0.24, 0), 0.36)
				marine.sphere(_solid_body, Vector3(0, -0.25, 0), 0.19)
			Kind.TARTARUGA:
				marine.box(_solid_body, Vector3.ZERO, Vector3(1.15, 0.42, 1.15))
				marine.sphere(_solid_body, Vector3(0, 0.02, 0.74), 0.22)
				marine.box(_solid_body, Vector3.ZERO, Vector3(1.9, 0.13, 0.48))
			Kind.CARANGUEJO:
				marine.box(_solid_body, Vector3.ZERO, Vector3(0.62, 0.32, 0.78))
				marine.box(_solid_body, Vector3.ZERO, Vector3(1.3, 0.12, 0.38))
	elif kind == Kind.PEIXE_BOLSA:
		_mesh_node = EquipmentModels.puffer()
		add_child(_mesh_node)
	elif ResourceLoader.exists("res://assets/models/reef_animated_cc0/reef-fish-lod1.glb") and cos(phase * 3.17) > -0.25:
		var fish_visual := preload("res://scripts/animated_reef_fish.gd").new()
		fish_visual.phase_offset = phase
		fish_visual.name = "Modelo"
		add_child(fish_visual)
		_mesh_node = fish_visual
	else:
		_mesh_node = preload("res://scripts/reef_fish_mesh.gd").make()
		_mesh_node.name = "Modelo"
		add_child(_mesh_node)

	if _is_fish():
		_solid_body = preload("res://scripts/marine_model.gd").make_body(self)
		preload("res://scripts/marine_model.gd").sphere(_solid_body, Vector3.ZERO, 0.30)

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.45 if kind == Kind.TARTARUGA else 1.1
	col.shape = sph
	add_child(col)

	if kind == Kind.AGUA_VIVA:
		_light = OmniLight3D.new()
		_light.light_color = Color(0.92, 0.34, 0.82)
		_light.light_energy = 1.6
		_light.omni_range = 11.5
		_light.shadow_enabled = false
		add_child(_light)


func _is_fish() -> bool:
	return kind == Kind.PEIXE or kind == Kind.PEIXE_BOLSA


func _sample_ground_y(x: float, z: float) -> float:
	var world := get_world_3d()
	if world == null:
		return _ground_y
	var space := world.direct_space_state
	if space == null:
		return _ground_y
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 15.0, z), Vector3(x, -180.0, z), 1)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	# Só o terreno define o fundo. Rochas que chegam à superfície não devem
	# elevar o limite de natação para cima da água.
	var excluded: Array[RID] = []
	for i in 32:
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			break
		var body := hit.get("collider") as CollisionObject3D
		if body == null:
			break
		if body.name == &"DeepMapaTerreno_col":
			return (hit["position"] as Vector3).y
		excluded.append(body.get_rid())
		q.exclude = excluded
	return -180.0


var _lod_skip := 0
var _lod_delta := 0.0


func _physics_process(delta: float) -> void:
	if _collected:
		return
	# Criaturas longe do jogador atualizam a cada 3 quadros (com delta acumulado).
	if _player != null and is_instance_valid(_player) and global_position.distance_squared_to(_player.global_position) > 4900.0:
		_lod_skip = (_lod_skip + 1) % 3
		_lod_delta += delta
		if _lod_skip != 0:
			return
		delta = _lod_delta
		_lod_delta = 0.0
	_t += delta
	var marine := preload("res://scripts/marine_model.gd")
	if _player == null or not is_instance_valid(_player):
		var anc: Node = self
		while anc != null and _player == null:
			_player = anc.get_node_or_null("Jogador")
			anc = anc.get_parent()

	_ground_timer -= delta
	if _ground_timer <= 0.0:
		_ground_timer = 0.18 if kind == Kind.CARANGUEJO else 0.35
		_ground_y = _sample_ground_y(global_position.x, global_position.z)

	var target := global_position
	var response := 2.0
	match kind:
		Kind.PEIXE, Kind.PEIXE_BOLSA:
			var dist := global_position.distance_to(_player.global_position) if _player != null else 999.0
			if _mesh_node != null and _mesh_node.has_method("set_swim_intensity"):
				_mesh_node.call("set_swim_intensity", 1.0 if dist < 5.5 else 0.0)
			if dist < 5.5 and dist > 0.05:
				var away := (global_position - _player.global_position).normalized()
				away.y = clampf(away.y, -0.35, 0.45)
				_flee_offset = _flee_offset.lerp(away * 4.5, clampf(2.4 * delta, 0.0, 1.0))
			else:
				_flee_offset = _flee_offset.lerp(Vector3.ZERO, clampf(0.9 * delta, 0.0, 1.0))
			var ang := _t * orbit_speed
			target = home_pos + Vector3(cos(ang) * orbit_radius, sin(_t * 1.4 + phase) * 0.42, sin(ang) * orbit_radius) + _flee_offset
			response = 3.8 if dist < 5.5 else 2.8
		Kind.AGUA_VIVA:
			var pulse := pow(0.5 + 0.5 * sin(_t * 1.85), 1.55)
			target = home_pos + Vector3(sin(_t * 0.32 + phase) * 1.8,
				sin(_t * 0.92 + phase) * 1.35 + pulse * 0.52, cos(_t * 0.27 + phase) * 1.8)
			response = 1.9
			if _mesh_node != null:
				_mesh_node.scale = Vector3(1.0 + (1.0 - pulse) * 0.20, 0.82 + pulse * 0.30, 1.0 + (1.0 - pulse) * 0.20)
			if _light != null:
				var atmo := get_tree().current_scene.get_node_or_null("AtmosferaOceano") if get_tree().current_scene != null else null
				var night := float(atmo.get("night_amount")) if atmo != null else 0.0
				_light.light_energy = (1.35 + pulse * 0.85) * lerpf(1.0, 2.25, night)
		Kind.TARTARUGA:
			var ang := _t * 0.15
			target = home_pos + Vector3(cos(ang) * orbit_radius, sin(_t * 0.55) * 0.8, sin(ang) * orbit_radius)
			response = 1.5
		Kind.CARANGUEJO:
			target = home_pos + Vector3(sin(_t * 0.65) * 2.6, 0.0, 0.0)
			target.y = _sample_ground_y(target.x, target.z) + 0.29
			response = 2.5

	if kind != Kind.CARANGUEJO:
		_limit_swimming_depth()
		if not visible:
			return
		var surface := OceanWaves.height_at(global_position.x, global_position.z)
		var clearance := 1.25 if kind == Kind.AGUA_VIVA else (1.1 if kind == Kind.TARTARUGA else 0.65)
		var floor_clearance := 2.0 if kind == Kind.AGUA_VIVA else (1.8 if kind == Kind.TARTARUGA else 1.25)
		target.y = clampf(target.y, _ground_y + floor_clearance, surface - clearance)

	var direction := target - global_position
	if (_is_fish() or kind == Kind.TARTARUGA) and direction.length_squared() > 0.001:
		var wobble := sin(_t * 6.8) * 0.10 if _is_fish() else 0.0
		rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z) + wobble, clampf(3.0 * delta, 0.0, 1.0))
	# (animação corporal aplicada depois do movimento, em _animate_body)
	var max_speed := 3.0 if _is_fish() else (0.9 if kind == Kind.CARANGUEJO else 1.6)
	if _is_fish() and response > 3.0:
		max_speed = 5.0
	var motion := (direction * clampf(response * delta, 0.0, 1.0)).limit_length(max_speed * delta)
	marine.swim_move(self, _solid_body, motion)
	_animate_body(delta, motion, direction)

var _spd_s := 0.0
var _yaw_prev := 0.0
var _bank := 0.0
var _base_scale := Vector3.ONE
var _scale_ready := false
var _inflate := 0.0


## Animação procedural por espécie: peixe (cauda mais rápida com a velocidade, inclinação ao subir/descer,
## banking nas curvas), tartaruga (remada das nadadeiras), caranguejo (corridinha lateral, ergue as garras),
## baiacu (infla quando o jogador chega perto), água-viva (inclina com a deriva).
func _animate_body(delta: float, motion: Vector3, direction: Vector3) -> void:
	if _mesh_node == null or delta <= 0.0:
		return
	if not _scale_ready:
		_base_scale = _mesh_node.scale
		_scale_ready = true
	_spd_s = lerpf(_spd_s, motion.length() / delta, clampf(5.0 * delta, 0.0, 1.0))
	var pd := 999.0
	if _player != null and is_instance_valid(_player):
		pd = global_position.distance_to(_player.global_position)
	var yaw_rate := wrapf(rotation.y - _yaw_prev, -PI, PI) / delta
	_yaw_prev = rotation.y
	_bank = lerpf(_bank, clampf(-yaw_rate * 0.10, -0.45, 0.45), clampf(6.0 * delta, 0.0, 1.0))
	var k := clampf(8.0 * delta, 0.0, 1.0)
	match kind:
		Kind.PEIXE, Kind.PEIXE_BOLSA:
			var beat := sin(_t * (5.5 + _spd_s * 1.9))
			_mesh_node.rotation.z = lerpf(_mesh_node.rotation.z, beat * (0.07 + 0.012 * _spd_s) + _bank, k)
			var pitch := clampf(-direction.y * 0.25, -0.5, 0.5)
			_mesh_node.rotation.x = lerpf(_mesh_node.rotation.x, pitch, clampf(4.0 * delta, 0.0, 1.0))
			if kind == Kind.PEIXE_BOLSA:
				var target_inflate := 1.0 if pd < 4.5 else 0.0
				_inflate = lerpf(_inflate, target_inflate, clampf((9.0 if target_inflate > 0.5 else 1.6) * delta, 0.0, 1.0))
				_mesh_node.scale = _base_scale * (1.0 + _inflate * 0.5) * Vector3(1.0, 1.0 + _inflate * 0.08, 1.0)
		Kind.TARTARUGA:
			var stroke := sin(_t * 1.7)
			_mesh_node.rotation.z = lerpf(_mesh_node.rotation.z, stroke * 0.17 + _bank * 0.5, k)
			_mesh_node.rotation.x = lerpf(_mesh_node.rotation.x, sin(_t * 1.7 + 1.2) * 0.05 + clampf(-direction.y * 0.15, -0.25, 0.25), k)
			_mesh_node.position.y = lerpf(_mesh_node.position.y, sin(_t * 1.7 + 0.6) * 0.07, k)
		Kind.CARANGUEJO:
			var moving := clampf(_spd_s / 0.45, 0.0, 1.0)
			_mesh_node.rotation.z = lerpf(_mesh_node.rotation.z, sin(_t * 11.0) * 0.09 * moving, k)
			var scare := 1.0 if pd < 4.0 else 0.0
			_mesh_node.rotation.x = lerpf(_mesh_node.rotation.x, -0.32 * scare, clampf(7.0 * delta, 0.0, 1.0))
			_mesh_node.position.y = lerpf(_mesh_node.position.y, absf(sin(_t * 11.0)) * 0.035 * moving, k)
			if scare > 0.5 and pd > 0.1:
				var to_p := _player.global_position - global_position
				rotation.y = lerp_angle(rotation.y, atan2(to_p.x, to_p.z), clampf(4.0 * delta, 0.0, 1.0))
		Kind.AGUA_VIVA:
			_mesh_node.rotation.x = lerpf(_mesh_node.rotation.x, clampf(direction.z * 0.12, -0.3, 0.3), clampf(2.0 * delta, 0.0, 1.0))
			_mesh_node.rotation.z = lerpf(_mesh_node.rotation.z, clampf(-direction.x * 0.12, -0.3, 0.3), clampf(2.0 * delta, 0.0, 1.0))


func _limit_swimming_depth() -> void:
	var surface := OceanWaves.height_at(global_position.x, global_position.z)
	var clearance := 1.25 if kind == Kind.AGUA_VIVA else (1.1 if kind == Kind.TARTARUGA else 0.65)
	var floor_clearance := 2.0 if kind == Kind.AGUA_VIVA else (1.8 if kind == Kind.TARTARUGA else 1.25)
	var has_water := _ground_y + floor_clearance <= surface - clearance
	visible = has_water
	monitorable = has_water
	if _solid_body != null and _solid_body.collision_layer != (1 if has_water else 0):
		_solid_body.collision_layer = 1 if has_water else 0
	if has_water:
		var desired_y := clampf(global_position.y, _ground_y + floor_clearance, surface - clearance)
		preload("res://scripts/marine_model.gd").swim_move(self, _solid_body, Vector3(0, desired_y - global_position.y, 0))

func drop_item_id() -> StringName:
	match kind:
		Kind.PEIXE: return &"carne_peixe"
		Kind.PEIXE_BOLSA: return &"agua_bolsa"
		Kind.AGUA_VIVA: return &"gel_bioluminescente"
		Kind.TARTARUGA: return &"amostra_casco"
		Kind.CARANGUEJO: return &"quitina"
	return &"carne_peixe"


func species_id() -> StringName:
	match kind:
		Kind.PEIXE: return &"peixe_recife"
		Kind.PEIXE_BOLSA: return &"peixe_bolsa"
		Kind.AGUA_VIVA: return &"agua_viva"
		Kind.TARTARUGA: return &"tartaruga"
		Kind.CARANGUEJO: return &"caranguejo"
	return &"peixe_recife"


func creature_name() -> String:
	match kind:
		Kind.PEIXE: return "Peixe de Recife"
		Kind.PEIXE_BOLSA: return "Peixe-Bolsa"
		Kind.AGUA_VIVA: return "Água-viva Bioluminescente"
		Kind.TARTARUGA: return "Tartaruga Marinha"
		Kind.CARANGUEJO: return "Caranguejo do Fundo"
	return "Criatura"


func interact_label() -> String:
	if _collected:
		return ""
	if kind == Kind.PEIXE_BOLSA:
		return "E — Beber do Peixe-Bolsa (+sede)"
	return "E — Coletar %s (%s)" % [creature_name(), Inventory.display_name(drop_item_id())]


func on_interact(player: DeepPlayer) -> void:
	if _collected:
		return
	_collected = true
	remove_from_group(&"deep_interactive")
	monitorable = false
	if _solid_body != null:
		_solid_body.set_deferred("collision_layer", 0)
	Inventory.register_species(species_id(), creature_name())
	if kind == Kind.PEIXE_BOLSA:
		var sv: Survival = player.survival if player != null else null
		if sv != null:
			sv.drink(45.0)
		Inventory.notify.emit("Você bebeu a água do peixe-bolsa. (+sede)", Color(0.5, 0.8, 1.0))
	else:
		Inventory.add(drop_item_id(), 1)
	var dest := player.camera.global_position if player != null and player.camera != null else global_position
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "global_position", dest, 0.28)
	tw.tween_property(self, "scale", Vector3(0.05, 0.05, 0.05), 0.28)
	tw.finished.connect(queue_free)
