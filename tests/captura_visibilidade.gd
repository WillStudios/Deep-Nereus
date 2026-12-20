extends Node
## Captura opcional da visibilidade na superfície e durante o mergulho.

func _ready() -> void:
	call_deferred("_capture")

func _capture() -> void:
	var out := OS.get_environment("NEREUS_PREVIEW_PATH")
	if out.is_empty():
		get_tree().quit(1)
		return
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	for i in 30:
		await get_tree().process_frame
	var hud := main.get_node_or_null("Jogador/Hud") as CanvasLayer
	if hud != null:
		hud.visible = false
	var camera := Camera3D.new()
	main.add_child(camera)
	camera.current = true
	camera.global_position = Vector3(-58, -0.6, 12)
	camera.look_at(Vector3(-42, -24, -15))
	for i in 30:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("vis_superficie.png"))
	camera.global_position = Vector3(-58, -12, 12)
	camera.look_at(Vector3(-45, -25, -10))
	for i in 30:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("vis_mergulho.png"))
	get_tree().quit()
