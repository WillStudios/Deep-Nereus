class_name ExplorationManager
extends Node
## Exploração: detecta mudança de bioma (e avisa o jogador), distribui os caches
## de suprimentos e povoa a fauna esqueletal dos três biomas.

const CACHE_SPOTS := [
	# Recife Raso
	Vector2(-82.0, -34.0), Vector2(-46.0, 38.0), Vector2(-64.0, 50.0),
	# Jardim de Cristais
	Vector2(6.0, -24.0), Vector2(30.0, 30.0), Vector2(20.0, -42.0),
	# Abismo
	Vector2(64.0, 8.0), Vector2(80.0, -30.0), Vector2(90.0, 40.0),
]

var _player: Node3D
var _timer := 0.0
var _last_biome := -1
var _ground: Callable


func setup(ground: Callable) -> void:
	_ground = ground
	name = "Exploracao"
	_spawn_caches()
	_spawn_fauna()


func _spawn_caches() -> void:
	var folder := Node3D.new()
	folder.name = "CachesEDEN"
	add_child(folder)
	var jitter := [Vector2.ZERO, Vector2(3, 2), Vector2(-3, 3), Vector2(2, -4), Vector2(-4, -2), Vector2(5, 5)]
	for i in CACHE_SPOTS.size():
		var spot: Vector2 = CACHE_SPOTS[i]
		for j in jitter:
			var g: Vector3 = _ground.call(spot.x + j.x, spot.y + j.y)
			if is_equal_approx(g.y, -30.0) or g.y > -4.0:
				continue
			var cache := SupplyCache.new()
			cache.cache_id = StringName("cache_%d" % i)
			cache.biome = Biome.at(g.x)
			cache.position = g
			cache.rotation.y = float(i) * 1.7
			folder.add_child(cache)
			break


func _spawn_fauna() -> void:
	var folder := Node3D.new()
	folder.name = "FaunaEsqueletal"
	add_child(folder)
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	# Raias-manta: recife fundo e cristais.
	for c: Vector3 in [Vector3(-45.0, -16.0, -20.0), Vector3(14.0, -22.0, 24.0), Vector3(40.0, -26.0, -30.0)]:
		_add(folder, SkeletalFauna.Species.MANTA, c, rng.randf_range(20.0, 28.0), rng.randf_range(0.0, TAU))
	# Golfinhos: perto da superfície sobre o recife.
	for c: Vector3 in [Vector3(-60.0, -6.0, 30.0), Vector3(-30.0, -6.0, -30.0)]:
		_add(folder, SkeletalFauna.Species.GOLFINHO, c, rng.randf_range(16.0, 24.0), rng.randf_range(0.0, TAU))
	# Tubarões patrulham a fronteira do abismo.
	for c: Vector3 in [Vector3(50.0, -34.0, 0.0), Vector3(72.0, -40.0, -22.0)]:
		_add(folder, SkeletalFauna.Species.TUBARAO, c, rng.randf_range(24.0, 32.0), rng.randf_range(0.0, TAU))
	# Baleia antiga, longe, no abismo.
	_add(folder, SkeletalFauna.Species.BALEIA, Vector3(76.0, -46.0, 28.0), 46.0, 0.6)
	# Cardumes esqueletais no Jardim de Cristais e no recife.
	var species := [SkeletalFauna.Species.PEIXE_A, SkeletalFauna.Species.PEIXE_B, SkeletalFauna.Species.PEIXE_C]
	var schools := [Vector3(10.0, -14.0, -8.0), Vector3(32.0, -18.0, 12.0), Vector3(-20.0, -10.0, 20.0)]
	for s in schools.size():
		for i in 9:
			var f := _add(folder, species[(s + i) % 3], schools[s] + Vector3(0, rng.randf_range(-1.5, 1.5), 0),
				rng.randf_range(3.5, 7.5), float(i) / 9.0 * TAU)
			f.flees_player = true


func _add(parent: Node3D, kind: SkeletalFauna.Species, center: Vector3, radius: float, phase: float) -> SkeletalFauna:
	var f := SkeletalFauna.new()
	f.species = kind
	f.home_pos = center
	f.orbit_radius = radius
	f.phase = phase
	f.position = center + Vector3(cos(phase) * radius, 0.0, sin(phase) * radius)
	parent.add_child(f)
	return f


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 0.5
	if _player == null or not is_instance_valid(_player):
		_player = _find_player(self)
		if _player == null:
			return
	var biome := Biome.at(_player.global_position.x, _player.global_position.z)
	if biome != _last_biome:
		_last_biome = biome
		Inventory.enter_zone(Biome.id_of(biome), Biome.name_of(biome))


static func _find_player(from: Node) -> Node3D:
	var n := from.get_parent()
	while n != null:
		var p := n.get_node_or_null("Jogador") as Node3D
		if p != null:
			return p
		n = n.get_parent()
	return null


## Cache aberto mais próximo (para a seta do sonar no HUD) ou null.
static func nearest_cache(tree: SceneTree, from: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for n in tree.get_nodes_in_group(&"deep_cache"):
		var c := n as SupplyCache
		if c == null or Inventory.caches_opened.has(c.cache_id):
			continue
		var d := c.global_position.distance_squared_to(from)
		if d < best_d:
			best_d = d
			best = c
	return best
