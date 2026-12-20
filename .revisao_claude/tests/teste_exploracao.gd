extends Node
## Testes de biomas, flora, fauna esqueletal, caches, exploração, progressão e desempenho.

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
	call_deferred("_run")

const SAVE_PATH := "user://nereus_checkpoint.cfg"
var _save_backup := PackedByteArray()
var _had_save := false


func _run() -> void:
	# O teste grava um checkpoint; preserva o save real do jogador e restaura no fim.
	_had_save = FileAccess.file_exists(SAVE_PATH)
	if _had_save:
		_save_backup = FileAccess.get_file_as_bytes(SAVE_PATH)
	Inventory.reset()
	# --- Biomas ---
	_check(Biome.at(-60.0) == Biome.Id.RECIFE and Biome.at(10.0) == Biome.Id.CRISTAIS and Biome.at(80.0) == Biome.Id.ABISSO,
		"Biome.at separa recife, cristais e abismo")
	_check(Biome.name_of(Biome.Id.ABISSO) == "Abismo de Nereus", "Nome do bioma abissal")

	# --- Progressão ---
	Inventory.add(&"cobre", 6)
	Inventory.add(&"ferro", 6)
	Inventory.add(&"ouro", 6)
	Inventory.add(&"cristal", 6)
	Inventory.add(&"gel_bioluminescente", 6)
	_check(not Inventory.can_craft(&"propulsor"), "Propulsor exige o tanque")
	Inventory.craft(&"tanque")
	_check(Inventory.craft(&"propulsor") and is_equal_approx(Inventory.swim_multiplier(), 1.25), "Propulsor aumenta a velocidade em 25%")
	_check(not Inventory.can_craft(&"sonar"), "Sonar exige dados biológicos")
	_check(Inventory.register_species(&"manta", "Raia-manta"), "Primeiro escaneamento registra a espécie")
	_check(not Inventory.register_species(&"manta", "Raia-manta"), "Espécie já registrada não repete")
	Inventory.register_species(&"golfinho", "Golfinho")
	_check(Inventory.count(&"dado_biologico") == 2, "Escanear rende Dado Biológico uma vez por espécie")
	_check(Inventory.craft(&"sonar") and Inventory.has_sonar(), "Sonar instalado com cristais e dados")
	Inventory.craft(&"traje")
	Inventory.craft(&"farol")
	Inventory.add(&"perola", 3)
	Inventory.add(&"dado_biologico", 3)
	_check(Inventory.craft(&"casco_abissal") and Inventory.depth_rating() == 150.0, "Casco abissal sobe o limite de profundidade a 150 m")
	Inventory.save_checkpoint()
	Inventory.zones_found.clear()
	Inventory.load_checkpoint()
	_check(Inventory.species_found.has(&"manta") and Inventory.upgrades.has(&"sonar"), "Checkpoint salva diário e melhorias")
	Inventory.reset()
	Inventory.save_checkpoint()
	Inventory.reset()

	# --- Mundo ---
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	for _i in 8:
		await get_tree().physics_frame
	var world := main.get_node_or_null("MundoVivo")
	var flora := world.get_node_or_null("FloraDosBiomas") if world != null else null
	_check(flora != null, "Flora dos biomas gerada")
	if flora != null:
		for label in ["FlorestaLaminaria", "RelvaLuminosa", "AglomeradosCristal", "TubosAbissais", "OrbesAbissais"]:
			var mm := flora.get_node_or_null(label) as MultiMeshInstance3D
			_check(mm != null and mm.multimesh.instance_count > 10, "%s com instâncias (n=%d)" % [label, mm.multimesh.instance_count if mm != null else 0])
	var drawcalls_flora := flora.get_child_count() if flora != null else 0
	_check(drawcalls_flora < 20, "Flora usa poucos nós (MultiMesh + luzes): %d" % drawcalls_flora)

	var fauna := get_tree().get_nodes_in_group(&"deep_fauna")
	var kinds := {}
	var animated := 0
	var visible_fauna := 0
	for f in fauna:
		var sf := f as SkeletalFauna
		kinds[sf.species] = true
		if sf.visible:
			visible_fauna += 1
			if sf._anim != null and sf._anim.is_playing():
				animated += 1
	_check(fauna.size() >= 30, "Fauna esqueletal populada (total=%d)" % fauna.size())
	_check(kinds.size() == 7, "Todas as 7 espécies esqueletais presentes (%d)" % kinds.size())
	_check(visible_fauna > 0 and animated == visible_fauna, "Fauna esqueletal visível está animada (%d/%d)" % [animated, visible_fauna])

	var caches := get_tree().get_nodes_in_group(&"deep_cache")
	_check(caches.size() == 9, "Nove caches EDEN espalhados (total=%d)" % caches.size())
	var biomes_with_cache := {}
	for c in caches:
		biomes_with_cache[(c as SupplyCache).biome] = true
	_check(biomes_with_cache.size() == 3, "Há caches nos três biomas")
	var cache := caches[0] as SupplyCache
	cache.on_interact(null)
	_check(Inventory.caches_opened.has(cache.cache_id) and Inventory.count(&"perola") >= 1, "Abrir cache entrega loot e registra descoberta")
	var items_after := Inventory.count(&"perola")
	cache.on_interact(null)
	_check(Inventory.count(&"perola") == items_after, "Cache só abre uma vez")
	Inventory.craft(&"sonar") # sem materiais não instala; só garante que não quebra
	var nearest := ExplorationManager.nearest_cache(get_tree(), Vector3(80, -30, 0))
	_check(nearest != null and nearest != cache, "Cache mais próximo ignora os já abertos")

	# --- Zonas ---
	var player := main.get_node("Jogador") as DeepPlayer
	player.inside_capsule = false
	player.global_position = Vector3(80.0, -30.0, 0.0)
	await get_tree().create_timer(0.8).timeout
	_check(Inventory.zones_found.has(&"abisso") and Inventory.current_zone == "Abismo de Nereus", "Entrar no abismo registra a zona")

	# --- Fauna respeita superfície e fundo ---
	for _i in 120:
		await get_tree().physics_frame
	var violations := 0
	for f in get_tree().get_nodes_in_group(&"deep_fauna"):
		var sf := f as SkeletalFauna
		if not sf.visible:
			continue
		var surface := OceanWaves.height_at(sf.global_position.x, sf.global_position.z)
		if sf.global_position.y > surface + 5.0 or sf.global_position.y < -140.0:
			violations += 1
	_check(violations == 0, "Fauna esqueletal fica entre fundo e superfície (violações=%d)" % violations)

	# --- Desempenho ---
	await get_tree().create_timer(1.2).timeout
	var perf := world.get_node_or_null("Desempenho") as PerfManager
	_check(perf != null, "Gerenciador de desempenho presente")
	if perf != null:
		_check(int(perf.stats["lights_total"]) > 0 and int(perf.stats["lights_on"]) <= PerfManager.MAX_LIGHTS,
			"Luzes ativas limitadas a %d (ativas=%d de %d)" % [PerfManager.MAX_LIGHTS, perf.stats["lights_on"], perf.stats["lights_total"]])
	var far_fauna := 0
	player.global_position = Vector3(-90.0, -5.0, 45.0)
	await get_tree().create_timer(1.0).timeout
	for f in get_tree().get_nodes_in_group(&"deep_fauna"):
		if not (f as SkeletalFauna).visible:
			far_fauna += 1
	_check(far_fauna > 0, "Fauna distante é ocultada (ocultos=%d)" % far_fauna)

	Inventory.reset()
	if _had_save:
		var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		f.store_buffer(_save_backup)
		f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	print("RESUMO_EXPLORACAO: PASS=%d FAIL=%d" % [_passes, _fails])
	get_tree().quit(1 if _fails > 0 else 0)
