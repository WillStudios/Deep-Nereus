extends Node
var fails := 0
func ok(c: bool, m: String) -> void:
	print(("PASS " if c else "FAIL ") + m)
	if not c: fails += 1
func _all(n: Node, out: Array) -> void:
	out.append(n)
	for c in n.get_children(): _all(c, out)
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	Inventory.reset()
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	for i in 20: await get_tree().physics_frame
	var player := main.get_node("Jogador") as DeepPlayer
	var nodes: Array = []
	_all(main, nodes)
	var puff: ReefCreature = null; var crab: ReefCreature = null; var turtle: ReefCreature = null; var fish: ReefCreature = null
	for n in nodes:
		if n is ReefCreature:
			match n.kind:
				ReefCreature.Kind.PEIXE_BOLSA: if puff == null: puff = n
				ReefCreature.Kind.CARANGUEJO: if crab == null: crab = n
				ReefCreature.Kind.TARTARUGA: if turtle == null: turtle = n
				ReefCreature.Kind.PEIXE: if fish == null: fish = n
	ok(puff != null and crab != null and fish != null, "criaturas encontradas")
	# jogador perto do baiacu e do caranguejo
	player.inside_capsule = false
	(player.get_node("EscotilhaController") as HatchController).inside_capsule = false
	var base_scale: Vector3 = puff._mesh_node.scale
	var rz0 := 0.0; var rzmax := 0.0
	for i in 90:
		player.global_position = puff.global_position + Vector3(2.0, 0.0, 0.0)
		player.velocity = Vector3.ZERO
		await get_tree().physics_frame
	ok(puff._mesh_node.scale.x > puff._base_scale.x * 1.25, "baiacu infla perto do jogador (%.2f)" % (puff._mesh_node.scale.x / puff._base_scale.x))
	for i in 60:
		player.global_position = crab.global_position + Vector3(2.0, 0.5, 0.0)
		await get_tree().physics_frame
	ok(crab._mesh_node.rotation.x < -0.15, "caranguejo ergue as garras com o jogador perto (%.2f)" % crab._mesh_node.rotation.x)
	var seen := {}
	for i in 120:
		await get_tree().physics_frame
		seen[snappedf(fish._mesh_node.rotation.z, 0.01)] = true
	ok(seen.size() > 8, "peixe ondula a cauda continuamente (%d valores)" % seen.size())
	if turtle != null:
		var a := turtle._mesh_node.rotation.z
		await get_tree().create_timer(0.9).timeout
		ok(absf(turtle._mesh_node.rotation.z - a) > 0.01 or absf(a) > 0.01, "tartaruga remando")
	# câmera do jogador: braçada move a cabeça
	var guard := 0
	while (player.controls_locked or Jumpscare.active) and guard < 1500:
		guard += 1
		await get_tree().physics_frame
	player.inside_capsule = false
	(player.get_node("EscotilhaController") as HatchController).inside_capsule = false
	player.global_position = Vector3(-62, -8, 8)
	Input.action_press("move_forward")
	var ymax := 0.0
	for i in 150:
		await get_tree().physics_frame
		ymax = maxf(ymax, absf(player.camera.position.y))
	Input.action_release("move_forward")
	ok(ymax > 0.004, "câmera balança a cada braçada (%.3f)" % ymax)
	print("RESUMO_ANIMACOES: FAIL=", fails)
	get_tree().quit()
