extends Node
## Teste de integração da entrada e saída da cápsula.

var failures := 0

func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)
	else:
		print("[PASS] ", description)

func _ready() -> void:
	call_deferred("run_test")

func run_test() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	for i in 8:
		await get_tree().physics_frame
	var player := main.get_node("Jogador") as DeepPlayer
	var hatch := player.get_node("EscotilhaController") as HatchController
	check(player.inside_capsule and hatch.inside_capsule, "Início dentro da cápsula")
	hatch.iniciar_saida()
	var saw_two_hands := false
	var saw_turn := false
	var saw_open := false
	for i in 360:
		await get_tree().physics_frame
		if hatch._left_arm != null and hatch._arm_pivot != null:
			saw_two_hands = saw_two_hands or (hatch._left_arm.visible and hatch._arm_pivot.visible)
		if not hatch._wheels.is_empty():
			saw_turn = saw_turn or absf(hatch._wheels[0].rotation.z) > 0.5
		if hatch._porta != null:
			saw_open = saw_open or absf(hatch._porta.rotation.y) > 1.0
		if not hatch.busy:
			break
	check(saw_two_hands, "As duas mãos participam da abertura")
	check(saw_turn, "O volante gira durante a abertura")
	check(saw_open, "A escotilha abre na dobradiça")
	check(not hatch.busy and not player.inside_capsule, "Saída concluída")
	check(hatch._capsule.to_local(player.global_position).z > 6.0, "Jogador atravessou a abertura")
	check(hatch._saved_collision_layers.is_empty(), "Camadas restauradas após saída")
	hatch.iniciar_entrada()
	for i in 420:
		await get_tree().physics_frame
		if not hatch.busy:
			break
	check(not hatch.busy and player.inside_capsule, "Entrada concluída")
	check(hatch._capsule.to_local(player.global_position).z < 2.0, "Jogador chegou ao interior")
	check(hatch._saved_collision_layers.is_empty(), "Camadas restauradas após entrada")
	check(hatch.return_to_cabin(), "Retorno à cabine disponível")
	print("FALHAS_CAPSULA: ", failures)
	get_tree().quit(1 if failures > 0 else 0)
