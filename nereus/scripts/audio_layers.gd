class_name AudioLayers
extends Node
## Camadas de áudio e efeitos de respiração do mergulhador (100% procedural):
## inspira/expira com regulador + bolhas, nado, splash na superfície, drone de pressão,
## cantos distantes de baleia e ronco de monstros próximos.

var player: DeepPlayer
var survival: Survival

var _inhale: AudioStreamPlayer
var _exhale: AudioStreamPlayer
var _swish: AudioStreamPlayer
var _splash: AudioStreamPlayer
var _drone: AudioStreamPlayer
var _whale: AudioStreamPlayer
var _rumble: AudioStreamPlayer
var _bubbles: GPUParticles3D
var _breath_t := 2.0
var _phase := 0
var _was_under := false
var _whale_timer := 35.0
var _legacy: Node
var rumble_level := 0.0


func _ready() -> void:
	name = "CamadasDeAudio"
	_inhale = _mk(_noise_wav(0.95, 0.9, true), -13.0)
	_exhale = _mk(_noise_wav(1.25, 0.45, false), -11.0)
	_swish = _mk(_loop_noise(2.0, 0.10), -80.0)
	_splash = _mk(_splash_wav(), -4.0)
	_drone = _mk(_drone_wav(), -80.0)
	_whale = _mk(_whale_wav(), -22.0)
	_rumble = _mk(_rumble_wav(), -80.0)
	for p in [_swish, _drone, _rumble]:
		p.play()
	_build_bubbles()


func _mk(stream: AudioStream, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	add_child(p)
	return p


func _build_bubbles() -> void:
	_bubbles = GPUParticles3D.new()
	_bubbles.name = "BolhasRegulador"
	_bubbles.amount = 18
	_bubbles.lifetime = 2.6
	_bubbles.one_shot = true
	_bubbles.explosiveness = 0.85
	_bubbles.emitting = false
	_bubbles.local_coords = false
	_bubbles.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 6, 6))
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, -0.2)
	pm.spread = 38.0
	pm.initial_velocity_min = 0.25
	pm.initial_velocity_max = 0.9
	pm.gravity = Vector3(0, 1.5, 0)
	pm.damping_min = 0.4
	pm.damping_max = 0.9
	pm.scale_min = 0.5
	pm.scale_max = 1.6
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.35
	pm.turbulence_noise_scale = 2.0
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.05
	_bubbles.process_material = pm
	var mesh := SphereMesh.new()
	mesh.radius = 0.014
	mesh.height = 0.028
	mesh.radial_segments = 8
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.85, 0.96, 1.0, 0.42)
	mat.roughness = 0.05
	mat.rim_enabled = true
	mat.rim = 1.0
	mat.emission_enabled = true
	mat.emission = Color(0.5, 0.8, 0.9)
	mat.emission_energy_multiplier = 0.35
	mesh.material = mat
	_bubbles.draw_pass_1 = mesh
	_bubbles.position = Vector3(0.0, -0.14, -0.28)
	player.camera.add_child(_bubbles)


func _process(delta: float) -> void:
	if player == null or Jumpscare.active:
		return
	if _legacy == null or not is_instance_valid(_legacy):
		for n in get_tree().get_nodes_in_group(&"deep_audio"):
			_legacy = n
		if _legacy != null:
			_legacy.set("external_breath", true)
	var under := (not player.inside_capsule) and player.depth_m > 0.4
	var depth := player.depth_m
	var speed := player.velocity.length()
	# Splash ao cruzar a superfície
	if under != _was_under and not player.inside_capsule:
		_splash.pitch_scale = randf_range(0.9, 1.1)
		_splash.volume_db = -4.0 if speed > 2.0 else -12.0
		_splash.play()
	_was_under = under
	# Nado: som de água cortada proporcional à velocidade
	var swish_db := -80.0
	if under:
		swish_db = lerpf(-34.0, -12.0, clampf(speed / 9.0, 0.0, 1.0)) if speed > 0.4 else -80.0
	_swish.volume_db = lerpf(_swish.volume_db, swish_db, clampf(6.0 * delta, 0.0, 1.0))
	_swish.pitch_scale = lerpf(0.8, 1.25, clampf(speed / 9.0, 0.0, 1.0))
	# Drone de pressão: cresce com a profundidade
	var drone_db := -80.0
	if under:
		drone_db = lerpf(-40.0, -12.0, clampf(depth / 90.0, 0.0, 1.0))
	_drone.volume_db = lerpf(_drone.volume_db, drone_db, clampf(2.0 * delta, 0.0, 1.0))
	# Ronco de monstros próximos
	var rdb := lerpf(-80.0, -6.0, clampf(rumble_level, 0.0, 1.0)) if rumble_level > 0.02 else -80.0
	_rumble.volume_db = lerpf(_rumble.volume_db, rdb, clampf(3.0 * delta, 0.0, 1.0))
	# Respiração: inspira → expira (solta bolhas). Acelera com esforço e pouco oxigênio.
	if under:
		var stress := clampf(maxf(1.0 - survival.oxygen_pct() * 2.5, speed / 12.0), 0.0, 1.0)
		_breath_t -= delta
		if _breath_t <= 0.0:
			if _phase == 0:
				_inhale.pitch_scale = lerpf(1.0, 1.35, stress)
				_inhale.play()
				_breath_t = lerpf(1.0, 0.45, stress)
				_phase = 1
			else:
				_exhale.pitch_scale = lerpf(1.0, 1.3, stress)
				_exhale.play()
				_bubbles.restart()
				_bubbles.emitting = true
				_breath_t = lerpf(2.8, 0.9, stress)
				_phase = 0
		# Cantos de baleia ao longe, só fundo
		if depth > 25.0:
			_whale_timer -= delta
			if _whale_timer <= 0.0:
				_whale_timer = randf_range(45.0, 100.0)
				_whale.pitch_scale = randf_range(0.7, 1.15)
				_whale.volume_db = randf_range(-26.0, -18.0)
				_whale.play()


