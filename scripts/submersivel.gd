class_name Submersivel
extends AnimatableBody3D
## Veículo EDEN pilotável. A câmera e o painel pertencem ao veículo.

var piloting := false
var _pilot: DeepPlayer
var _cam: Camera3D
var _cockpit: Node3D
var _hud: CanvasLayer
var _readout: Label
var _velocity := Vector3.ZERO
var _yaw := 0.0
var _pitch := 0.0
var _cooldown := 0.0
var _old_layer := 1
var _old_mask := 1
var _prop: Node3D
var _lamp: SpotLight3D
var _wake: CPUParticles3D
var _boarding := false
var _dial_needle: Node3D

func _ready() -> void:
	add_to_group(&"deep_submersivel")
	add_to_group(&"deep_interactive")
	sync_to_physics = false
	name = "SubmersivelEDEN"
	# As formas ficam no corpo animável para a varredura de movimento.
	var shape := CapsuleShape3D.new()
	shape.radius = 0.92
	shape.height = 4.3
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.rotation.x = PI * 0.5
	add_child(collider)
	_build_model()
	_build_wake()
	_cam = Camera3D.new()
	_cam.position = Vector3(0, 0.25, -1.65)
	_cam.fov = 76
	_cam.far = 1000
	add_child(_cam)
	_cockpit = Node3D.new()
	_cam.add_child(_cockpit)
	_build_cockpit()
	_cockpit.visible = false
	_hud = CanvasLayer.new()
	_hud.layer = 12
	add_child(_hud)
	_readout = Label.new()
	_readout.position = Vector2(24, 64)
	_readout.add_theme_color_override("font_color", Color(0.55, 0.94, 0.86))
	_readout.add_theme_color_override("font_outline_color", Color(0.02, 0.07, 0.09))
	_readout.add_theme_constant_override("outline_size", 4)
	_hud.add_child(_readout)
	_hud.visible = false

func _mat(c: Color, metallic: float = 0.0, glow: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metallic
	m.roughness = 0.48
	m.emission_enabled = glow
	if glow:
		m.emission = c
		m.emission_energy_multiplier = 1.5
	return m

func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, scale_v := Vector3.ONE) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.position = pos
	n.scale = scale_v
	parent.add_child(n)
	return n

func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var b := BoxMesh.new()
	b.size = size
	_mesh(parent, b, pos, mat)

func _build_model() -> void:
	var orange := _mat(Color(0.87, 0.30, 0.09), 0.3)
	var dark := _mat(Color(0.06, 0.13, 0.17), 0.45)
	var shell := _mat(Color(0.69, 0.75, 0.69), 0.22)
	var glow := _mat(Color(0.18, 0.85, 0.77), 0.1, true)
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 32
	sphere.rings = 16
	_mesh(self, sphere, Vector3.ZERO, shell, Vector3(1.84, 1.84, 4.3))
	_mesh(self, sphere, Vector3(0, 0.28, -1.25), dark, Vector3(1.42, 1.25, 1.65))
	_mesh(self, sphere, Vector3(0, 0.36, -1.42), _mat(Color(0.12, 0.42, 0.46), 0.65), Vector3(1.20, 1.0, 1.42))
	var seal := TorusMesh.new()
	seal.inner_radius = 0.49
	seal.outer_radius = 0.55
	var windshield := _mesh(self, seal, Vector3(0, 0.36, -1.79), dark)
	windshield.rotation.x = PI * 0.5
	windshield.scale = Vector3(1.10, 1.0, 0.86)
	for z: float in [-0.65, 0.55]:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.84
		ring.outer_radius = 0.94
		var band := _mesh(self, ring, Vector3(0, 0, z), orange)
		band.rotation.x = PI * 0.5
	for side: float in [-1.0, 1.0]:
		_mesh(self, sphere, Vector3(side * 0.95, -0.17, 0.48), orange, Vector3(0.54, 0.58, 2.15))
		_box(self, Vector3(0.12, 0.09, 0.6), Vector3(side * 1.18, -0.12, 0.46), glow)
		_mesh(self, sphere, Vector3(side * 0.45, 0.15, -1.82), glow, Vector3(0.27, 0.24, 0.25))
		_box(self, Vector3(0.07, 0.30, 0.96), Vector3(side * 0.85, 0.20, 0.36), dark)
		var label := Label3D.new()
		label.text = "EDEN 07"
		label.font_size = 32
		label.pixel_size = 0.005
		label.modulate = Color(0.66, 0.88, 0.84)
		label.position = Vector3(side * 0.892, 0.21, 0.36)
		label.rotation.y = side * PI * 0.5
		add_child(label)
		_add_fin(side, orange)
		for i in 4:
			_mesh(self, sphere, Vector3(side * 0.84, 0.02 + i * 0.13, -0.68), dark, Vector3.ONE * 0.07)
	_prop = Node3D.new()
	_prop.position.z = 2.03
	add_child(_prop)
	var hub := TorusMesh.new()
	hub.inner_radius = 0.30
	hub.outer_radius = 0.40
	var rim := _mesh(self, hub, Vector3(0, 0, 2.04), dark)
	rim.rotation.x = PI * 0.5
	_box(_prop, Vector3(0.64, 0.08, 0.09), Vector3.ZERO, orange)
	_box(_prop, Vector3(0.08, 0.64, 0.09), Vector3.ZERO, orange)
	_lamp = SpotLight3D.new()
	_lamp.position = Vector3(0, 0.15, -1.95)
	_lamp.light_color = Color(0.62, 0.92, 1.0)
	_lamp.light_energy = 3.2
	_lamp.spot_range = 28.0
	_lamp.spot_angle = 40.0
	add_child(_lamp)

