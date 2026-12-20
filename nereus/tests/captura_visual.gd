extends SceneTree
## Captura opcional para inspeção visual com o renderizador Forward+.

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	root.size = Vector2i(1280, 720)
	var scene := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for i in 35:
		await process_frame
	for layer in scene.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	var camera := Camera3D.new()
	scene.add_child(camera)
	camera.global_position = Vector3(-62.0, -7.0, 19.0)
	camera.look_at(Vector3(-53.0, -12.0, 3.0), Vector3.UP)
	camera.current = true
	for i in 25:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image != null:
		image.save_png("res://teste_visual.png")
	quit()