# ---------------------------------------------------------------- geradores
static func _wav(samples: PackedFloat32Array, rate: int, loop := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


## Chiado de regulador: ruído filtrado com envelope (inspiração sobe, expiração cai e borbulha).
static func _noise_wav(dur: float, bright: float, rising: bool) -> AudioStreamWAV:
	var rate := 22050
	var n := int(dur * rate)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11 if rising else 12
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / n
		var env := pow(sin(PI * t), 0.8) * (t * 0.6 + 0.4 if rising else (1.0 - t * 0.5))
		lp += (rng.randf_range(-1.0, 1.0) - lp) * (0.18 + bright * 0.5)
		lp2 += (lp - lp2) * 0.6
		var bub := 0.0
		if not rising:
			bub = maxf(sin(float(i) * 0.02 * (1.0 + t * 2.5)), 0.7) - 0.7
			bub *= 2.5 * maxf(sin(float(i) * 0.0021), 0.0)
		s[i] = (lp2 * 0.9 + bub * 0.4) * env * 0.8
	return _wav(s, rate)


static func _loop_noise(dur: float, cutoff: float) -> AudioStreamWAV:
	var rate := 16000
	var n := int(dur * rate)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var lp := 0.0
	for i in n:
		lp += (rng.randf_range(-1.0, 1.0) - lp) * cutoff
		s[i] = lp * 1.6
	# costura circular: mistura as pontas
	var fade := 800
	for i in fade:
		var k := float(i) / fade
		s[i] = lerpf(s[n - fade + i], s[i], k)
	return _wav(s, rate, true)


static func _splash_wav() -> AudioStreamWAV:
	var rate := 22050
	var n := int(0.9 * rate)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var lp := 0.0
	for i in n:
		var t := float(i) / rate
		lp += (rng.randf_range(-1.0, 1.0) - lp) * lerpf(0.7, 0.08, minf(t / 0.6, 1.0))
		s[i] = lp * exp(-t * 4.5) * 1.3 + sin(TAU * 70.0 * t) * exp(-t * 12.0) * 0.5
	return _wav(s, rate)


static func _drone_wav() -> AudioStreamWAV:
	var rate := 16000
	var n := 4 * rate
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / rate
		s[i] = (sin(TAU * 36.0 * t) * 0.5 + sin(TAU * 54.0 * t + sin(TAU * 0.25 * t)) * 0.3 + sin(TAU * 27.0 * t) * 0.3) * 0.6
	return _wav(s, rate, true)


static func _rumble_wav() -> AudioStreamWAV:
	var rate := 16000
	var n := 3 * rate
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var lp := 0.0
	for i in n:
		var t := float(i) / rate
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.02
		s[i] = (lp * 7.0 + sin(TAU * 31.0 * t) * 0.5) * (0.6 + 0.4 * sin(TAU * 0.333 * t))
	return _wav(s, rate, true)


static func _whale_wav() -> AudioStreamWAV:
	var rate := 22050
	var dur := 5.5
	var n := int(dur * rate)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / rate
		var f := 85.0 + 120.0 * sin(PI * minf(t / 2.4, 1.0)) - 40.0 * clampf((t - 2.4) / 3.0, 0.0, 1.0)
		ph += TAU * f / rate
		var env := sin(PI * t / dur)
		env *= env
		s[i] = (sin(ph) + 0.45 * sin(ph * 2.0) + 0.2 * sin(ph * 3.0)) * env * 0.5
	return _wav(s, rate)
