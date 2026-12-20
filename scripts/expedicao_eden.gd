class_name ExpedicaoEden
extends Node3D
## Marcos únicos, sinais de rádio e sistemas de exploração da expedição.

var _player: DeepPlayer
var _titan: Node3D
var _timer := 0.0

func setup(ground: Callable, player: DeepPlayer) -> void:
	_player = player
	name = "ExpedicaoEDEN"
	var build := ConstrucaoEden.new()
	build.name = "ConstrucaoEDEN"
	add_child(build)
	build.setup(player)
	var sub := Submersivel.new()
	sub.position = Vector3(-67, -4.5, 15)
	add_child(sub)
	if Inventory.sub_transform is Transform3D:
		sub.global_transform = Inventory.sub_transform
	var spots := [Vector2(-52, -19), Vector2(12, -32), Vector2(70, 12)]
	for i in spots.size():
		var spot: Vector2 = spots[i]
		var floor_pos: Vector3 = ground.call(spot.x, spot.y)
		if is_equal_approx(floor_pos.y, -30.0):
			# A consulta do mapa usa -30 como alternativa quando não encontra terreno.
			floor_pos = ground.call(spot.x + 2.0, spot.y + 2.0)
		var site := Node3D.new()
		site.name = ["Naufragio", "CavernaCristalina", "EstacaoAbissal"][i]
		site.position = floor_pos
		add_child(site)
		match i:
			0: _wreck(site)
			1: _crystal_cave(site, ground)
			2: _station(site)
		var radio := RadioEden.new()
		radio.station_id = i
		radio.position = Vector3(0, 0.12, 1.8)
		site.add_child(radio)
		_clear_landmark_flora(floor_pos, 17.0 if i == 1 else 6.0)

func _clear_landmark_flora(center: Vector3, radius: float) -> void:
	# Mantém os acessos visíveis e navegáveis entre as plantas instanciadas.
	var world := get_parent()
	if world == null:
		return
	for node in world.find_children("*", "MultiMeshInstance3D", true, false):
		var instance := node as MultiMeshInstance3D
		var data := instance.multimesh
		if data == null or data.transform_format != MultiMesh.TRANSFORM_3D:
			continue
		for i in data.instance_count:
			var pose := data.get_instance_transform(i)
			var p := instance.to_global(pose.origin)
			var horizontal := Vector2(p.x - center.x, p.z - center.z + radius * 0.25)
			if horizontal.length() < radius and absf(p.y - center.y) < 12.0:
				pose.origin.y -= 2000.0
				data.set_instance_transform(i, pose)

func _material(color: Color, glow := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.66
	m.metallic = 0.25
	if glow:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 1.3
	return m

func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.position = pos
	parent.add_child(n)
	return n

func _beam(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material, solid := true) -> void:
	var pipe := CylinderMesh.new()
	pipe.top_radius = radius
	pipe.bottom_radius = radius
	pipe.height = a.distance_to(b)
	var n := _mesh(parent, pipe, (a + b) * 0.5, mat)
	n.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))
	if solid:
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = a.distance_to(b)
		col.shape = shape
		body.add_child(col)
		n.add_child(body)

func _wreck(site: Node3D) -> void:
	var hull := _material(Color(0.27, 0.22, 0.18))
	var trim := _material(Color(0.66, 0.30, 0.12))
	# Costelas abertas permitem atravessar os restos do cargueiro.
	var wreck := Node3D.new()
	wreck.position = Vector3(0, 0.2, -2.5)
	wreck.rotation.y = 0.35
	site.add_child(wreck)
	for i in 6:
		var z := -8.0 + i * 2.1
		for side: float in [-1.0, 1.0]:
			_beam(wreck, Vector3(0, 0.1, z), Vector3(side * 2.6, 1.2, z), 0.20, hull)
			_beam(wreck, Vector3(side * 2.6, 1.2, z), Vector3(side * 2.9, 3.5 - i * 0.17, z), 0.18, trim)
	for side: float in [-1.0, 1.0]:
		_beam(wreck, Vector3(side * 2.6, 1.2, -8), Vector3(side * 2.6, 1.2, 2.5), 0.22, hull)

