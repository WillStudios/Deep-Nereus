class_name WorldPopulator
extends Node3D
## Povoa o mapa de Deep: Nereus (Etapas 5, 6, 7, 8 e 9) usando raycast real
## contra o terreno Trimesh para garantir que nada flutue ou atravesse o chão.

var _rng := RandomNumberGenerator.new()
var _sway_plants: Array[Node3D] = []
var _flicker_lights: Array[OmniLight3D] = []
var _t := 0.0


func _ready() -> void:
	name = "MundoVivo"
	_rng.seed = 20261218
	call_deferred("_populate_after_physics")


func _populate_after_physics() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	_spawn_reef_creatures()
	_spawn_predator_and_titan()
	_spawn_resources()
	_spawn_wrecks_and_ruin()
	_spawn_vegetation_and_degraded_reef()
	var visuals := preload("res://scripts/visual_reef.gd")
	visuals.make_gardens(self, _ground_at)
	var flora := preload("res://scripts/biome_flora.gd")
	var flora_root: Node3D = flora.build(self, _ground_at)
	var explorer := ExplorationManager.new()
	add_child(explorer)
	explorer.setup(_ground_at)
	var perf := PerfManager.new()
	perf.name = "Desempenho"
	add_child(perf)
	var terrain := get_node_or_null("../DeepMapaTerreno")
	if terrain != null:
		visuals.add_caustics(terrain)
	if flora_root == null:
		push_warning("Flora dos biomas não gerada")
	var creatures := get_node_or_null("CriaturasRecife")
	if creatures != null:
		visuals.add_caustics(creatures)


func _ground_at(x: float, z: float) -> Vector3:
	var world := get_world_3d()
	if world == null:
		return Vector3(x, -25.0, z)
	var space := world.direct_space_state
	if space == null:
		return Vector3(x, -25.0, z)
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 20.0, z), Vector3(x, -180.0, z), 1)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	# O casco, destroços e móveis também usam a camada 1. Ignora esses
	# corpos para que recursos e plantas nasçam no terreno real.
	var excluded: Array[RID] = []
	for i in 64:
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			break
		var collider := hit.get("collider") as CollisionObject3D
		if collider != null and collider.name == &"DeepMapaTerreno_col":
			return hit["position"] as Vector3
		if collider == null:
			break
		excluded.append(collider.get_rid())
		q.exclude = excluded
	return Vector3(x, -30.0, z)


# --- ETAPA 5: Criaturas do recife (modelos cartoon + anticolisão terreno) ---
func _spawn_reef_creatures() -> void:
	var folder := Node3D.new()
	folder.name = "CriaturasRecife"
	add_child(folder)

	# 3 cardumes de 8 a 15 peixes (12, 10 e 14 = 36 peixes nadando em círculos no recife raso)
	var school_defs := [
		{"center": Vector2(-68.0, 12.0), "count": 12},
		{"center": Vector2(-50.0, -16.0), "count": 10},
		{"center": Vector2(-34.0, 18.0), "count": 14},
	]
	for sd: Dictionary in school_defs:
		var sc: Vector2 = sd["center"]
		var count: int = sd["count"]
		var g := _ground_at(sc.x, sc.y)
		var swim_y := clampf(g.y + 4.5, -22.0, -3.2)
		var school_home := Vector3(sc.x, swim_y, sc.y)
		for i in count:
			var fish := ReefCreature.new()
			fish.kind = ReefCreature.Kind.PEIXE
			fish.home_pos = school_home + Vector3(0.0, _rng.randf_range(-1.1, 1.1), 0.0)
			fish.orbit_radius = _rng.randf_range(3.6, 7.2)
			fish.orbit_speed = _rng.randf_range(0.36, 0.54)
			fish.phase = (float(i) / float(count)) * TAU + _rng.randf_range(-0.25, 0.25)
			fish.position = fish.home_pos + Vector3(cos(fish.phase) * fish.orbit_radius, 0.0, sin(fish.phase) * fish.orbit_radius)
			folder.add_child(fish)

	# 10 águas-vivas roxo-rosa nos bolsões (brilham mais forte à noite)
	for i in 10:
		var x := _rng.randf_range(-45.0, 32.0)
		var z := _rng.randf_range(-40.0, 40.0)
		var g := _ground_at(x, z)
		var jelly := ReefCreature.new()
		jelly.kind = ReefCreature.Kind.AGUA_VIVA
		jelly.phase = _rng.randf_range(0.0, TAU)
		jelly.position = Vector3(x, clampf(g.y + _rng.randf_range(4.5, 11.5), -62.0, -7.5), z)
		jelly.home_pos = jelly.position
		folder.add_child(jelly)

	# 4 tartarugas lentas no recife
	for i in 4:
		var x := _rng.randf_range(-85.0, -20.0)
		var z := _rng.randf_range(-42.0, 42.0)
		var g := _ground_at(x, z)
		var t := ReefCreature.new()
		t.kind = ReefCreature.Kind.TARTARUGA
		t.orbit_radius = _rng.randf_range(8.5, 14.0)
		t.phase = float(i) * 1.55
		t.position = Vector3(x, clampf(g.y + 5.5, -26.0, -4.5), z)
		t.home_pos = t.position
		folder.add_child(t)

	# 8 caranguejos andando de lado no fundo (seguindo relevo real do terreno)
	for i in 8:
		var x := _rng.randf_range(-82.0, -18.0)
		var z := _rng.randf_range(-36.0, 36.0)
		var g := _ground_at(x, z)
		var crab := ReefCreature.new()
		crab.kind = ReefCreature.Kind.CARANGUEJO
		crab.phase = _rng.randf_range(0.0, TAU)
		crab.position = g + Vector3(0.0, 0.14, 0.0)
		crab.home_pos = crab.position
		folder.add_child(crab)


