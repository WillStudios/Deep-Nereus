class_name CollectibleItem
extends Area3D
## Recurso coletável 3D (ferro, cobre, ouro, cristal, amostra orgânica).
## Suporta tanto .glb (PackedScene — Kenney Nature Kit) quanto .obj (Mesh).
## Ao apertar E perto, voa suavemente até a câmera e entra no Inventário.

var item_id: StringName = &"ferro"
var mesh_path := ""
var glowing_cyan := false

var _collected := false
var _light: OmniLight3D
var _visual: Node3D
var _t := 0.0


func _ready() -> void:
	add_to_group(&"deep_interactive")
	add_to_group(&"deep_collectible")
	monitorable = true
	monitoring = false

	var mat := _build_item_material()
	if ResourceLoader.exists(mesh_path):
		var res := load(mesh_path)
		if res is PackedScene:
			var inst := (res as PackedScene).instantiate() as Node3D
			if inst != null:
				inst.name = "Malha"
				inst.scale = _item_scale()
				if mat != null:
					_apply_material_recursive(inst, mat)
				add_child(inst)
				_visual = inst
		elif res is Mesh:
			var m := res as Mesh
			var mi := MeshInstance3D.new()
			mi.name = "Malha"
			mi.mesh = m
			# Apoia a base exata da malha sobre o terreno (sem flutuar nem afundar).
			var aabb := m.get_aabb()
			mi.position.y = -aabb.position.y
			if mat != null:
				mi.material_override = mat
			add_child(mi)
			_visual = mi

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.0
	col.shape = sph
	col.position = Vector3(0.0, 0.35, 0.0)
	add_child(col)

	if glowing_cyan or item_id == &"amostra_organica":
		_light = OmniLight3D.new()
		_light.light_color = Color(0.48, 0.94, 0.98) if glowing_cyan else Color(0.42, 0.92, 0.62)
		_light.light_energy = 1.4 if glowing_cyan else 0.95
		_light.omni_range = 7.5 if glowing_cyan else 5.5
		_light.shadow_enabled = false
		_light.position = Vector3(0.0, 0.45, 0.0)
		add_child(_light)


func _item_scale() -> Vector3:
	match item_id:
		&"cristal": return Vector3(0.85, 1.35, 0.85)
		&"amostra_organica": return Vector3(1.25, 1.25, 1.25)
		_: return Vector3(1.15, 1.15, 1.15)


func _build_item_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	match item_id:
		&"ferro":
			mat.albedo_color = Color(0.46, 0.50, 0.54)
			mat.metallic = 0.72
			mat.roughness = 0.38
		&"cobre":
			mat.albedo_color = Color(0.76, 0.44, 0.24)
			mat.metallic = 0.78
			mat.roughness = 0.34
		&"ouro":
			mat.albedo_color = Color(0.92, 0.74, 0.24)
			mat.metallic = 0.88
			mat.roughness = 0.26
		&"cristal":
			mat.albedo_color = Color(0.45, 0.88, 0.92, 0.86)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.roughness = 0.14
			mat.emission_enabled = true
			mat.emission = Color(0.42, 0.92, 0.96)
			mat.emission_energy_multiplier = 1.85
		&"amostra_organica":
			mat.albedo_color = Color(0.36, 0.78, 0.52)
			mat.roughness = 0.45
			mat.emission_enabled = true
			mat.emission = Color(0.32, 0.84, 0.56)
			mat.emission_energy_multiplier = 0.85
		_:
			return null
	return mat


func _apply_material_recursive(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = mat
	for child in node.get_children():
		_apply_material_recursive(child, mat)


func _process(delta: float) -> void:
	if _collected:
		return
	_t += delta
	if _light != null:
		var base := 1.15 if glowing_cyan else 0.75
		_light.light_energy = base + 0.40 * (0.5 + 0.5 * sin(_t * 1.6))
	if _visual != null and (glowing_cyan or item_id == &"amostra_organica"):
		_visual.position.y = sin(_t * 1.8) * 0.06


func interact_label() -> String:
	if _collected:
		return ""
	return "E — Coletar %s" % Inventory.display_name(item_id)


func on_interact(player: DeepPlayer) -> void:
	if _collected:
		return
	_collected = true
	remove_from_group(&"deep_interactive")
	monitorable = false
	Inventory.add(item_id, 1)

	var target_pos := player.camera.global_position + (-player.camera.global_transform.basis.z * 0.35) if player != null and player.camera != null else global_position
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "global_position", target_pos, 0.28)
	tw.tween_property(self, "scale", Vector3(0.08, 0.08, 0.08), 0.28)
	tw.finished.connect(queue_free)