func _crystal_cave(site: Node3D, ground: Callable) -> void:
	var rock := preload("res://scripts/rochas_procedurais.gd").material()
	var stones: Array[ArrayMesh] = []
	for i in 4:
		stones.append(preload("res://scripts/rochas_procedurais.gd").make(751 + i * 17))
	var crystal := _material(Color(0.22, 0.73, 0.79), true)
	crystal.emission_energy_multiplier = 0.8
	var violet := _material(Color(0.52, 0.39, 0.78), true)
	violet.emission_energy_multiplier = 0.65
	var rng := RandomNumberGenerator.new()
	rng.seed = 8371
	var shard := CylinderMesh.new()
	shard.radial_segments = 5
	shard.top_radius = 0.02
	shard.bottom_radius = 0.32
	shard.height = 1.45
	for ring in 3:
		var z := -2.0 - float(ring) * 4.5
		var floor_pos: Vector3 = ground.call(site.global_position.x, site.global_position.z + z)
		var h := clampf(floor_pos.y - site.global_position.y, -4.0, 4.0)
		for i in 9:
			var a := PI * float(i) / 8.0
			var p := Vector3(cos(a) * (5.0 - ring * 0.35), h + sin(a) * 5.2, z)
			var n := _mesh(site, stones[(i + ring * 3) % stones.size()], p, rock)
			n.scale = Vector3(rng.randf_range(1.45, 1.8), rng.randf_range(1.35, 1.7), rng.randf_range(1.9, 2.5))
			n.rotation = Vector3(rng.randf_range(-0.15, 0.15), rng.randf_range(-0.5, 0.5), rng.randf_range(-0.18, 0.18))
			var body := StaticBody3D.new()
			var col := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = Vector3(2.35, 2.35, 3.4)
			col.shape = shape
			body.add_child(col)
			body.position = p
			site.add_child(body)
			if i % 2 == 0:
				for j in 3:
					var tip := _mesh(site, shard, p + Vector3((j - 1) * 0.31, 0.5, 1.35), crystal if j != 1 else violet)
					tip.scale = Vector3.ONE * rng.randf_range(0.54, 1.0)
					tip.rotation = Vector3(0.35, 0, cos(a) * 0.4 + (j - 1) * 0.20)
	for x: float in [-3.0, 3.0]:
		var light := OmniLight3D.new()
		light.position = Vector3(x, 2.1, -1.5)
		light.light_color = Color(0.42, 0.76, 0.87)
		light.light_energy = 7.0
		light.omni_range = 14.0
		site.add_child(light)
	var warm := OmniLight3D.new()
	warm.position = Vector3(0, 2.8, 2.0)
	warm.light_color = Color(1.0, 0.67, 0.40)
	warm.light_energy = 3.0
	warm.omni_range = 8.0
	site.add_child(warm)
	var rear := OmniLight3D.new()
	rear.position = Vector3(0, 2.8, -9.0)
	rear.light_color = Color(0.48, 0.43, 0.95)
	rear.light_energy = 5.0
	rear.omni_range = 10.0
	site.add_child(rear)

func _station(site: Node3D) -> void:
	var metal := _material(Color(0.20, 0.28, 0.31))
	var glow := _material(Color(0.20, 0.77, 0.76), true)
	for x: float in [-3.0, 3.0]:
		_beam(site, Vector3(x, 0, -2), Vector3(x * 0.75, 4.2, -2), 0.30, metal)
	_beam(site, Vector3(-2.3, 4.2, -2), Vector3(2.3, 4.2, -2), 0.30, metal)
	_beam(site, Vector3(-2.1, 3.8, -1.7), Vector3(2.1, 3.8, -1.7), 0.065, glow, false)
	for x: float in [-3.0, 3.0]:
		_beam(site, Vector3(x, 0, -5), Vector3(x, 2.8, -5), 0.22, metal)

func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0 or _player == null:
		return
	_timer = 1.0
	if Inventory.titan_seen:
		return
	for title in RadioEden.TITLES:
		if not Inventory.lore_found.has(title):
			return
	if _titan == null or not is_instance_valid(_titan):
		var titans := get_tree().get_nodes_in_group(&"deep_titan")
		if not titans.is_empty():
			_titan = titans[0] as Node3D
	if _titan != null and _player.global_position.distance_to(_titan.global_position) < 34.0:
		Inventory.titan_seen = true
		Inventory.changed.emit()
		Inventory.notify.emit("TITÃ observado. Retorne à cápsula para arquivar.", Color(0.52, 0.91, 0.82))
