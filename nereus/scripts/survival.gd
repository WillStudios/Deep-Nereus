class_name Survival
extends Node
## Sobrevivência: fome, sede, frio, vida, pressão, lanterna e efeitos de baixo oxigênio.
## Filho do Jogador. O HUD lê as propriedades públicas; o oxigênio continua no DeepPlayer.

signal fainted(cause: StringName)

const HUNGER_DRAIN := 0.17      # 100 → 0 em ~10 min
const THIRST_DRAIN := 0.26      # 100 → 0 em ~6,5 min
const STARVE_DAMAGE := 0.55     # vida/s por barra zerada
const COLD_DAMAGE := 0.45
const FLASH_DRAIN := 0.42       # bateria 100 → 0 em ~4 min
const FLASH_RECHARGE := 14.0

var player: DeepPlayer
var hunger := 100.0
var thirst := 100.0
var warmth := 100.0
var health := 100.0
var battery := 100.0
var flashlight_on := false

var _light: SpotLight3D
var _held: Node3D
var _lens: StandardMaterial3D
var _tank_node: Node3D
var _tank_tier := 0
var _fainting := false
var _t := 0.0
var _heart_timer := 0.0
var _creak_timer := 6.0
var _lowpass: AudioEffectLowPassFilter
var _lowpass_idx := -1
var _heart: AudioStreamPlayer
var _creak: AudioStreamPlayer
var _click: AudioStreamPlayer
var _gulp: AudioStreamPlayer
var _shiver: AudioStreamPlayer
var _overlay: CanvasLayer
var _black: ColorRect
var _title: Label
var _atmo: Node
var _audio: AudioLayers
var _base_fov := 75.0
var _creak_kick := 0.0
var _rumble := 0.0


# ------------------------------------------------------------------ setup
func _ready() -> void:
	name = "Sobrevivencia"
	_build_light_and_models()
	_build_audio()
	_build_faint_overlay()
	_base_fov = player.camera.fov
	var attrs := CameraAttributesPractical.new()
	attrs.dof_blur_far_enabled = true
	attrs.dof_blur_far_distance = 55.0
	attrs.dof_blur_far_transition = 70.0
	attrs.dof_blur_amount = 0.05
	player.camera.attributes = attrs
	_audio = AudioLayers.new()
	_audio.player = player
	_audio.survival = self
	add_child(_audio)
	_lowpass = AudioEffectLowPassFilter.new()
	_lowpass.cutoff_hz = 20500.0
	AudioServer.add_bus_effect(0, _lowpass)
	_lowpass_idx = AudioServer.get_bus_effect_count(0) - 1
	Inventory.changed.connect(_refresh_equipment)
	_refresh_equipment()


func _exit_tree() -> void:
	if _lowpass != null:
		for i in AudioServer.get_bus_effect_count(0):
			if AudioServer.get_bus_effect(0, i) == _lowpass:
				AudioServer.remove_bus_effect(0, i)
				break


func _build_light_and_models() -> void:
	var cam := player.camera
	_light = SpotLight3D.new()
	_light.name = "LanternaSpot"
	_light.light_color = Color(0.92, 0.97, 1.0)
	_light.light_energy = 6.0
	_light.spot_range = 42.0
	_light.spot_angle = 24.0
	_light.spot_angle_attenuation = 0.65
	_light.shadow_enabled = true
	_light.light_volumetric_fog_energy = 2.2
	_light.position = Vector3(0.22, -0.18, -0.55)
	_light.light_projector = _make_cookie()
	_light.visible = false
	cam.add_child(_light)
	_held = EquipmentModels.flashlight()
	_held.position = Vector3(0.27, -0.25, -0.46)
	_held.rotation = Vector3(0.05, -0.04, 0.0)
	_held.visible = false
	cam.add_child(_held)
	_lens = _held.get_meta("lens") as StandardMaterial3D


func _build_audio() -> void:
	_heart = _make_player(_make_heartbeat(), -6.0)
	_creak = _make_player(_make_creak(1.6), -8.0)
	_click = _make_player(_make_click(), -10.0)
	_gulp = _make_player(_make_gulp(), -8.0)
	_shiver = _make_player(_make_shiver(1.2), -16.0)


