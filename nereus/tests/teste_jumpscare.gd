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
	Inventory.add(&"ferro", 5)
	Inventory.add(&"ouro", 1)
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	for _i in 6:
		await get_tree().physics_frame
	var player := main.get_node("Jogador") as DeepPlayer
	player.inside_capsule = false
	player.global_position = Vector3(-60.0, -25.0, 0.0)
	var titan: TitanMonster = null
	for n in main.find_children("*", "TitanMonster", true, false):
		titan = n
	_check(titan != null, "Titã existe")
	# Titã perto = morte
	titan.global_position = player.global_position + Vector3(0, 0, -10.0)
	for _i in 6:
		titan.global_position = player.global_position + Vector3(0, 0, -10.0)
		await get_tree().physics_frame
	print("dbg d=", titan.global_position.distance_to(player.global_position), " inside=", player.inside_capsule, " tp=", titan._player, " active=", Jumpscare.active)
	_check(Jumpscare.active and player.controls_locked, "Titã próximo inicia o jumpscare e trava controles")
	await get_tree().create_timer(6.5).timeout
	_check(not Jumpscare.active and not player.controls_locked, "Jumpscare termina e devolve controle")
	_check(Inventory.count(&"ferro") == 2 and Inventory.count(&"ouro") == 0, "Perdeu metade dos itens (ferro 5->2, ouro 1->0)")
	_check(player.global_position.distance_to(Vector3(-60.0, -25.0, 0.0)) > 5.0, "Jogador voltou para a cápsula")
	Inventory.reset()
	print("RESUMO_JUMPSCARE: FAIL=%d" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)
