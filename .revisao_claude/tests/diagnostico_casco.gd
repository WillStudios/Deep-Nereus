extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene := (load("res://scenes/capsula.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	for item in scene.find_children("*", "MeshInstance3D", true, false):
		var mi := item as MeshInstance3D
		if mi.mesh != null and (str(mi.name).begins_with("Original") or mi.name == &"CabineInterior"):
			print("MALHA ", mi.name, " ", scene.global_transform.affine_inverse() * mi.global_transform * mi.mesh.get_aabb())
	for path in ["CascoDanificado", "CabineInterior", "MolduraEscotilha"]:
		var node := scene.get_node_or_null(path)
		if node == null:
			continue
		var bounds := AABB()
		var first := true
		for item in node.find_children("*", "MeshInstance3D", true, false):
			var mi := item as MeshInstance3D
			if mi.mesh == null:
				continue
			var box: AABB = scene.global_transform.affine_inverse() * mi.global_transform * mi.mesh.get_aabb()
			bounds = box if first else bounds.merge(box)
			first = false
		print(path, " ", bounds)
	scene.queue_free()
	quit()
