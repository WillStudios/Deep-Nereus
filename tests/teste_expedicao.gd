extends Node
## Verifica o ciclo do veículo, módulos e registros sem alterar o save do jogador.

var failures := 0

func check(ok: bool, message: String) -> void:
	print("[PASS] " if ok else "[FAIL] ", message)
	if not ok:
		failures += 1

func _ready() -> void:
	call_deferred("run")

func run() -> void:
	Inventory.reset()
	check(not Inventory.can_craft(&"submersivel"), "Sub exige tanque")
	var rock := preload("res://scripts/rochas_procedurais.gd").make(751)
	var arrays := rock.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var facing := 0.0
	for i in vertices.size():
		facing += vertices[i].dot(normals[i])
	check(facing > 0, "Normais das rochas apontam para fora")
	Inventory.add(&"ferro", 12)
	Inventory.add(&"cobre", 8)
	Inventory.add(&"cristal", 4)
	Inventory.craft(&"tanque")
	check(Inventory.craft(&"submersivel"), "Sub fabricável")
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	for i in 10:
		await get_tree().physics_frame
	var player := main.get_node("Jogador") as DeepPlayer
	var subs := get_tree().get_nodes_in_group(&"deep_submersivel")
	check(subs.size() == 1, "Sub instalado")
	if subs.is_empty():
		get_tree().quit(1)
		return
	var sub := subs[0] as Submersivel
	player.inside_capsule = false
	player.global_position = Vector3(-62, -5, 18)
	sub.on_interact(player)
	check(sub.piloting and player.controls_locked, "Entrada no sub bloqueia controles a pé")
	for i in 50:
		await get_tree().process_frame
	check(get_viewport().get_camera_3d() == sub._cam and not sub._boarding, "Câmera assume cabine")
	var start := sub.global_position
	Input.action_press("move_forward")
	for i in 20:
		await get_tree().physics_frame
	Input.action_release("move_forward")
	check(sub.global_position.distance_to(start) > 0.1, "Sub navega com aceleração")
	check(Inventory.sub_transform is Transform3D, "Posição do sub registrada")
	check(sub.disembark(), "Saída encontra espaço livre")
	check(not player.controls_locked and get_viewport().get_camera_3d() == player.camera, "Câmera retorna ao jogador")
	var builder := main.get_node("MundoVivo/ExpedicaoEDEN/ConstrucaoEDEN") as ConstrucaoEden
	Inventory.add(&"gel_bioluminescente", 1)
	builder._kind = ModuloEden.LUMINARIA
	check(builder._can_afford(), "Materiais para luminária")
	var space := builder.get_world_3d().direct_space_state
	var world := main.get_node("MundoVivo") as WorldPopulator
	var found := false
	for x in range(-75, -45, 3):
		var floor_pos := world._ground_at(x, -10)
		var pose := Transform3D(Basis.IDENTITY, floor_pos + Vector3.UP * 0.12)
		if builder._fits_terrain(pose, ModuloEden.SIZES[2], space):
			builder._placement = pose
			found = true
			break
	check(found, "Há terreno adequado para construir")
	if found:
		builder._valid = true
		var before := Inventory.count(&"cobre")
		check(builder._try_place() and Inventory.count(&"cobre") == before - 1, "Instala módulo e consome materiais")
	Inventory.built_modules.clear()
	var habitat := ModuloEden.new()
	habitat.position = Vector3(500, -10, 500)
	add_child(habitat)
	check(habitat.breathable_at(habitat.to_global(Vector3(0, 1, 0))), "Abrigo fornece ar")
	check(not habitat.breathable_at(habitat.to_global(Vector3(4, 1, 0))), "Ar limitado ao abrigo")
	Inventory.built_modules.append({"kind": 0, "transform": habitat.global_transform})
	Inventory.titan_seen = true
	Inventory.expedition_complete = true
	check(Inventory.save_checkpoint() == OK, "Salva módulos e expedição")
	Inventory.built_modules.clear()
	Inventory.titan_seen = false
	Inventory.load_checkpoint()
	check(Inventory.built_modules.size() == 1 and Inventory.titan_seen and Inventory.expedition_complete, "Carrega módulos e expedição")
	var radios := get_tree().get_nodes_in_group(&"deep_radio")
	check(radios.size() == 3, "Três transmissores")
	for node in radios:
		var radio := node as RadioEden
		radio.on_interact(player)
		check(Inventory.lore_found.has(RadioEden.TITLES[radio.station_id]), "Registro %d" % radio.station_id)
	print("RESUMO_EXPEDICAO: FAIL=%d" % failures)
	get_tree().quit(1 if failures else 0)
