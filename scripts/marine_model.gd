extends RefCounted
## Centraliza modelos GLB importados e ajusta o tamanho sem deformar a malha.

const SWIM_SHADER := preload("res://shaders/vida_marinha.gdshader")
const SWIM_SHADER_NO_NORMAL := preload("res://shaders/vida_marinha_sem_normal.gdshader")
static var _scenes: Dictionary = {}
static var _shared_swim_materials: Dictionary = {}

static func enable_swim(pivot: Node3D, kind: int) -> void:
	if pivot == null:
		return
	var materials: Array[ShaderMaterial] = []
	for item in pivot.find_children("*", "MeshInstance3D", true, false):
		var mesh := item as MeshInstance3D
		if mesh.mesh == null:
			continue
		for i in mesh.mesh.get_surface_count():
			var original := mesh.get_active_material(i) as StandardMaterial3D
			if original == null:
				continue
			var material_kind := 8 if kind == 6 and mesh.name == &"geometry_0" else kind
			if kind == 6 and original.resource_name == "Fish markings | pale seafoam":
				material_kind = 9
			var key := str(original.get_instance_id()) + "/" + str(material_kind)
			if kind != 1 and _shared_swim_materials.has(key):
				var shared := _shared_swim_materials[key] as ShaderMaterial
				mesh.set_surface_override_material(i, shared)
				materials.append(shared)
				continue
			var mat := ShaderMaterial.new()
			mat.shader = SWIM_SHADER if original.normal_enabled and original.normal_texture != null else SWIM_SHADER_NO_NORMAL
			mat.set_shader_parameter("motion_kind", material_kind)
			mat.set_shader_parameter("base_color", original.albedo_color)
			mat.set_shader_parameter("roughness_value", original.roughness)
			mat.set_shader_parameter("metallic_value", original.metallic)
			if original.emission_enabled:
				mat.set_shader_parameter("emission_color", original.emission)
				mat.set_shader_parameter("emission_energy", original.emission_energy_multiplier)
			mat.set_shader_parameter("has_normal", original.normal_enabled and original.normal_texture != null)
			mat.set_shader_parameter("normal_strength", original.normal_scale)
			mat.set_shader_parameter("has_orm", original.roughness_texture != null)
			mat.set_shader_parameter("roughness_channel", int(original.roughness_texture_channel))
			if original.albedo_texture != null:
				mat.set_shader_parameter("albedo_tex", original.albedo_texture)
			if original.normal_texture != null:
				mat.set_shader_parameter("normal_tex", original.normal_texture)
			if original.roughness_texture != null:
				mat.set_shader_parameter("orm_tex", original.roughness_texture)
			mesh.set_surface_override_material(i, mat)
			materials.append(mat)
			if kind != 1:
				_shared_swim_materials[key] = mat
	pivot.set_meta("swim_materials", materials)

static func set_swim_time(pivot: Node3D, time: float) -> void:
	if pivot == null or not pivot.has_meta("swim_materials"):
		return
	for mat: ShaderMaterial in pivot.get_meta("swim_materials"):
		mat.set_shader_parameter("swim_time", time)

## Varre o volume físico antes de mover e desliza ao longo dos obstáculos.
static func swim_move(parent: Node3D, body: PhysicsBody3D, motion: Vector3) -> void:
	if body == null or motion.length_squared() < 0.0000001:
		return
	var from := body.global_transform
	var origin := from.origin
	var remaining := motion
	for i in 3:
		if remaining.length_squared() < 0.0000001:
			break
		var hit := KinematicCollision3D.new()
		if not body.test_move(from, remaining, hit, 0.025, true):
			from.origin += remaining
			break
		from.origin += hit.get_travel()
		remaining = hit.get_remainder().slide(hit.get_normal())
	parent.global_position += from.origin - origin

static func make(path: String, longest_side: float, facing_y: float = 0.0) -> Node3D:
	if not _scenes.has(path):
		_scenes[path] = load(path)
	var scene := _scenes[path] as PackedScene
	if scene == null:
		return null
	var model := scene.instantiate() as Node3D
	if model == null:
		return null
	var bounds := _bounds(model, Transform3D.IDENTITY)
	if bounds.size.length_squared() < 0.00001:
		model.free()
		return null
	var extent := maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
	var content := Node3D.new()
	content.rotation.y = facing_y
	var scaled := Node3D.new()
	var factor := longest_side / extent
	scaled.scale = Vector3.ONE * factor
	scaled.position = -bounds.get_center() * factor
	content.add_child(scaled)
	scaled.add_child(model)
	var pivot := Node3D.new()
	pivot.add_child(content)
	return pivot

static func _bounds(node: Node, parent_transform: Transform3D) -> AABB:
	var current := parent_transform
	if node is Node3D:
		current = parent_transform * (node as Node3D).transform
	var result := AABB()
	if node is MeshInstance3D:
		var mesh := node as MeshInstance3D
		if mesh.mesh != null:
			result = current * mesh.mesh.get_aabb()
	for child in node.get_children():
		var child_bounds := _bounds(child, current)
		if child_bounds.size.length_squared() > 0.00001:
			result = child_bounds if result.size.length_squared() < 0.00001 else result.merge(child_bounds)
	return result

static func make_body(parent: Node3D) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.name = "ColisaoCriatura"
	body.sync_to_physics = false
	body.collision_layer = 1
	body.collision_mask = 1
	parent.add_child(body)
	return body

static func sphere(body: PhysicsBody3D, center: Vector3, radius: float) -> void:
	var shape := SphereShape3D.new()
	shape.radius = radius
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = center
	body.add_child(collider)

static func box(body: PhysicsBody3D, center: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = center
	body.add_child(collider)

static func ground_y(owner: Node3D, x: float, z: float, fallback: float) -> float:
	var world := owner.get_world_3d()
	if world == null or world.direct_space_state == null:
		return fallback
	var query := PhysicsRayQueryParameters3D.create(Vector3(x, 15, z), Vector3(x, -180, z), 1)
	query.collide_with_areas = false
	var excluded: Array[RID] = []
	for i in 32:
		var hit := world.direct_space_state.intersect_ray(query)
		if hit.is_empty():
			break
		var body := hit.get("collider") as CollisionObject3D
		if body == null:
			break
		if body.name == &"DeepMapaTerreno_col":
			return (hit["position"] as Vector3).y
		excluded.append(body.get_rid())
		query.exclude = excluded
	return fallback