func _make_player(stream: AudioStream, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	add_child(p)
	return p


func _build_faint_overlay() -> void:
	_overlay = CanvasLayer.new()
	_overlay.layer = 110
	add_child(_overlay)
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 0)
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_black)
	_title = Label.new()
	_title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 32)
	_title.add_theme_color_override("font_color", Color(0.75, 0.85, 0.88))
	_title.modulate.a = 0.0
	_overlay.add_child(_title)


# ------------------------------------------------------------- equipamentos
func _refresh_equipment() -> void:
	var tier := 0
	if Inventory.upgrades.has(&"tanque3"):
		tier = 3
	elif Inventory.upgrades.has(&"tanque2"):
		tier = 2
	elif Inventory.upgrades.has(&"tanque"):
		tier = 1
	if tier != _tank_tier:
		_tank_tier = tier
		if _tank_node != null:
			_tank_node.queue_free()
			_tank_node = null
		if tier > 0:
			_tank_node = EquipmentModels.tank(tier)
			# Nas costas: +Z é "atrás" do jogador (a frente da câmera é -Z).
			_tank_node.position = Vector3(0.0, player.head.position.y - 0.32, 0.30)
			_tank_node.rotation = Vector3(-0.06, 0.0, 0.0)
			player.add_child(_tank_node)


func has_flashlight() -> bool:
	return Inventory.upgrades.has(&"lanterna")


func toggle_flashlight() -> void:
	if not has_flashlight():
		Inventory.notify.emit("Fabrique a lanterna (1 cristal + 1 cobre) na cápsula.", Color(0.8, 0.85, 0.85))
		return
	if player.inside_capsule or player.controls_locked:
		return
	if not flashlight_on and battery < 1.0:
		Inventory.notify.emit("Bateria descarregada. Recarregue na cápsula.", Color(0.95, 0.6, 0.4))
		return
	flashlight_on = not flashlight_on
	_click.pitch_scale = 1.0 if flashlight_on else 0.8
	_click.play()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match (event as InputEventKey).physical_keycode:
		KEY_F:
			toggle_flashlight()
		KEY_G:
			eat()


# ------------------------------------------------------------------ ações
func eat() -> void:
	if player.controls_locked:
		return
	if Inventory.count(&"carne_cozida") > 0:
		Inventory.consume(&"carne_cozida", 1)
		hunger = minf(hunger + 45.0, 100.0)
		Inventory.notify.emit("Você comeu carne cozida.", Color(0.95, 0.78, 0.5))
	elif Inventory.count(&"carne_peixe") > 0:
		Inventory.consume(&"carne_peixe", 1)
		hunger = minf(hunger + 12.0, 100.0)
		health = maxf(health - 6.0, 1.0)
		Inventory.notify.emit("Carne crua... você passa mal. Cozinhe no fabricador.", Color(0.8, 0.9, 0.5))
	else:
		Inventory.notify.emit("Sem comida. Cace peixes e cozinhe na cápsula.", Color(0.85, 0.85, 0.85))
		return
	_gulp.pitch_scale = 0.85
	_gulp.play()


func drink(amount: float) -> void:
	thirst = minf(thirst + amount, 100.0)
	_gulp.pitch_scale = 1.1
	_gulp.play()


# --------------------------------------------------------------- fórmulas
static func pressure_atm(depth_m: float) -> float:
	return 1.0 + maxf(depth_m, 0.0) / 10.0


## Multiplicador de consumo de oxigênio: sobe com a pressão e dispara além do limite do traje.
static func oxygen_drain(depth_m: float) -> float:
	var d := maxf(depth_m, 0.0)
	return 1.0 + d * 0.018 + maxf(d - Inventory.depth_rating(), 0.0) / 8.0


func suit_factor() -> float:
	if Inventory.upgrades.has(&"traje_reforcado"):
		return 0.08
	if Inventory.upgrades.has(&"traje_termico"):
		return 0.35
	return 1.0


func _night() -> float:
	if _atmo == null or not is_instance_valid(_atmo):
		var n := player.get_parent()
		_atmo = n.get_node_or_null("AtmosferaOceano") if n != null else null
		if _atmo == null:
			return 0.0
	return float(_atmo.get("night_amount"))


