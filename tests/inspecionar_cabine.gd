extends SceneTree

func _initialize() -> void:
	call_deferred("inspect")

func inspect() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(main)
	current_scene = main
	for i in 12:
		await physics_frame
	var player := main.get_node("Jogador") as Node3D
	var capsule := main.get_node("Capsula") as Node3D
	var door_center := capsule.to_global(Vector3(0, 2.78, 4.97))
	for n in main.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		var box: AABB = mi.global_transform * mi.mesh.get_aabb()
		if box.grow(0.12).has_point(door_center):
			print("DOOR ", mi.get_path(), " ", box, " ", mi.mesh.get_class())
			if mi.name == &"PortaEscotilha":
				for surface in mi.mesh.get_surface_count():
					var mat := mi.get_active_material(surface) as StandardMaterial3D
					print("SURFACE ", surface, " ", mi.mesh.surface_get_name(surface), " ", 
						[mat.albedo_color, mat.metallic, mat.roughness, mat.transparency] if mat != null else "none")
	for item in get_nodes_in_group("deep_collectible"):
		if item.global_position.distance_to(player.global_position) < 12.0:
			print("ITEM ", item.item_id, " ", item.global_position, " ", item.mesh_path)
	for node in main.find_children("*", "VisualInstance3D", true, false):
		var visual := node as VisualInstance3D
		if visual.is_visible_in_tree() and visual.global_position.distance_to(player.global_position) < 5.0:
			print("VIS ", visual.get_path(), " ", visual.global_position, " ", visual.get_class(),
				" ", (visual.mesh.get_class() if visual is MeshInstance3D and visual.mesh != null else ""))
	quit()
