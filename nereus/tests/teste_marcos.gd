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
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	for _i in 10:
		await get_tree().physics_frame
	var root := main.get_node_or_null("MundoVivo/MarcosGeologicos")
	_check(root != null, "Marcos geológicos gerados")
	if root != null:
		var bodies := 0
		var concave := 0
		var lights := 0
		for n in root.find_children("*", "CollisionShape3D", true, false):
			if (n as CollisionShape3D).shape is ConcavePolygonShape3D:
				concave += 1
		bodies = root.find_children("*", "StaticBody3D", true, false).size()
		lights = root.find_children("*", "OmniLight3D", true, false).size()
		_check(bodies >= 20, "Arcos, agulhas, basalto, fumarolas e cogumelos (corpos=%d)" % bodies)
		_check(concave == 0, "Sem colisão trimesh nos marcos")
		_check(lights >= 4, "Fumarolas e cogumelos iluminam (luzes=%d)" % lights)
		# nenhum marco acima da superfície
		var above := 0
		for b in root.find_children("*", "MeshInstance3D", true, false):
			var mi := b as MeshInstance3D
			var top := (mi.global_transform * mi.mesh.get_aabb()).end.y
			if top > -1.0:
				above += 1
		_check(above == 0, "Todos os marcos ficam submersos (acima=%d)" % above)
	_check(Landmarks.heat_sources.size() >= 3, "Fumarolas hidrotermais registradas (n=%d)" % Landmarks.heat_sources.size())
	var player := main.get_node("Jogador") as DeepPlayer
	var sv := player.survival
	player.inside_capsule = false
	var src: Dictionary = Landmarks.heat_sources[0]
	player.global_position = src["pos"] + Vector3(3, 0, 0)
	player.depth_m = 30.0
	sv.warmth = 30.0
	await get_tree().create_timer(0.6).timeout
	_check(sv.warmth > 30.0, "Perto da fumarola o mergulhador esquenta")
	Inventory.reset()
	print("RESUMO_MARCOS: FAIL=%d" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)