# ------------------------------------------------------------------ ciclo
func _process(delta: float) -> void:
	_t += delta
	_animate_held(delta)
	if player == null or _fainting or Jumpscare.active:
		return
	var locked := player.controls_locked
	_update_flashlight(delta)
	if not locked:
		_update_needs(delta)
	_update_oxygen_effects(delta)
	_update_pressure_effects(delta)
	_update_shiver(delta)


func _update_needs(delta: float) -> void:
	hunger = maxf(hunger - HUNGER_DRAIN * delta, 0.0)
	thirst = maxf(thirst - THIRST_DRAIN * delta, 0.0)
	var inside := player.inside_capsule
	var depth := player.depth_m
	var in_water := (not inside) and depth > 0.3
	var night := _night()
	var cold := 0.0
	var heat := 0.0
	if inside:
		heat = 6.0
	elif in_water:
		cold = (0.20 + depth * 0.012 + night * 0.12) * suit_factor()
	else:
		cold = night * 0.25 * suit_factor()
		if night < 0.3:
			heat = 1.5
	# Fumarolas hidrotermais aquecem quem está perto.
	for src: Dictionary in Landmarks.heat_sources:
		var d := player.global_position.distance_to(src["pos"])
		if d < float(src["radius"]):
			heat = maxf(heat, 4.0 * (1.0 - d / float(src["radius"])) + 0.5)
			cold = 0.0
	warmth = clampf(warmth + (heat - cold) * delta, 0.0, 100.0)

	var dmg := 0.0
	if hunger <= 0.0:
		dmg += STARVE_DAMAGE
	if thirst <= 0.0:
		dmg += STARVE_DAMAGE
	if warmth <= 0.0:
		dmg += COLD_DAMAGE
	if dmg > 0.0:
		health = maxf(health - dmg * delta, 0.0)
		if health <= 0.0:
			var cause: StringName = &"fome" if hunger <= 0.0 else (&"sede" if thirst <= 0.0 else &"frio")
			faint(cause)
	elif hunger > 35.0 and thirst > 35.0 and warmth > 35.0:
		health = minf(health + (1.4 if inside else 0.25) * delta, 100.0)


func _update_flashlight(delta: float) -> void:
	if flashlight_on:
		battery = maxf(battery - FLASH_DRAIN * delta, 0.0)
		if battery <= 0.0 or player.inside_capsule or not has_flashlight():
			flashlight_on = false
			if battery <= 0.0:
				Inventory.notify.emit("A bateria da lanterna acabou.", Color(0.95, 0.6, 0.4))
			_click.pitch_scale = 0.7
			_click.play()
	elif player.inside_capsule:
		battery = minf(battery + FLASH_RECHARGE * delta, 100.0)
	var energy := 6.0
	if flashlight_on and battery < 15.0:
		energy *= 0.55 + 0.45 * absf(sin(_t * 23.0) * sin(_t * 7.1))   # pisca com bateria fraca
	_light.visible = flashlight_on
	_light.light_energy = energy
	_held.visible = has_flashlight() and not player.inside_capsule
	if _lens != null:
		_lens.emission_energy_multiplier = (energy * 0.5) if flashlight_on else 0.0


func _animate_held(delta: float) -> void:
	if _held == null or not _held.visible:
		return
	var speed := player.velocity.length() if player != null else 0.0
	var arm_up := player != null and player.get_arm_node() != null and player.get_arm_node().visible
	var bob := sin(_t * 3.2) * 0.006 + sin(_t * 1.3) * 0.004 + sin(_t * 7.0) * 0.003 * minf(speed / 5.0, 1.0)
	var target := Vector3(0.27 + (0.04 if arm_up else 0.0), -0.25 + bob - (0.30 if arm_up else 0.0), -0.46 + (speed * 0.004))
	_held.position = _held.position.lerp(target, clampf(8.0 * delta, 0.0, 1.0))
	_held.rotation.z = lerpf(_held.rotation.z, -clampf(player.velocity.x * 0.004, -0.05, 0.05), clampf(6.0 * delta, 0.0, 1.0))


