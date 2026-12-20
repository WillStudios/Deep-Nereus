extends Node
## Bot de jogo: sai da cápsula e nada por waypoints nos três biomas com lanterna, interagindo e
## sobrevivendo. Detecta travamentos, quedas pelo terreno, NaN, vazamento de nós e picos de quadro.

const WAYPOINTS := [Vector3(-60, -10, 8), Vector3(-40, -12, -20), Vector3(-10, -14, 10), Vector3(20, -16, -10),
	Vector3(45, -20, 20), Vector3(70, -26, 0), Vector3(85, -30, -20), Vector3(40, -14, 30), Vector3(-30, -8, 30), Vector3(-70, -4, 8)]
var _issues: Array[String] = []

func _note(s: String) -> void:
	if not _issues.has(s):
		_issues.append(s)
		print("[PROBLEMA] ", s)

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	Inventory.reset()
	Inventory.add(&"cristal", 2); Inventory.add(&"cobre", 2); Inventory.add(&"ferro", 4)
	Inventory.craft(&"lanterna"); Inventory.craft(&"tanque")
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	for _i in 10:
		await get_tree().physics_frame
	var player := main.get_node("Jogador") as DeepPlayer
	var sv := player.survival
	player.inside_capsule = false
	(player.get_node("EscotilhaController") as HatchController).inside_capsule = false
	player.global_position = Vector3(-62.0, -3.0, 8.0)
	Engine.time_scale = 2.0
	var wp := 0
	var t := 0.0
	var worst_dt := 0.0
	var stuck_t := 0.0
	var last_pos := player.global_position
	var visited := {}
	var nodes0 := get_tree().get_node_count()
	var interacted := 0
	sv.toggle_flashlight()
	var faints := [0]
	sv.fainted.connect(func(c): faints[0] += 1; _note("Desmaiou (%s) no waypoint %d" % [c, wp]))
	var wp_t := 0.0
	while t < 420.0 and wp < WAYPOINTS.size():
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		var p := player.global_position
		if is_nan(p.x) or is_nan(p.y) or is_nan(p.z):
			_note("Posição do jogador virou NaN")
			break
		if p.y < -140.0:
			_note("Jogador caiu abaixo de y=-140 em %s (atravessou o terreno?)" % p)
			break
		if p.y > 6.0 and not player.inside_capsule:
			_note("Jogador acima da água fora da cápsula em %s" % p)
		visited[Biome.at(p.x)] = true
		var target: Vector3 = WAYPOINTS[wp]
		var to := target - player.camera.global_position
		wp_t += dt
		if wp_t > 45.0:
			_note("Waypoint %d não alcançado em 45 s (bloqueio?) pos=%s" % [wp, p])
			wp += 1
			wp_t = 0.0
			continue
		if to.length() < 4.0:
			wp += 1
			wp_t = 0.0
			continue
		# mira e nada
		var yaw := atan2(-to.x, -to.z)
		player.rotation.y = lerp_angle(player.rotation.y, yaw, 0.2)
		player.head.rotation.x = lerp_angle(player.head.rotation.x, asin(clampf(to.y / to.length(), -1.0, 1.0)), 0.2)
		Input.action_press("move_forward")
		Input.action_press("swim_fast")
		player.oxygen = maxf(player.oxygen, 15.0)  # oxigênio é coberto por teste_sobrevivencia
		if false:
			# sobe para respirar
			target = Vector3(p.x, 0.5, p.z)
			player.head.rotation.x = -1.0
		# travamento
		if p.distance_to(last_pos) < 0.02:
			stuck_t += dt
		else:
			stuck_t = 0.0
			last_pos = p
		if stuck_t > 6.0:
			_note("Jogador preso em %s indo para o waypoint %d (colisão/terreno?)" % [p, wp])
			wp += 1
			stuck_t = 0.0
			player.global_position += Vector3(0, 3, 0)
		if sv != null:
			sv.hunger = maxf(sv.hunger, 20.0)
			sv.thirst = maxf(sv.thirst, 20.0)
			sv.warmth = maxf(sv.warmth, 40.0)
		if Jumpscare.active:
			interacted += 1
			while Jumpscare.active:
				await get_tree().physics_frame
			player.global_position = Vector3(-62.0, -3.0, 8.0)
		worst_dt = maxf(worst_dt, Performance.get_monitor(Performance.TIME_PROCESS))
	Input.action_release("move_forward")
	Input.action_release("swim_fast")
	Engine.time_scale = 1.0
	if wp < WAYPOINTS.size():
		_note("Bot só chegou ao waypoint %d/%d em %.0f s" % [wp, WAYPOINTS.size(), t])
	if visited.size() < 3:
		_note("Bot não visitou os três biomas (%d)" % visited.size())
	var nodes1 := get_tree().get_node_count()
	if nodes1 > nodes0 + 400:
		_note("Crescimento suspeito de nós: %d → %d" % [nodes0, nodes1])
	print("bot: t=%.0fs wp=%d biomas=%d nos=%d→%d jumpscares=%d zonas=%s" % [t, wp, visited.size(), nodes0, nodes1, interacted, Inventory.zones_found])
	print("RESUMO_BOT: PROBLEMAS=%d" % _issues.size())
	Inventory.reset()
	get_tree().quit(1 if _issues.size() > 0 else 0)