# --- ETAPA 6: Predador Peixe-Lanterna + Monstro TITÃ (40m) ---
func _spawn_predator_and_titan() -> void:
	var folder := Node3D.new()
	folder.name = "PredadoresETita"
	add_child(folder)

	for pos_xz: Vector2 in [Vector2(0.0, -6.0), Vector2(24.0, 16.0)]:
		var g := _ground_at(pos_xz.x, pos_xz.y)
		var angler := PredatorAngler.new()
		angler.use_goblin_shark = pos_xz.x > 0.0
		angler.position = Vector3(pos_xz.x, clampf(g.y + 7.5, -75.0, -28.0), pos_xz.y)
		folder.add_child(angler)

	var titan := TitanMonster.new()
	titan.position = Vector3(45.0, -78.0, -55.0)
	folder.add_child(titan)


# --- ETAPA 7: Recursos e coleta 3D ---
func _spawn_resources() -> void:
	var folder := Node3D.new()
	folder.name = "Recursos"
	add_child(folder)

	# Ferro e Cobre no raso/médio (nossos modelos cartoon)
	for i in 10:
		_add_collectible(folder, &"ferro", "res://assets/models/minerio-ferro.obj",
			_rng.randf_range(-90.0, -15.0), _rng.randf_range(-48.0, 48.0), false)
	for i in 8:
		_add_collectible(folder, &"cobre", "res://assets/models/minerio-cobre.obj",
			_rng.randf_range(-85.0, -5.0), _rng.randf_range(-45.0, 45.0), false)

	# Ouro e Cristais ciano nos bolsões fundos / zona de cristais
	for i in 6:
		_add_collectible(folder, &"ouro", "res://assets/models/minerio-ouro.obj",
			_rng.randf_range(-10.0, 88.0), _rng.randf_range(-45.0, 45.0), false)
	for i in 10:
		_add_collectible(folder, &"cristal", "res://assets/models/cristal-coletavel.obj",
			_rng.randf_range(-18.0, 52.0), _rng.randf_range(-34.0, 34.0), true)

	# Amostras orgânicas perto de corais e perto da área degradada (garante 3 acessíveis!)
	var sample_spots := [
		Vector2(-64.0, -6.0), Vector2(-60.0, -14.0), Vector2(-54.0, -7.0),
		Vector2(-70.0, 14.0), Vector2(-48.0, 8.0), Vector2(-38.0, -18.0),
		Vector2(-52.0, 22.0), Vector2(-78.0, -16.0),
	]
	for sp: Vector2 in sample_spots:
		_add_collectible(folder, &"amostra_organica", "res://assets/models/amostra-organica.obj", sp.x, sp.y, false)


func _add_collectible(parent: Node3D, id: StringName, path: String, x: float, z: float, cyan: bool) -> void:
	var g := _ground_at(x, z)
	var item := CollectibleItem.new()
	item.item_id = id
	item.mesh_path = path
	item.glowing_cyan = cyan
	# Apoiado exatamente sobre a superficie do terreno (CollectibleItem compensa a base da malha).
	item.position = g
	item.rotation.y = _rng.randf_range(0.0, TAU)
	parent.add_child(item)