func oxygen_pct() -> float:
	return clampf(player.oxygen / maxf(Inventory.oxygen_capacity(), 1.0), 0.0, 1.0)


func _update_oxygen_effects(delta: float) -> void:
	var pct := oxygen_pct()
	var submerged := (not player.inside_capsule) and player.depth_m > 0.2
	var danger := submerged and pct < 0.25
	# Som abafado abaixo de 25%.
	var muffle := clampf((0.25 - pct) / 0.25, 0.0, 1.0) if submerged else 0.0
	_lowpass.cutoff_hz = lerpf(_lowpass.cutoff_hz, lerpf(20500.0, 650.0, muffle), clampf(4.0 * delta, 0.0, 1.0))
	# Coração acelera abaixo de 10%.
	if submerged and pct < 0.10:
		_heart_timer -= delta
		if _heart_timer <= 0.0:
			var urgency := clampf((0.10 - pct) / 0.10, 0.0, 1.0)
			_heart_timer = lerpf(0.85, 0.38, urgency)
			_heart.pitch_scale = lerpf(0.9, 1.3, urgency)
			_heart.volume_db = lerpf(-8.0, 2.0, urgency)
			_heart.play()
	elif not danger:
		_heart_timer = 0.0


## Valores consumidos pelo HUD / shader de tela.
func screen_low_oxygen() -> float:
	if player.inside_capsule or player.depth_m <= 0.2:
		return 0.0
	return clampf((0.25 - oxygen_pct()) / 0.25, 0.0, 1.0)


func screen_blink() -> float:
	if player.inside_capsule or player.depth_m <= 0.2 or oxygen_pct() >= 0.10:
		return 0.0
	return clampf((0.10 - oxygen_pct()) / 0.10, 0.0, 1.0)


func screen_cold() -> float:
	return clampf((45.0 - warmth) / 45.0, 0.0, 1.0)


func _update_pressure_effects(delta: float) -> void:
	var depth := player.depth_m
	var rating := Inventory.depth_rating()
	if player.inside_capsule or depth < rating * 0.6:
		return
	_creak_timer -= delta
	if _creak_timer <= 0.0:
		_creak_timer = randf_range(5.0, 11.0) * (0.45 if depth > rating else 1.0)
		_creak.pitch_scale = randf_range(0.7, 1.1)
		_creak.play()
		var tw := create_tween()
		tw.tween_property(self, "_creak_kick", 0.025, 0.05)
		tw.tween_property(self, "_creak_kick", 0.0, 0.25)


func _update_shiver(delta: float) -> void:
	var cam := player.camera
	if cam == null or Jumpscare.active:
		return
	var cold := screen_cold()
	var amp := cold * 0.006
	var h := sin(_t * 41.0) * amp + sin(_t * 27.0) * amp * 0.6
	var v := _creak_kick
	var under := (not player.inside_capsule) and player.depth_m > 0.3
	if under:
		# Respiração do mergulhador: balanço lento da câmera.
		v += sin(_t * 1.45) * 0.0035
		h += sin(_t * 0.9) * 0.0020
	# Tremor de monstros grandes por perto.
	_rumble = 0.0
	for g in [&"deep_titan", &"deep_predator"]:
		for n in get_tree().get_nodes_in_group(g):
			var d := (n as Node3D).global_position.distance_to(player.global_position)
			var reach := 90.0 if g == &"deep_titan" else 18.0
			_rumble = maxf(_rumble, clampf(1.0 - d / reach, 0.0, 1.0))
	if _rumble > 0.0:
		var a := _rumble * _rumble * 0.012
		h += randf_range(-a, a)
		v += randf_range(-a, a)
	_audio.rumble_level = _rumble
	cam.h_offset = h
	cam.v_offset = v
	# Esforço: FOV abre um pouco ao nadar rápido.
	var sprint := 1.0 if (Input.is_action_pressed("swim_fast") and player.velocity.length() > 6.0) else 0.0
	cam.fov = lerpf(cam.fov, _base_fov + 4.5 * sprint, clampf(5.0 * delta, 0.0, 1.0))
	if cold > 0.5 and not _shiver.playing and randf() < delta * 0.35:
		_shiver.play()


