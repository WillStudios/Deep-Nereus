class_name ConstrucaoEden
extends Node3D
## Modo de construção sobre o fundo marinho. B alterna, Q gira, clique instala.

var _player: DeepPlayer
var _ghost: MeshInstance3D
var _ghost_mat: StandardMaterial3D
var _label: Label
var _layer: CanvasLayer
var _active := false
var _kind := 0
var _angle := 0.0
var _valid := false
var _placement := Transform3D.IDENTITY

func setup(player: DeepPlayer) -> void:
	_player = player
	for record: Dictionary in Inventory.built_modules:
		if record.get("transform") is Transform3D:
			_spawn(int(record.get("kind", 0)), record["transform"])
	_ghost = MeshInstance3D.new()
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost.material_override = _ghost_mat
	add_child(_ghost)
	_ghost.visible = false
	_update_ghost_mesh()
	_layer = CanvasLayer.new()
	_layer.layer = 10
	add_child(_layer)
	_label = Label.new()
	_label.position = Vector2(24, 96)
	_label.add_theme_color_override("font_color", Color(0.63, 0.94, 0.85))
	_label.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.07))
	_label.add_theme_constant_override("outline_size", 4)
	_layer.add_child(_label)
	_label.visible = false

func _spawn(kind: int, pose: Transform3D) -> void:
	if kind < 0 or kind >= ModuloEden.NAMES.size():
		return
	var module := ModuloEden.new()
	module.kind = kind
	module.transform = global_transform.affine_inverse() * pose
	add_child(module)

func _input(event: InputEvent) -> void:
	if _player == null or _player.controls_locked or _player.inside_capsule:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_B:
				_active = not _active
			KEY_Q:
				if not _active: return
				_angle = fmod(_angle + PI * 0.5, TAU)
			KEY_1, KEY_2, KEY_3:
				if not _active: return
				_kind = int(event.keycode) - int(KEY_1)
				_update_ghost_mesh()
			_:
				return
		_ghost.visible = _active
		_label.visible = _active
		get_viewport().set_input_as_handled()
	elif _active and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_try_place()
		get_viewport().set_input_as_handled()

func _try_place() -> bool:
	if not _valid or not _can_afford():
		return false
	for id: StringName in ModuloEden.COSTS[_kind]:
		Inventory.consume(id, ModuloEden.COSTS[_kind][id])
	_spawn(_kind, _placement)
	Inventory.built_modules.append({"kind": _kind, "transform": _placement})
	Inventory.notify.emit("Módulo instalado. Salve na cápsula.", Color(0.5, 0.9, 0.75))
	return true

func _fits_terrain(pose: Transform3D, size: Vector3, space: PhysicsDirectSpaceState3D) -> bool:
	for x: float in [-0.42, 0.42]:
		for z: float in [-0.42, 0.42]:
			var corner := pose * Vector3(size.x * x, 0, size.z * z)
			var ray := PhysicsRayQueryParameters3D.create(corner + Vector3.UP * 4.0, corner - Vector3.UP * 4.0, 1)
			ray.exclude = [_player.get_rid()]
			var hit := space.intersect_ray(ray)
			if hit.is_empty():
				return false
			var body := hit.get("collider") as CollisionObject3D
			if body == null or body.name != &"DeepMapaTerreno_col":
				return false
			if absf((hit["position"] as Vector3).y - pose.origin.y) > 0.8:
				return false
	return true

func _update_ghost_mesh() -> void:
	if _ghost == null:
		return
	var box := BoxMesh.new()
	box.size = ModuloEden.SIZES[_kind]
	_ghost.mesh = box

func _can_afford() -> bool:
	for id: StringName in ModuloEden.COSTS[_kind]:
		if Inventory.count(id) < int(ModuloEden.COSTS[_kind][id]):
			return false
	return true

func _physics_process(_delta: float) -> void:
	if not _active or _player == null:
		return
	if _player.controls_locked or _player.inside_capsule:
		_active = false
		_ghost.visible = false
		_label.visible = false
		return
	var cam := _player.camera
	var origin := cam.global_position
	var ray := PhysicsRayQueryParameters3D.create(origin, origin - cam.global_basis.z * 18.0, 1)
	ray.exclude = [_player.get_rid()]
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(ray)
	_valid = false
	if not hit.is_empty():
		var body := hit.get("collider") as CollisionObject3D
		var normal: Vector3 = hit["normal"]
		if body != null and body.name == &"DeepMapaTerreno_col" and normal.y > 0.7:
			var pos: Vector3 = hit["position"]
			_placement = Transform3D(Basis(Vector3.UP, _angle), pos + Vector3.UP * 0.12)
			var size: Vector3 = ModuloEden.SIZES[_kind]
			var box := BoxShape3D.new()
			box.size = size * 0.95
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = box
			query.transform = _placement * Transform3D(Basis.IDENTITY, Vector3.UP * size.y * 0.5)
			query.collision_mask = 1
			query.exclude = [_player.get_rid(), body.get_rid()]
			_valid = space.intersect_shape(query, 1).is_empty() and _fits_terrain(_placement, size, space)
			_ghost.global_transform = _placement * Transform3D(Basis.IDENTITY, Vector3.UP * size.y * 0.5)
			_ghost.visible = true
		else:
			_ghost.visible = false
	else:
		_ghost.visible = false
	_ghost_mat.albedo_color = Color(0.15, 0.90, 0.58, 0.25) if _valid and _can_afford() else Color(1.0, 0.28, 0.16, 0.27)
	var costs := PackedStringArray()
	for id: StringName in ModuloEden.COSTS[_kind]:
		costs.append("%s %d/%d" % [Inventory.display_name(id), Inventory.count(id), ModuloEden.COSTS[_kind][id]])
	_label.text = "CONSTRUÇÃO  /  %s\n%s\n1–3 módulo  ·  Q girar  ·  Clique instalar  ·  B fechar" % [ModuloEden.NAMES[_kind], "  ·  ".join(costs)]
