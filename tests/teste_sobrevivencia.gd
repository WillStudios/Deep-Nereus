extends Node

var _fails := 0

func _check(c: bool, m: String) -> void:
	print("[%s] %s" % ["PASS" if c else "FAIL", m])
	if not c:
		_fails += 1

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	Inventory.reset()
	_check(Inventory.oxygen_capacity() == 20.0, "Oxigênio inicial = 20 s")
	Inventory.add(&"ferro", 10); Inventory.add(&"cobre", 4); Inventory.add(&"ouro", 6); Inventory.add(&"cristal", 4)
	Inventory.add(&"amostra_organica", 4); Inventory.add(&"quitina", 5)
	_check(Inventory.craft(&"tanque") and Inventory.oxygen_capacity() == 50.0, "Tanque I = +30 s (2 ferro)")
	_check(not Inventory.can_craft(&"tanque3"), "Tanque III exige Tanque II")
	_check(Inventory.craft(&"tanque2") and Inventory.oxygen_capacity() == 110.0, "Tanque II = +60 s (2 ferro + 1 cobre)")
	_check(Inventory.craft(&"tanque3") and Inventory.oxygen_capacity() == 230.0, "Tanque III = +120 s (2 ouro + 1 cristal)")
	_check(Inventory.craft(&"traje_termico") and Inventory.craft(&"traje_reforcado"), "Trajes térmico e reforçado")
	_check(Inventory.craft(&"lanterna"), "Lanterna (1 cristal + 1 cobre)")
	Inventory.reset()
	_check(Survival.pressure_atm(30.0) == 4.0, "Pressão a 30 m = 4 atm")
	_check(Survival.oxygen_drain(60.0) > Survival.oxygen_drain(10.0) and Survival.oxygen_drain(0.0) == 1.0, "Mais fundo = oxigênio acaba mais rápido")

	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	for _i in 6:
		await get_tree().physics_frame
	var player := main.get_node("Jogador") as DeepPlayer
	var sv := player.survival
	_check(sv != null and is_equal_approx(player.oxygen, 20.0), "Jogador nasce com 20 s de oxigênio")
	var puffers := 0
	for n in main.find_children("*", "ReefCreature", true, false):
		if (n as ReefCreature).kind == ReefCreature.Kind.PEIXE_BOLSA:
			puffers += 1
	_check(puffers >= 6, "Peixes-bolsa no mapa (n=%d)" % puffers)

	# Fome/sede (longe da cápsula, para a escotilha não reassumir inside_capsule)
	player.inside_capsule = false
	player.global_position = Vector3(-60.0, -12.0, 0.0)
	var h0 := sv.hunger
	await get_tree().create_timer(0.6).timeout
	_check(sv.hunger < h0 and sv.thirst < 100.0, "Fome e sede descem com o tempo")
	sv.hunger = 20.0
	Inventory.add(&"carne_peixe", 2)
	_check(Inventory.cook(&"carne_cozida") and Inventory.count(&"carne_cozida") == 1, "Fabricador cozinha carne crua")
	sv.eat()
	_check(sv.hunger > 60.0, "Carne cozida enche a fome")
	sv.thirst = 10.0
	sv.drink(45.0)
	_check(sv.thirst >= 55.0, "Água do peixe-bolsa enche a sede")
	sv.hunger = 0.0
	var hp := sv.health
	await get_tree().create_timer(0.6).timeout
	_check(sv.health < hp, "Fome zerada drena vida")
	sv.hunger = 100.0

	# Frio e trajes
	_check(sv.suit_factor() == 1.0, "Sem traje: fator de frio 1.0")
	Inventory.upgrades[&"traje_termico"] = true
	_check(sv.suit_factor() < 0.4, "Traje de mergulho reduz muito o frio")
	Inventory.upgrades[&"traje_reforcado"] = true
	_check(sv.suit_factor() < 0.1, "Traje reforçado quase elimina o frio")
	Inventory.upgrades.erase(&"traje_termico"); Inventory.upgrades.erase(&"traje_reforcado")
	sv.warmth = 100.0
	player.depth_m = 40.0
	sv.warmth = 20.0
	_check(sv.screen_cold() > 0.5, "Tela azula nas bordas com frio")
	player.inside_capsule = true
	await get_tree().create_timer(0.8).timeout
	_check(sv.warmth > 20.0, "Dentro da cápsula esquenta")
	player.inside_capsule = false

	# Lanterna
	Inventory.upgrades[&"lanterna"] = true
	Inventory.changed.emit()
	sv.toggle_flashlight()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(sv.flashlight_on and sv._light.visible, "F liga o SpotLight da lanterna")
	_check(sv._held.visible, "Modelo da lanterna aparece na mão")
	var b0 := sv.battery
	await get_tree().create_timer(0.6).timeout
	_check(sv.battery < b0, "Bateria descarrega com a lanterna ligada")
	sv.toggle_flashlight()
	sv.battery = 50.0
	player.inside_capsule = true
	await get_tree().create_timer(0.5).timeout
	var b1 := sv.battery
	await get_tree().create_timer(0.5).timeout
	_check(sv.battery > b1, "Bateria recarrega na cápsula")
	player.inside_capsule = false

	# Tanque nas costas
	Inventory.upgrades[&"tanque"] = true
	Inventory.changed.emit()
	_check(player.get_node_or_null("TanqueOxigenio") != null, "Modelo do tanque nas costas")

	# Efeitos de oxigênio baixo
	player.oxygen = 1.5
	player.depth_m = 5.0
	_check(sv.screen_low_oxygen() > 0.8 and sv.screen_blink() > 0.5, "Oxigênio < 10%: escurece e pisca")
	player.oxygen = 10.0
	_check(sv.screen_low_oxygen() > 0.0 and sv.screen_blink() == 0.0, "Oxigênio < 25% escurece, sem piscar")
	player.depth_m = 0.0

	# Desmaio
	Inventory.add(&"ferro", 6)
	sv.faint(&"oxigenio")
	await get_tree().create_timer(6.0).timeout
	_check(Inventory.count(&"ferro") == 3 and not player.controls_locked, "Desmaiou e acordou perdendo metade dos itens")
	Inventory.reset()
	print("RESUMO_SOBREVIVENCIA: FAIL=%d" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)
