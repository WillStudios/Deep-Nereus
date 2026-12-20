extends Node
## Captura opcional com Forward+. Defina NEREUS_PREVIEW_PATH para a pasta de saída.

func _ready() -> void:
	call_deferred("capture")

func capture() -> void:
	var out := OS.get_environment("NEREUS_PREVIEW_PATH")
	if out.is_empty():
		get_tree().quit(1)
		return
	Inventory.upgrades[&"submersivel"] = true
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	for i in 30:
		await get_tree().process_frame
	var hud := main.get_node_or_null("Jogador/Hud") as CanvasLayer
	if hud != null:
		hud.visible = false
	var camera := Camera3D.new()
	main.add_child(camera)
	camera.far = 500
	camera.current = true
	var sub := get_tree().get_first_node_in_group(&"deep_submersivel") as Node3D
	if sub != null:
		camera.global_position = sub.global_position + Vector3(4, 2, 6)
		camera.look_at(sub.global_position)
		for i in 30:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join("sub.png"))
	var cave := main.get_node_or_null("MundoVivo/ExpedicaoEDEN/CavernaCristalina") as Node3D
	if cave != null:
		var world := main.get_node("MundoVivo") as WorldPopulator
		var view_pos := cave.global_position + Vector3(5, 4, 10)
		var floor_pos := world._ground_at(view_pos.x, view_pos.z)
		print("CAVERNA ", cave.global_position, " CAMERA ", view_pos, " TERRENO ", floor_pos)
		view_pos.y = maxf(view_pos.y, floor_pos.y + 3.0)
		camera.global_position = view_pos
		camera.look_at(cave.global_position + Vector3.UP * 2)
		for i in 30:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join("caverna.png"))
	get_tree().quit()