# --- ETAPA 8: Destroços espalhados + Portal da Ruína EDEN ---
func _spawn_wrecks_and_ruin() -> void:
	var folder := Node3D.new()
	folder.name = "DestrocosERuina"
	add_child(folder)

	var wreck_paths := [
		"res://assets/models/destroco-painel.obj",
		"res://assets/models/destroco-tanque.obj",
		"res://assets/models/destroco-asa.obj",
	]
	for i in 10:
		var x := _rng.randf_range(-88.0, 72.0)
		var z := _rng.randf_range(-52.0, 52.0)
		var g := _ground_at(x, z)
		var mesh := load(wreck_paths[i % wreck_paths.size()]) as Mesh
		if mesh == null:
			continue
		var w := MeshInstance3D.new()
		w.mesh = mesh
		# Meio enterrados e inclinados
		w.position = g + Vector3(0.0, -0.22, 0.0)
		w.rotation = Vector3(_rng.randf_range(-0.35, 0.35), _rng.randf_range(0.0, TAU), _rng.randf_range(-0.35, 0.35))
		w.scale = Vector3.ONE * _rng.randf_range(1.1, 1.8)
		folder.add_child(w)
		# Colisão simples (BoxShape3D) para o jogador e criaturas não atravessarem o destroço.
		var wcol := StaticBody3D.new()
		wcol.name = "Destroco_col"
		var wcs := CollisionShape3D.new()
		var wbox := BoxShape3D.new()
		var waabb := mesh.get_aabb()
		wbox.size = Vector3(maxf(waabb.size.x * 0.85, 0.6), maxf(waabb.size.y * 0.85, 0.6), maxf(waabb.size.z * 0.85, 0.6))
		wcs.shape = wbox
		wcs.position = waabb.get_center()
		wcol.add_child(wcs)
		w.add_child(wcol)
		if i % 3 == 0:
			var l := OmniLight3D.new()
			l.position = Vector3(0.0, 0.85, 0.0)
			l.light_color = Color(1.0, 0.68, 0.36) # Luz quente tecnologia humana
			l.light_energy = 1.1
			l.omni_range = 9.0
			l.shadow_enabled = false
			w.add_child(l)
			_flicker_lights.append(l)

	# Portal da Ruína EDEN no bolsão fundo em (82, y_terreno, 18)
	var ruin_g := _ground_at(82.0, 18.0)
	var ruin := RuinPortal.new()
	ruin.position = ruin_g
	folder.add_child(ruin)


