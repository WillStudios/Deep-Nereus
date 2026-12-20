extends Node

var _fails := 0
var _passes := 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		_passes += 1
		print("[PASS] ", msg)
	else:
		_fails += 1
		push_error("[FAIL] " + msg)
		print("[FAIL] ", msg)

func _ready() -> void:
	call_deferred("_run_all")

func _run_all() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	_check(packed != null, "main.tscn carregado sem erros")
	if packed == null:
		get_tree().quit(1)
		return

	var main := packed.instantiate()
	add_child(main)

	# Aguarda frames fisicos para WorldPopulator raycastar o terreno Trimesh
	for _i in range(6):
		await get_tree().physics_frame

	# 1. Nos principais
	var terreno := main.get_node_or_null("DeepMapaTerreno")
	var atmo := main.get_node_or_null("AtmosferaOceano")
	var jogador := main.get_node_or_null("Jogador")
	var capsula := main.get_node_or_null("Capsula")
	var mundo := main.get_node_or_null("MundoVivo")
	var neve := main.get_node_or_null("NeveMarinha")
	var audio := main.get_node_or_null("AudioSubaquatico")

	_check(terreno != null and terreno.get_node_or_null("DeepMapaTerreno_col") != null, "DeepMapaTerreno e colisao Trimesh intactos")
	_check(atmo != null, "AtmosferaOceano presente")
	_check(jogador != null, "Jogador presente")
	_check(capsula != null, "Capsula presente")
	_check(mundo != null, "MundoVivo (WorldPopulator) presente")
	_check(neve != null and neve is CPUParticles3D, "NeveMarinha (MarineParticles) presente como CPUParticles3D")
	_check(audio != null, "AudioSubaquatico (UnderwaterAudio) presente")
	_check(get_viewport().msaa_3d == Viewport.MSAA_DISABLED and get_viewport().screen_space_aa == Viewport.SCREEN_SPACE_AA_FXAA,
		"Suavização de bordas evita os blocos pretos com FXAA")

	# 2. Atmosfera + Dia/Noite + Mare Lunar
	if atmo != null:
		var we: WorldEnvironment = atmo.get_node_or_null("WorldEnvironment")
		_check(we != null and we.environment != null, "WorldEnvironment configurado")
		if we != null and we.environment != null:
			_check(we.environment.tonemap_mode == Environment.TONE_MAPPER_ACES, "Tonemap ACES ativo")
			_check(we.environment.volumetric_fog_enabled, "Volumetric Fog ativo")
			_check(we.environment.glow_enabled, "Glow HDR ativo")
			_check(we.environment.ssao_enabled, "SSAO ativo")
		var wave_day: float = OceanWaves._wave_height
		atmo.time_of_day = 0.02 # noite cheia (Lua Gigante)
		await get_tree().process_frame
		await get_tree().process_frame
		var wave_night: float = OceanWaves._wave_height
		_check(wave_night > wave_day, "Mare lunar aumenta wave_height a noite (dia=%.3f, noite=%.3f)" % [wave_day, wave_night])

	# 3. Populacao do Mundo (Etapas 5, 6, 7, 8, 9)
	var creatures: Array[ReefCreature] = []
	var predators: Array[PredatorAngler] = []
	var titans: Array[TitanMonster] = []
	var collectibles: Array[CollectibleItem] = []
	var portals: Array[RuinPortal] = []
	var reefs: Array[DegradedReef] = []
	_collect_nodes(mundo, creatures, predators, titans, collectibles, portals, reefs)

	_check(creatures.size() >= 10, "Criaturas do recife populadas (total=%d)" % creatures.size())
	var kinds := {}
	for c in creatures:
		kinds[c.kind] = true
	_check(kinds.size() >= 4, "Todas as especies (4 + peixe-bolsa) de criatura presentes (encontradas=%d)" % kinds.size())
	var animated_fish: Node3D
	var scaled_fish: Node3D
	for c in creatures:
		if c.kind == ReefCreature.Kind.PEIXE and c._mesh_node != null:
			if c._mesh_node.has_method("set_swim_intensity"):
				animated_fish = c._mesh_node
			else:
				scaled_fish = c._mesh_node
	_check(animated_fish != null and scaled_fish != null, "Cardume inclui peixes animados e peixes com escamas procedurais")
	if animated_fish != null:
		var lod_ok := true
		for level in [0, 1, 2]:
			animated_fish.call("_set_lod", level)
			var clip_player := animated_fish.get("_animation") as AnimationPlayer
			lod_ok = lod_ok and clip_player != null and clip_player.is_playing() and clip_player.current_animation == "swim"
		_check(lod_ok, "Os três níveis de detalhe mantêm a animação de natação")
	if scaled_fish != null:
		var body_mesh := scaled_fish.find_child("geometry_0", true, false) as MeshInstance3D
		var skin := body_mesh.get_active_material(0) as ShaderMaterial if body_mesh != null else null
		_check(skin != null and int(skin.get_shader_parameter("motion_kind")) == 8, "Pele do peixe inclui material de escamas")
	var depth_ok := true
	for c in creatures:
		if c.kind == ReefCreature.Kind.CARANGUEJO:
			continue
		var saved_pos := c.global_position
		var saved_ground := c._ground_y
		var saved_visible := c.visible
		var saved_monitorable := c.monitorable
		var surface := OceanWaves.height_at(saved_pos.x, saved_pos.z)
		c._ground_y = surface - 12.0
		c.global_position.y = surface - 3.0
		c._limit_swimming_depth()
		depth_ok = depth_ok and c.visible and c.global_position.y < surface
		c._ground_y = surface + 2.0
		c._limit_swimming_depth()
		depth_ok = depth_ok and not c.visible and not c.monitorable
		c.global_position = saved_pos
		c._ground_y = saved_ground
		c.visible = saved_visible
		c.monitorable = saved_monitorable
	_check(depth_ok, "Criaturas nadadoras permanecem submersas e se ocultam sem espaco na agua")
	_check(predators.size() >= 1, "Predador abissal (PredatorAngler) populado (total=%d)" % predators.size())
	_check(titans.size() >= 1, "Monstro Tita (TitanMonster) populado (total=%d)" % titans.size())
	var solids_ok := true
	for c in creatures:
		if c.kind != ReefCreature.Kind.PEIXE:
			solids_ok = solids_ok and c._solid_body != null and c._solid_body.get_child_count() > 0
	for p in predators:
		solids_ok = solids_ok and p._solid_body != null and p._solid_body.get_child_count() > 0
	for t in titans:
		var solid := t.get_node_or_null("ColisaoCriatura") as AnimatableBody3D
		solids_ok = solids_ok and solid != null and solid.get_child_count() > 0
	_check(solids_ok, "Modelos novos possuem colisões físicas")
	if not predators.is_empty():
		var predator := predators[0]
		var query := PhysicsRayQueryParameters3D.create(
			predator.global_position + Vector3.UP * 2.0, predator.global_position, 1)
		var hit := (main as Node3D).get_world_3d().direct_space_state.intersect_ray(query)
		_check(not hit.is_empty() and hit.get("collider") == predator._solid_body,
			"Raio físico detecta a colisão do predador")
	if not titans.is_empty():
		var titan := titans[0]
		var previous: Array[Vector3] = []
		for shape in titan._tentacle_shapes:
			previous.append(shape.position)
		for frame in 8:
			await get_tree().physics_frame
		var moving_shapes := 0
		for i in previous.size():
			if previous[i].distance_to(titan._tentacle_shapes[i].position) > 0.01:
				moving_shapes += 1
		_check(moving_shapes > 20, "Colisões acompanham os tentáculos animados")
		var probe := CharacterBody3D.new()
		var probe_shape := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = 0.38
		probe_shape.shape = sphere
		probe.add_child(probe_shape)
		main.add_child(probe)
		probe.global_position = titan.global_position + Vector3.UP * 30.0
		await get_tree().physics_frame
		var contact := probe.move_and_collide(Vector3.DOWN * 50.0)
		_check(contact != null and contact.get_collider() == titan.get_node("ColisaoCriatura"),
			"Uma cápsula de jogador bate no kraken")
		probe.queue_free()
	var marine := preload("res://scripts/marine_model.gd")
	var wall := StaticBody3D.new()
	wall.position = Vector3(1003, 1000, 0)
	var wall_shape := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(1, 10, 10)
	wall_shape.shape = wall_box
	wall.add_child(wall_shape)
	main.add_child(wall)
	var swimmer := Node3D.new()
	swimmer.position = Vector3(1000, 1000, 0)
	main.add_child(swimmer)
	var swimmer_body := marine.make_body(swimmer)
	marine.sphere(swimmer_body, Vector3.ZERO, 0.5)
	await get_tree().physics_frame
	marine.swim_move(swimmer, swimmer_body, Vector3(10, 0, 0))
	_check(swimmer.global_position.x > 1001.8 and swimmer.global_position.x < 1002.1,
		"A criatura varre o movimento e para antes da parede")
	swimmer.queue_free()
	wall.queue_free()
	if titans.size() >= 1:
		var corpo: Node3D = titans[0].get_node_or_null("CorpoTita")
		var luz: Node3D = titans[0].get_node_or_null("LuzTita")
		var real_size: float = 0.0
		if corpo != null:
			var sz: Vector3 = preload("res://scripts/marine_model.gd")._bounds(corpo, Transform3D.IDENTITY).size
			real_size = maxf(sz.x, maxf(sz.y, sz.z))
		_check(real_size >= 38.0 and luz != null, "Modelo do Tita de 40m e luz ativos (len=%.1fm, y=%.1f)" % [real_size, titans[0].global_position.y])
	_check(collectibles.size() >= 10, "Itens coletaveis populados (total=%d)" % collectibles.size())
	_check(portals.size() >= 1, "Ruina-portal (Operacao TITA) populada (total=%d)" % portals.size())
	_check(reefs.size() >= 1, "Recife degradado populado (total=%d)" % reefs.size())

	# 4. Interacao e Inventario
	Inventory.reset()

	if collectibles.size() > 0:
		var item_obj := collectibles[0]
		var item_id: StringName = item_obj.item_id
		item_obj.on_interact(jogador)
		_check(Inventory.count(item_id) == 1, "Coleta de item '%s' atualiza Inventory" % String(item_id))

	if creatures.size() > 0:
		var cr := creatures[0]
		var loot_id: StringName = cr.drop_item_id()
		var before: int = Inventory.count(loot_id)
		cr.on_interact(jogador)
		_check(Inventory.count(loot_id) == before + 1, "Coleta de criatura adiciona '%s' ao Inventory" % String(loot_id))

	if portals.size() > 0:
		portals[0].on_interact(jogador)
		_check(Inventory.lore_found.size() > 0, "Interagir com RuinPortal desbloqueia lore Operacao TITA")

	if reefs.size() > 0:
		Inventory.add(&"amostra_organica", 3)
		var count_before_fishes := _count_creatures(mundo)
		reefs[0].on_interact(jogador)
		await get_tree().process_frame
		_check(reefs[0].restored and Inventory.reef_restored, "Recife degradado restaurado ao entregar 3 amostras organicas")
		_check(Inventory.count(&"amostra_organica") == 0, "3 amostras organicas consumidas corretamente")
		_check(_count_creatures(mundo) > count_before_fishes, "Restauracao do recife gerou novo cardume de peixes")

	# 5. AUDITORIA REAL DE COLISOES (antes de iniciar_entrada que pausa colisoes durante o Tween!)
	var trimesh_non_terrain := _count_trimesh_outside_terrain(main, terreno)
	_check(trimesh_non_terrain == 0, "Zero Trimesh fora do terreno (encontrados=%d)" % trimesh_non_terrain)

	var porta_node: Node3D = capsula.get_node_or_null("MolduraEscotilha/PortaEscotilha")
	var porta_col: StaticBody3D = porta_node.get_node_or_null("PortaEscotilha_col") if porta_node != null else null
	_check(porta_col != null, "PortaEscotilha possui colisao simples (BoxShape3D)")
	if porta_node != null and capsula != null:
		var space: PhysicsDirectSpaceState3D = (main as Node3D).get_world_3d().direct_space_state
		var p_from: Vector3 = capsula.to_global(Vector3(0.0, 2.7, 6.2))
		var p_to: Vector3 = capsula.to_global(Vector3(0.0, 2.7, 3.2))
		var q_closed := PhysicsRayQueryParameters3D.create(p_from, p_to, 1)
		q_closed.collide_with_areas = false
		q_closed.collide_with_bodies = true
		var hit_closed: Dictionary = space.intersect_ray(q_closed)
		_check(not hit_closed.is_empty(), "Porta fechada bloqueia passagem na escotilha")
		porta_node.rotation.y = deg_to_rad(-105.0)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var hit_open: Dictionary = space.intersect_ray(q_closed)
		_check(hit_open.is_empty(), "Porta aberta libera passagem na escotilha")
		porta_node.rotation.y = 0.0
		await get_tree().physics_frame

	var solid_props := _count_primitive_bodies(mundo)
	_check(solid_props >= 50, "Destrocos, portal, corais grandes e pedras possuem colisoes simples (total=%d)" % solid_props)

	# 6. InteractionRay, EscotilhaController, Spawn no piso da cabine e troca ANDA/NADA
	var ray := jogador.get_node_or_null("Head/Camera3D/InteractionRay")
	_check(ray != null, "InteractionRay acoplado a Camera3D do Jogador")

	var hatch := jogador.get_node_or_null("EscotilhaController")
	_check(hatch != null, "EscotilhaController presente no Jogador")
	if hatch != null:
		_check(hatch._porta != null, "EscotilhaController encontrou PortaEscotilha da Capsula")
		_check(jogador.inside_capsule and hatch.inside_capsule, "Jogador nasce de pe dentro da capsula (modo ANDA)")
		var ext_sb: StaticBody3D = capsula.get_node_or_null("ColisaoCascoExterno_col")
		var int_sb: StaticBody3D = capsula.get_node_or_null("ColisaoInterior_col")
		var modular := capsula.get_node_or_null("CabineEDEN/ColisaoCabineModular") as StaticBody3D
		_check(ext_sb != null and ext_sb.collision_layer == 0 and int_sb != null and int_sb.collision_layer == 0 and modular != null and modular.collision_layer == 1, "Por dentro: colisao da cabine modular ativa")
		# Simula andar no piso por 5 frames e verifica que nao cai abaixo do piso!
		var floor_y: float = capsula.to_global(Vector3(0.0, 1.73, 0.0)).y
		for _f in range(5):
			await get_tree().physics_frame
		_check(jogador.global_position.y >= floor_y + 0.5, "Jogador permanece de pe sobre o piso seco (y=%.2f, piso=%.2f)" % [jogador.global_position.y, floor_y])
		# Testa iniciar saida (trava controles durante a animacao)
		hatch.iniciar_saida()
		_check(jogador.controls_locked, "Animacao de saida trava controles do jogador")

	var hud := jogador.get_node_or_null("Hud")
	_check(hud != null, "Hud presente no Jogador")

	# 7. AUDITORIA DO CASCO 100% OPACO, JANELA ESCURA E ANEL CIANO
	var trans_count := _count_transparent_hull_mats(capsula.get_node_or_null("CascoDanificado"))
	trans_count += _count_transparent_hull_mats(capsula.get_node_or_null("MolduraEscotilha"))
	_check(trans_count == 0, "Casco e porta opacos, exceto o visor da escotilha (extras=%d)" % trans_count)

	var orig_casco := capsula.find_child("Original_casco", true, false) as MeshInstance3D
	var orig_cull_ok := orig_casco != null and (orig_casco.get_active_material(0) as BaseMaterial3D).cull_mode == BaseMaterial3D.CULL_DISABLED
	_check(orig_cull_ok, "Original_casco com CULL_DISABLED corrigindo normais invertidas")

	var anel_ciano := capsula.get_node_or_null("MolduraEscotilha/AnelCianoEscotilha") as MeshInstance3D
	_check(anel_ciano != null, "Escotilha possui anel ciano emissivo opaco")

	print("RESUMO_VERIFICACAO: PASS=%d FAIL=%d" % [_passes, _fails])
	get_tree().quit(0 if _fails == 0 else 1)

