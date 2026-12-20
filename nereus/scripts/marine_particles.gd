class_name MarineParticles
extends CPUParticles3D
## Etapa 10 — Neve marinha em suspensão + bolhas do jogador submerso.

var _bubbles: CPUParticles3D
var _cam: Camera3D
var _player: DeepPlayer
var _was_under := false


func _ready() -> void:
	name = "NeveMarinha"
	amount = 120
	lifetime = 18.0
	randomness = 1.0
	emitting = false
	local_coords = false
	gravity = Vector3(0.02, -0.012, 0.02)
	initial_velocity_min = 0.02
	initial_velocity_max = 0.08
	scale_amount_min = 0.024
	scale_amount_max = 0.065
	emission_shape = EMISSION_SHAPE_BOX
	emission_box_extents = Vector3(11.0, 7.0, 11.0)

	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.albedo_color = Color(0.76, 0.88, 0.88, 0.42)
	mat.albedo_texture = _soft_dot()
	material_override = mat

	_bubbles = CPUParticles3D.new()
	_bubbles.name = "BolhasMergulhador"
	_bubbles.amount = 28
	_bubbles.lifetime = 3.2
	_bubbles.randomness = 0.8
	_bubbles.emitting = false
	_bubbles.local_coords = false
	_bubbles.gravity = Vector3(0.0, 0.72, 0.0)
	_bubbles.initial_velocity_min = 0.12
	_bubbles.initial_velocity_max = 0.35
	_bubbles.direction = Vector3(0.0, 1.0, 0.0)
	_bubbles.spread = 24.0
	_bubbles.scale_amount_min = 0.02
	_bubbles.scale_amount_max = 0.06
	_bubbles.emission_shape = EMISSION_SHAPE_SPHERE
	_bubbles.emission_sphere_radius = 1.4
	_bubbles.mesh = quad
	var bmat := mat.duplicate() as StandardMaterial3D
	bmat.albedo_color = Color(0.84, 0.94, 0.95, 0.58)
	_bubbles.material_override = bmat
	add_child(_bubbles)


func _soft_dot() -> ImageTexture:
	var s := 24
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var c := float(s - 1) * 0.5
	for y in s:
		for x in s:
			var d := Vector2(float(x) - c, float(y) - c).length() / c
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
	return ImageTexture.create_from_image(img)


func _process(_delta: float) -> void:
	if _cam == null or not is_instance_valid(_cam):
		_cam = get_viewport().get_camera_3d()
		if _cam == null:
			return
	if _player == null or not is_instance_valid(_player):
		var root := get_tree().current_scene
		if root != null:
			_player = root.get_node_or_null("Jogador") as DeepPlayer

	global_position = _cam.global_position
	var dry_inside := _player != null and _player.inside_capsule
	var wy := OceanWaves.height_at(_cam.global_position.x, _cam.global_position.z)
	var under := (not dry_inside) and (_cam.global_position.y < wy - 0.15)
	if under != _was_under or (dry_inside and visible):
		_was_under = under
		emitting = under
		visible = under
		if _bubbles != null:
			_bubbles.emitting = under
			_bubbles.visible = under