func _add_fin(side: float, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var points := [
		Vector3(side * 0.88, -0.34, 0.38), Vector3(side * 1.58, -0.34, 1.12), Vector3(side * 0.88, -0.34, 1.52),
		Vector3(side * 0.88, -0.43, 0.38), Vector3(side * 1.58, -0.40, 1.12), Vector3(side * 0.88, -0.43, 1.52)
	]
	var faces := [[0, 1, 2], [5, 4, 3], [0, 3, 4], [0, 4, 1], [1, 4, 5], [1, 5, 2], [2, 5, 3], [2, 3, 0]]
	for face: Array in faces:
		var order: Array = face if side > 0 else [face[2], face[1], face[0]]
		for index: int in order:
			st.add_vertex(points[index])
	st.generate_normals()
	_mesh(self, st.commit(), Vector3.ZERO, mat)

func _build_cockpit() -> void:
	var frame := _mat(Color(0.055, 0.11, 0.13), 0.4)
	var screen := _mat(Color(0.13, 0.65, 0.57), 0.1, true)
	_box(_cockpit, Vector3(1.8, 0.21, 0.32), Vector3(0, -0.53, -0.90), frame)
	_box(_cockpit, Vector3(0.36, 0.025, 0.18), Vector3(0, -0.412, -0.92), screen)
	var bezel := TorusMesh.new()
	bezel.inner_radius = 0.065
	bezel.outer_radius = 0.082
	for x: float in [-0.35, 0.35]:
		var gauge := _mesh(_cockpit, bezel, Vector3(x, -0.40, -0.77), screen)
		gauge.rotation.x = PI * 0.5
		_box(_cockpit, Vector3(0.17, 0.17, 0.025), Vector3(x, -0.40, -0.79), frame)
		if x < 0:
			_dial_needle = Node3D.new()
			_dial_needle.position = Vector3(x, -0.40, -0.745)
			_cockpit.add_child(_dial_needle)
			_box(_dial_needle, Vector3(0.012, 0.06, 0.008), Vector3(0, 0.024, 0), screen)
	for side: float in [-1.0, 1.0]:
		var rail := Node3D.new()
		rail.position = Vector3(side * 0.88, 0, -0.91)
		rail.rotation.z = side * 0.18
		_cockpit.add_child(rail)
		_box(rail, Vector3(0.065, 1.6, 0.12), Vector3.ZERO, frame)
		_box(rail, Vector3(0.014, 1.35, 0.015), Vector3(0, 0, 0.07), screen)

func _build_wake() -> void:
	_wake = CPUParticles3D.new()
	_wake.position = Vector3(0, 0, 2.18)
	_wake.amount = 36
	_wake.lifetime = 1.7
	_wake.local_coords = false
	_wake.direction = Vector3.BACK
	_wake.spread = 15
	_wake.initial_velocity_min = 1.4
	_wake.initial_velocity_max = 3.5
	_wake.gravity = Vector3(0, 0.35, 0)
	_wake.scale_amount_min = 0.025
	_wake.scale_amount_max = 0.085
	_wake.emitting = false
	var bubble := SphereMesh.new()
	bubble.radius = 0.5
	bubble.height = 1
	bubble.radial_segments = 8
	bubble.rings = 4
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.52, 0.84, 0.88, 0.48)
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.roughness = 0.15
	bubble.material = skin
	_wake.mesh = bubble
	add_child(_wake)

func interact_label() -> String:
	return "E — Pilotar submersível" if Inventory.upgrades.has(&"submersivel") else ""