# --- ETAPA 9: Vegetação + Rochas marinhas (Kenney Nature Kit CC0) + Área Degradada ---
func _spawn_vegetation_and_degraded_reef() -> void:
	var folder := Node3D.new()
	folder.name = "VegetacaoERestauracao"
	add_child(folder)

	var coral_paths := [
		"res://assets/models/kenney_nature/mushroom_redGroup.glb",
		"res://assets/models/kenney_nature/mushroom_tanGroup.glb",
		"res://assets/models/kenney_nature/plant_bushDetailed.glb",
		"res://assets/models/kenney_nature/flower_purpleB.glb",
		"res://assets/models/kenney_nature/flower_redB.glb",
	]
	var kelp_paths := [
		"res://assets/models/kenney_nature/crops_bambooStageB.glb",
		"res://assets/models/kenney_nature/plant_flatTall.glb",
		"res://assets/models/kenney_nature/grass_leafsLarge.glb",
	]
	var rock_paths := [
		"res://assets/models/kenney_nature/rock_largeA.glb",
		"res://assets/models/kenney_nature/rock_largeB.glb",
		"res://assets/models/kenney_nature/rock_largeC.glb",
		"res://assets/models/kenney_nature/rock_tallA.glb",
		"res://assets/models/kenney_nature/rock_tallC.glb",
		"res://assets/models/kenney_nature/rock_tallE.glb",
		"res://assets/models/kenney_nature/stone_largeA.glb",
		"res://assets/models/kenney_nature/stone_tallB.glb",
	]

	for i in 26:
		var x := _rng.randf_range(-92.0, -8.0)
		var z := _rng.randf_range(-50.0, 50.0)
		var g := _ground_at(x, z)
		var sc := load(coral_paths[i % coral_paths.size()]) as PackedScene
		if sc != null:
			var c := sc.instantiate() as Node3D
			c.position = g + Vector3(0.0, -0.05, 0.0)
			c.rotation.y = _rng.randf_range(0.0, TAU)
			c.scale = Vector3.ONE * _rng.randf_range(1.4, 2.8)
			folder.add_child(c)
			if c.scale.x >= 1.8:
				_add_simple_sphere_col(c, 0.55, Vector3(0.0, 0.45, 0.0))
			_sway_plants.append(c)

	for i in 30:
		var x := _rng.randf_range(-92.0, 14.0)
		var z := _rng.randf_range(-52.0, 52.0)
		var g := _ground_at(x, z)
		var sc := load(kelp_paths[i % kelp_paths.size()]) as PackedScene
		if sc != null:
			var k := sc.instantiate() as Node3D
			k.position = g + Vector3(0.0, -0.08, 0.0)
			k.rotation.y = _rng.randf_range(0.0, TAU)
			k.scale = Vector3(_rng.randf_range(1.4, 2.2), _rng.randf_range(2.2, 4.2), _rng.randf_range(1.4, 2.2))
			folder.add_child(k)
			_sway_plants.append(k)

	# Rochas e formações submersas da Kenney espalhadas pelos 3 biomas
	for i in 28:
		var x := _rng.randf_range(-98.0, 92.0)
		var z := _rng.randf_range(-62.0, 62.0)
		var g := _ground_at(x, z)
		var sc := load(rock_paths[i % rock_paths.size()]) as PackedScene
		if sc != null:
			var r := sc.instantiate() as Node3D
			r.position = g + Vector3(0.0, -0.35, 0.0)
			r.rotation.y = _rng.randf_range(0.0, TAU)
			r.scale = Vector3.ONE * _rng.randf_range(2.2, 5.4)
			folder.add_child(r)
			_add_simple_sphere_col(r, 0.68, Vector3(0.0, 0.55, 0.0))

	# Pedras e rochedos saindo da água espalhados pelo oceano (geram espuma branca ao redor!).
	var surface_rock_spots := [
		Vector2(-102.0, -28.0), Vector2(-95.0, 34.0), Vector2(-46.0, -42.0),
		Vector2(-34.0, 44.0), Vector2(-12.0, -58.0), Vector2(18.0, -34.0),
		Vector2(36.0, 48.0), Vector2(64.0, -48.0), Vector2(88.0, 46.0),
		Vector2(-62.0, 56.0), Vector2(54.0, -12.0), Vector2(-18.0, 26.0),
		Vector2(96.0, -26.0), Vector2(-88.0, -58.0),
	]
	for i in surface_rock_spots.size():
		var sp: Vector2 = surface_rock_spots[i]
		var sc := load(rock_paths[i % rock_paths.size()]) as PackedScene
		if sc != null:
			var sr := sc.instantiate() as Node3D
			sr.name = "PedraSuperficie_%d" % i
			sr.position = Vector3(sp.x, _rng.randf_range(-2.2, -0.9), sp.y)
			sr.rotation.y = _rng.randf_range(0.0, TAU)
			# Escala uniforme para o Jolt Physics aceitar SphereShape3D sem avisos.
			sr.scale = Vector3.ONE * _rng.randf_range(4.6, 7.6)
			folder.add_child(sr)
			_add_simple_sphere_col(sr, 0.72, Vector3(0.0, 0.60, 0.0))

	# Área degradada perto da cápsula (-58, y_terreno, -10)
	var deg_g := _ground_at(-58.0, -10.0)
	var deg := DegradedReef.new()
	deg.position = deg_g
	folder.add_child(deg)


func _process(delta: float) -> void:
	_t += delta
	var cam := get_viewport().get_camera_3d()
	for i in _sway_plants.size():
		var p := _sway_plants[i]
		if is_instance_valid(p):
			# Plantas distantes não precisam balançar (invisíveis pela névoa).
			if cam != null and p.global_position.distance_squared_to(cam.global_position) > 14400.0:
				continue
			p.rotation.z = sin(_t * 1.15 + float(i) * 0.7) * 0.08
	for i in _flicker_lights.size():
		var l := _flicker_lights[i]
		if is_instance_valid(l):
			var blink := 0.35 + 0.65 * maxf(0.0, sin(_t * 3.8 + float(i) * 2.1))
			l.light_energy = 1.1 * blink


func _add_simple_sphere_col(parent: Node3D, radius: float, offset: Vector3) -> void:
	var sb := StaticBody3D.new()
	sb.name = "ColisaoSimples_col"
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = radius
	cs.shape = sph
	cs.position = offset
	sb.add_child(cs)
	parent.add_child(sb)
