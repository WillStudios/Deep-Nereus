class_name CapsulaFlutuar
extends Node3D
## Flutuação física sincronizada com as ondas reais do shader (OceanWaves)
## + atualização da máscara de recorte da água (zona seca dentro da cápsula grande).

## Mantém o anel laranja na linha d'água e o piso interno (local Y=1.65) seco acima da água (+0.50m).
@export var waterline_offset := -1.15
@export var follow_smooth := 4.0
@export var tilt_strength := 0.32
@export var water_cutout_radius := 5.65

var _beacon: OmniLight3D
var _water_mat: ShaderMaterial
var _time := 0.0


func _ready() -> void:
	_beacon = get_node_or_null("LuzFarolQuente") as OmniLight3D
	_boost_hull_sheen()
	var h := OceanWaves.height_at(global_position.x, global_position.z)
	global_position.y = h + waterline_offset
	call_deferred("_bind_water_shader")


func _bind_water_shader() -> void:
	var root := get_parent()
	if root == null:
		return
	var surf := root.get_node_or_null("AtmosferaOceano/SuperficieAgua") as MeshInstance3D
	if surf != null:
		_water_mat = surf.material_override as ShaderMaterial
		_sync_water_cutout()


func _sync_water_cutout() -> void:
	if _water_mat != null:
		_water_mat.set_shader_parameter("capsule_center", global_position)
		_water_mat.set_shader_parameter("capsule_cutout_radius", water_cutout_radius)


func _boost_hull_sheen() -> void:
	var casco := get_node_or_null("CascoDanificado")
	if casco != null:
		_boost_sheen_recursive(casco)


func _boost_sheen_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				var mat := mi.get_active_material(s) as StandardMaterial3D
				if mat != null and mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and not mat.emission_enabled:
					var dup := mat.duplicate() as StandardMaterial3D
					dup.cull_mode = BaseMaterial3D.CULL_DISABLED
					dup.disable_receive_shadows = true
					dup.clearcoat_enabled = true
					dup.clearcoat = 0.25
					dup.clearcoat_roughness = 0.32
					mi.set_surface_override_material(s, dup)
	for child in node.get_children():
		_boost_sheen_recursive(child)


func _physics_process(delta: float) -> void:
	_time += delta
	var t := OceanWaves.now()
	var h := OceanWaves.height_at(global_position.x, global_position.z, t)
	var n := OceanWaves.normal_at(global_position.x, global_position.z, t, 1.8)

	var target_y := h + waterline_offset
	global_position.y = lerpf(global_position.y, target_y, clampf(follow_smooth * delta, 0.0, 1.0))

	var target_rx := clampf(n.z * tilt_strength, -0.14, 0.14)
	var target_rz := clampf(-n.x * tilt_strength, -0.14, 0.14)
	rotation.x = lerpf(rotation.x, target_rx, clampf(follow_smooth * delta, 0.0, 1.0))
	rotation.z = lerpf(rotation.z, target_rz, clampf(follow_smooth * delta, 0.0, 1.0))

	_sync_water_cutout()

	if _beacon != null:
		_beacon.light_energy = 2.0 + 0.65 * (0.5 + 0.5 * sin(_time * 2.1))