# ------------------------------------------------------------------- desmaio
func faint(cause: StringName) -> void:
	if _fainting or Jumpscare.active:
		return
	_fainting = true
	fainted.emit(cause)
	player.controls_locked = true
	player.velocity = Vector3.ZERO
	flashlight_on = false
	_lowpass.cutoff_hz = 20500.0
	var texts := {&"oxigenio": "Você ficou sem ar e desmaiou...", &"fome": "A fome te derrubou...",
		&"sede": "A sede te derrubou...", &"frio": "O frio te derrubou..."}
	_title.text = texts.get(cause, "Você desmaiou...")
	var tw := create_tween()
	tw.tween_property(_black, "color:a", 1.0, 1.6)
	tw.parallel().tween_property(_title, "modulate:a", 1.0, 1.2)
	await tw.finished
	await get_tree().create_timer(1.4).timeout
	Inventory.lose_half_items()
	player.respawn_after_death()
	var out := create_tween()
	out.tween_property(_title, "modulate:a", 0.0, 0.6)
	out.parallel().tween_property(_black, "color:a", 0.0, 2.0)
	await out.finished
	player.controls_locked = false
	_fainting = false


## Chamado em toda morte (desmaio ou jumpscare): evita morrer em loop por fome/sede/frio.
func restore_after_respawn() -> void:
	hunger = maxf(hunger, 35.0)
	thirst = maxf(thirst, 35.0)
	warmth = maxf(warmth, 60.0)
	health = 60.0
	flashlight_on = false


func reset_after_death_state() -> void:
	hunger = 100.0
	thirst = 100.0
	warmth = 100.0
	health = 100.0


func _make_cookie() -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.50, 0.78, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1), Color(0.95, 0.97, 1.0), Color(0.45, 0.5, 0.55), Color(0, 0, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 256
	return tex


# ---------------------------------------------------------- áudio procedural
static func _wav(samples: PackedFloat32Array, rate: int) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = bytes
	return w


static func _make_heartbeat() -> AudioStreamWAV:
	var rate := 22050
	var n := int(0.55 * rate)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / rate
		var lub := sin(TAU * 58.0 * t) * exp(-t * 26.0)
		var t2 := t - 0.20
		var dub := sin(TAU * 48.0 * t2) * exp(-t2 * 30.0) * 0.75 if t2 > 0.0 else 0.0
		s[i] = (lub + dub) * 0.95
	return _wav(s, rate)


static func _make_creak(dur: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(dur * rate)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in n:
		var t := float(i) / rate
		var env := sin(PI * t / dur) * 0.8
		var f := 95.0 + 55.0 * sin(t * 5.0) + 30.0 * sin(t * 17.0) + t * 40.0
		ph += TAU * f / rate
		var tone := signf(sin(ph)) * 0.35 + sin(ph * 2.0) * 0.2
		var grit := rng.randf_range(-1.0, 1.0) * 0.25 * (0.5 + 0.5 * sin(t * 90.0))
		s[i] = (tone + grit) * env * 0.7
	return _wav(s, rate)


static func _make_click() -> AudioStreamWAV:
	var rate := 22050
	var n := int(0.09 * rate)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	for i in n:
		var t := float(i) / rate
		s[i] = (sin(TAU * 1800.0 * t) * 0.5 + rng.randf_range(-0.5, 0.5)) * exp(-t * 85.0)
	return _wav(s, rate)


static func _make_gulp() -> AudioStreamWAV:
	var rate := 22050
	var n := int(0.45 * rate)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / rate
		ph += TAU * (160.0 + 220.0 * sin(PI * minf(t / 0.35, 1.0))) / rate
		s[i] = sin(ph) * sin(PI * minf(t / 0.38, 1.0)) * 0.6 * (0.6 + 0.4 * sin(t * 40.0))
	return _wav(s, rate)


static func _make_shiver(dur: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(dur * rate)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var lp := 0.0
	for i in n:
		var t := float(i) / rate
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.3
		s[i] = lp * maxf(sin(TAU * 13.0 * t), 0.0) * sin(PI * t / dur) * 0.6
	return _wav(s, rate)
