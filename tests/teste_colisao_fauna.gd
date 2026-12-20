extends Node3D
## Verifica contato físico com cada espécie e movimento varrido.

var failures := 0

func check(ok: bool, label: String) -> void:
	print("[PASS] " if ok else "[FAIL] ", label)
	if not ok:
		failures += 1

func _ready() -> void:
	call_deferred("run")

func run() -> void:
	for kind in 7:
		var fish := SkeletalFauna.new()
		fish.species = kind
		fish.position = Vector3(1000, -50, kind * 40)
		add_child(fish)
		fish.set_physics_process(false)
		await get_tree().physics_frame
		await get_tree().physics_frame
		fish._update_solid_pose()
		var body := fish._solid_body
		check(body != null and body.get_child_count() >= 3, "Volumes físicos da espécie %d" % kind)
		if body == null:
			continue
		var bounds: AABB = preload("res://scripts/marine_model.gd")._bounds(fish._model, Transform3D.IDENTITY)
		var valid_pose := true
		for child in body.get_children():
			var volume := child as CollisionShape3D
			if volume != null and not bounds.grow(bounds.size.length() * 0.15).has_point(volume.position):
				valid_pose = false
		check(valid_pose, "Volumes acompanham a pose da espécie %d" % kind)
		var shape := body.get_child(2) as CollisionShape3D
		var center := shape.global_position
		var query := PhysicsRayQueryParameters3D.create(center + Vector3.RIGHT * 12, center - Vector3.RIGHT * 12, 1)
		query.collide_with_areas = false
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		check(not hit.is_empty() and hit.get("collider") == body, "Raio detecta espécie %d" % kind)
		var probe := CharacterBody3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = 0.25
		var col := CollisionShape3D.new()
		col.shape = sphere
		probe.add_child(col)
		add_child(probe)
		probe.collision_layer = 0
		probe.global_position = center + Vector3.RIGHT * 12
		await get_tree().physics_frame
		var contact := probe.move_and_collide(Vector3.LEFT * 24)
		check(contact != null and contact.get_collider() == body, "Jogador colide com espécie %d" % kind)
		probe.queue_free()
		fish.queue_free()
	print("RESUMO_COLISAO_FAUNA: FAIL=%d" % failures)
	get_tree().quit(1 if failures else 0)
