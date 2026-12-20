class_name PerfManager
extends Node
## Gerenciador de desempenho:
##  - limita luzes omni ativas às N mais próximas da câmera (e dentro de um raio),
##  - reduz a taxa de atualização de criaturas distantes,
##  - aplica alcance de visibilidade a props pesados.

const MAX_LIGHTS := 14
const LIGHT_RADIUS := 60.0
const PROP_RANGE := 150.0

var _timer := 0.0
var _rescan := 0.0
var _lights: Array[OmniLight3D] = []
var _props_done := false
var stats := {"lights_on": 0, "lights_total": 0}


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 0.35
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_rescan -= 0.35
	if _rescan <= 0.0:
		_rescan = 5.0
		_collect_lights()
		if not _props_done:
			_props_done = true
			_apply_prop_ranges()
	_update_lights(cam.global_position)


func _collect_lights() -> void:
	var root := get_parent()
	_lights.clear()
	if root == null:
		return
	for n in root.find_children("*", "OmniLight3D", true, false):
		_lights.append(n as OmniLight3D)


func _update_lights(from: Vector3) -> void:
	var scored: Array = []
	for l in _lights:
		if not is_instance_valid(l):
			continue
		var d := l.global_position.distance_to(from)
		# Luzes do jogador/atmosfera (sem pai no mundo) não entram aqui.
		scored.append([d, l])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var on := 0
	for i in scored.size():
		var l := scored[i][1] as OmniLight3D
		var want: bool = i < MAX_LIGHTS and float(scored[i][0]) < LIGHT_RADIUS + l.omni_range
		if l.visible != want:
			l.visible = want
		if want:
			on += 1
	stats["lights_on"] = on
	stats["lights_total"] = scored.size()


func _apply_prop_ranges() -> void:
	var world := get_parent()
	if world == null:
		return
	for folder_name in [&"VegetacaoERestauracao", &"DestrocosERuina"]:
		var folder := world.get_node_or_null(NodePath(String(folder_name)))
		if folder == null:
			continue
		for n in folder.find_children("*", "GeometryInstance3D", true, false):
			var g := n as GeometryInstance3D
			if g.visibility_range_end <= 0.0:
				g.visibility_range_end = PROP_RANGE