func on_interact(player: DeepPlayer) -> void:
	if piloting or not Inventory.upgrades.has(&"submersivel"):
		return
	_pilot = player
	piloting = true
	_cooldown = 0.7
	_old_layer = player.collision_layer
	_old_mask = player.collision_mask
	player.collision_layer = 0
	player.collision_mask = 0
	player.controls_locked = true
	player.velocity = Vector3.ZERO
	_yaw = global_rotation.y
	_pitch = global_rotation.x
	_velocity = Vector3.ZERO
	_boarding = true
	var seat := _cam.transform
	_cam.transform = global_transform.affine_inverse() * player.camera.global_transform
	_cockpit.visible = false
	_hud.visible = true
	_cam.make_current()
	var boarding := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	boarding.tween_property(_cam, "transform", seat, 0.65)
	boarding.tween_callback(_finish_boarding)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _finish_boarding() -> void:
	_boarding = false
	_cockpit.visible = piloting

func noise_radius() -> float:
	return 4.0 + _velocity.length() * 2.4 if piloting else 0.0

func lights_on() -> bool:
	return _lamp != null and _lamp.visible

func _unhandled_input(event: InputEvent) -> void:
	if not piloting:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.relative.x * 0.0022
		_pitch = clampf(_pitch - event.relative.y * 0.0022, -1.05, 1.05)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_L:
		_lamp.visible = not _lamp.visible

func _physics_process(delta: float) -> void:
	visible = Inventory.upgrades.has(&"submersivel")
	if not visible:
		collision_layer = 0
		return
	collision_layer = 1
	if not piloting:
		_wake.emitting = false
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	if _boarding:
		return
	var turn := Basis.from_euler(Vector3(_pitch, _yaw, 0.0))
	var forward := Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
	var side := Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	var rise := Input.get_action_strength("swim_up") - Input.get_action_strength("swim_down")
	var speed := 12.0 if Input.is_action_pressed("swim_fast") else 8.0
	var desired := (turn * Vector3(side, 0, -forward) + Vector3.UP * rise).limit_length(1.0) * speed
	_velocity = _velocity.lerp(desired, clampf(delta * 2.2, 0.0, 1.0))
	var hit := move_and_collide(_velocity * delta)
	if hit != null:
		_velocity = _velocity.slide(hit.get_normal()) * 0.55
	var p := global_position
	p.y = minf(p.y, OceanWaves.height_at(p.x, p.z) - 1.5)
	global_position = p
	var bank := clampf(-side * 0.16 - angle_difference(global_rotation.y, _yaw) * 0.2, -0.25, 0.25)
	global_basis = global_basis.slerp(Basis.from_euler(Vector3(_pitch, _yaw, bank)), clampf(delta * 3.5, 0.0, 1.0)).orthonormalized()
	_prop.rotate_z(delta * (3.0 + _velocity.length() * 2.5))
	if _dial_needle != null:
		_dial_needle.rotation.z = lerpf(_dial_needle.rotation.z, 1.8 - _velocity.length() * 0.28, clampf(delta * 5.0, 0.0, 1.0))
	Inventory.sub_transform = global_transform
	_wake.emitting = _velocity.length() > 2.0
	_wake.initial_velocity_min = 0.8 + _velocity.length() * 0.15
	_wake.initial_velocity_max = 1.8 + _velocity.length() * 0.35
	if is_instance_valid(_pilot):
		_pilot.global_position = to_global(Vector3(0, 0.1, 0))
		_pilot.refill_oxygen_full()
	_readout.text = "EDEN  /  SUBMERSÍVEL\n%.1f m/s   ·   %.0f m   ·   Inclinação %+.0f°\nWASD navegar  ·  Espaço/Ctrl subir/descer  ·  L luz  ·  E sair" % [_velocity.length(), maxf(-global_position.y, 0.0), rad_to_deg(_pitch)]
	if _cooldown <= 0 and Input.is_action_just_pressed("interact"):
		disembark()

func disembark() -> bool:
	if not piloting or _boarding or not is_instance_valid(_pilot):
		return false
	var space := get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = (_pilot.get_node("CollisionShape3D") as CollisionShape3D).shape
	query.collision_mask = _old_mask
	query.exclude = [_pilot.get_rid()]
	for offset: Vector3 in [Vector3(2.7, 0, 0), Vector3(-2.7, 0, 0), Vector3(0, 0, 3.4)]:
		var exit_pos := to_global(offset)
		query.transform = Transform3D(Basis.IDENTITY, exit_pos)
		if space.intersect_shape(query, 1).is_empty():
			_pilot.global_position = exit_pos
			_pilot.velocity = Vector3.ZERO
			_pilot.collision_layer = _old_layer
			_pilot.collision_mask = _old_mask
			_pilot.controls_locked = false
			_pilot.camera.make_current()
			piloting = false
			_cockpit.visible = false
			_hud.visible = false
			_pilot = null
			return true
	Inventory.notify.emit("Sem espaço para sair. Afaste o veículo.", Color(1, 0.65, 0.3))
	return false
