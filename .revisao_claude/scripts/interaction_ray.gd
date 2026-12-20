class_name InteractionRay
extends RayCast3D
## Mira central de interação (E) para coletáveis, criaturas, ruína EDEN e restauração.

signal target_changed(label: String)

const RANGE := 5.8

var _player: DeepPlayer
var _hatch: HatchController
var _current: Node = null
var _last_label := ""
var _sfx: AudioStreamPlayer
var _collect_wav: AudioStreamWAV


func _ready() -> void:
	enabled = true
	collide_with_areas = true
	collide_with_bodies = true
	target_position = Vector3(0.0, 0.0, -RANGE)
	_collect_wav = _make_collect_chime()
	_sfx = AudioStreamPlayer.new()
	_sfx.name = "SomColeta"
	_sfx.stream = _collect_wav
	_sfx.volume_db = -6.0
	add_child(_sfx)
	call_deferred("_setup")


func _setup() -> void:
	var n: Node = self
	while n != null:
		if n is DeepPlayer:
			_player = n as DeepPlayer
			break
		n = n.get_parent()
	if _player != null:
		_hatch = _player.get_node_or_null("EscotilhaController") as HatchController


func _physics_process(_delta: float) -> void:
	if _player == null or _player.controls_locked or _player.inside_capsule:
		_set_target(null)
		return
	if _hatch != null and _hatch.busy:
		_set_target(null)
		return

	var found := _find_target()
	_set_target(found)

	if found != null and Input.is_action_just_pressed("interact"):
		_trigger_interact(found)


func _find_target() -> Node:
	force_raycast_update()
	if is_colliding():
		var col := get_collider() as Node
		var resolved := _resolve_interactive(col)
		if resolved != null:
			return resolved

	# Ajuda suave para mirar criaturas/itens pequenos nadando no cone frontal.
	var origin := global_position
	var fwd := -global_transform.basis.z.normalized()
	var best: Node = null
	var best_score := 999.0
	for no in get_tree().get_nodes_in_group(&"deep_interactive"):
		var n3 := no as Node3D
		if n3 == null or not is_instance_valid(n3) or not n3.visible:
			continue
		var diff := n3.global_position - origin
		var d := diff.length()
		if d > RANGE or d < 0.2:
			continue
		var dot_v := diff.normalized().dot(fwd)
		if dot_v < 0.88:
			continue
		var score := d * (1.2 - dot_v)
		if score < best_score:
			best_score = score
			best = n3
	return best


func _resolve_interactive(node: Node) -> Node:
	var cur := node
	for _i in 4:
		if cur == null:
			return null
		if cur.has_method("interact_label") and cur.has_method("on_interact"):
			return cur
		cur = cur.get_parent()
	return null


func _set_target(node: Node) -> void:
	_current = node
	var lbl := ""
	if is_instance_valid(_current) and _current.has_method("interact_label"):
		lbl = String(_current.call("interact_label"))
	if lbl != _last_label:
		_last_label = lbl
		target_changed.emit(lbl)


func _trigger_interact(node: Node) -> void:
	if _player != null:
		_player.play_collect_reach()
	if _sfx != null:
		_sfx.pitch_scale = randf_range(0.94, 1.08)
		_sfx.play()
	node.call("on_interact", _player)
	_set_target(null)


func _make_collect_chime() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.22
	var count := int(dur * float(rate))
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in count:
		var t := float(i) / float(rate)
		var env := exp(-t * 14.0)
		var f := lerpf(420.0, 680.0, clampf(t / 0.12, 0.0, 1.0))
		var s := (sin(TAU * f * t) * 0.65 + sin(TAU * f * 1.5 * t) * 0.35) * env * 0.45
		var pcm := int(clampf(s, -0.95, 0.95) * 32767.0)
		bytes[i * 2] = pcm & 0xFF
		bytes[i * 2 + 1] = (pcm >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = bytes
	return wav