func _count_transparent_hull_mats(n: Node) -> int:
	if n == null:
		return 0
	var bad := 0
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				if mi.name == &"PortaEscotilha" and mi.mesh.surface_get_name(s).to_lower() == "vidro":
					continue
				var bm := mi.get_active_material(s) as BaseMaterial3D
				if bm != null and (bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or bm.albedo_color.a < 0.999):
					bad += 1
	for c in n.get_children():
		bad += _count_transparent_hull_mats(c)
	return bad

func _count_trimesh_outside_terrain(node: Node, terrain_root: Node) -> int:
	if node == null or node == terrain_root:
		return 0
	var c := 0
	if node is CollisionShape3D and (node as CollisionShape3D).shape is ConcavePolygonShape3D:
		c += 1
	for child in node.get_children():
		c += _count_trimesh_outside_terrain(child, terrain_root)
	return c

func _count_primitive_bodies(node: Node) -> int:
	if node == null:
		return 0
	var c := 0
	if node is StaticBody3D:
		c += 1
	for child in node.get_children():
		c += _count_primitive_bodies(child)
	return c

func _collect_nodes(
	node: Node,
	creatures: Array[ReefCreature],
	predators: Array[PredatorAngler],
	titans: Array[TitanMonster],
	collectibles: Array[CollectibleItem],
	portals: Array[RuinPortal],
	reefs: Array[DegradedReef]
) -> void:
	if node == null:
		return
	if node is ReefCreature:
		creatures.append(node)
	elif node is PredatorAngler:
		predators.append(node)
	elif node is TitanMonster:
		titans.append(node)
	elif node is CollectibleItem:
		collectibles.append(node)
	elif node is RuinPortal:
		portals.append(node)
	elif node is DegradedReef:
		reefs.append(node)
	for child in node.get_children():
		_collect_nodes(child, creatures, predators, titans, collectibles, portals, reefs)

func _count_creatures(node: Node) -> int:
	if node == null:
		return 0
	var total := 1 if node is ReefCreature else 0
	for child in node.get_children():
		total += _count_creatures(child)
	return total
