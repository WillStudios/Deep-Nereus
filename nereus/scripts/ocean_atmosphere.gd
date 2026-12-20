@tool
class_name OceanAtmosphere
extends Node3D
## Estética DREDGE + luz nível Unreal (Godot Forward+) + ciclo dia/noite de 8 min
## com LUA GIGANTE no horizonte e maré lunar (ondas mais agitadas à noite).
##
## Atalho de teste: tecla N alterna instantaneamente entre Dia e Noite!

const WATER_LEVEL := 0.0
const CYCLE_SECONDS := 480.0 ## 8 minutos por ciclo completo.

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun: DirectionalLight3D = $LuzSolar
@onready var water_mesh: MeshInstance3D = $SuperficieAgua

var time_of_day := 0.36 ## 0.0=meia-noite, 0.36=manhã, 0.5=meio-dia, 0.74=entardecer, 0.9=noite
var night_amount := 0.0
var _biome_tint := Color(0.10, 0.50, 0.52)

var _sky_mat: ShaderMaterial
var _water_mat: ShaderMaterial
var _last_depth := -999.0
var _setup_done := false


func _ready() -> void:
	if not Engine.is_editor_hint():
		# Evita blocos pretos no Forward+ com MSAA em algumas placas AMD.
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
		get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	_setup_visuals()
	_apply_all(0.0)
	if not Engine.is_editor_hint():
		_setup_cartoon_contrast()

func _setup_cartoon_contrast() -> void:
	var layer := CanvasLayer.new()
	layer.name = "ContrasteDoCenario"
	layer.layer = 0
	add_child(layer)
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/contraste_cel.gdshader")
	rect.material = mat
	layer.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if event.is_action_pressed("skip_night"):
		# Atalho N: pula para a noite (Lua Gigante + Maré) ou volta pro dia!
		time_of_day = 0.92 if night_amount < 0.5 else 0.38
		_apply_all(_current_camera_depth())
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not Engine.is_editor_hint():
		time_of_day = fmod(time_of_day + delta / CYCLE_SECONDS, 1.0)
	var depth := _current_camera_depth()
	_last_depth = depth
	var biome_cam := _get_active_camera()
	if biome_cam != null:
		_biome_tint = _biome_tint.lerp(Biome.tint_of(Biome.at(biome_cam.global_position.x)), clampf(delta * 0.6, 0.0, 1.0))
	_apply_all(depth)


func _current_camera_depth() -> float:
	var cam := _get_active_camera()
	if cam == null:
		return 0.0
	var wy := OceanWaves.height_at(cam.global_position.x, cam.global_position.z) if not Engine.is_editor_hint() else WATER_LEVEL
	return wy - cam.global_position.y


func _get_active_camera() -> Camera3D:
	if Engine.is_editor_hint():
		if Engine.has_singleton("EditorInterface"):
			var ei := Engine.get_singleton("EditorInterface")
			var vp: Variant = ei.call("get_editor_viewport_3d", 0)
			if vp != null and vp.has_method("get_camera_3d"):
				return vp.call("get_camera_3d") as Camera3D
		return null
	var vp := get_viewport()
	return vp.get_camera_3d() if vp != null else null


func _setup_visuals() -> void:
	if _setup_done or world_env == null or world_env.environment == null:
		return
	_setup_done = true
	var env := world_env.environment

	# Céu DREDGE + Lua Gigante
	var sky_shader := load("res://shaders/ceu_deep.gdshader") as Shader
	if sky_shader != null:
		_sky_mat = ShaderMaterial.new()
		_sky_mat.shader = sky_shader
		var sky := Sky.new()
		sky.sky_material = _sky_mat
		env.background_mode = Environment.BG_SKY
		env.sky = sky

	# Luz nível Unreal calibrada para 60 FPS na RX 570 (Forward+)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 4.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.78
	env.adjustment_contrast = 1.05
	env.adjustment_brightness = 1.0

	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 0.75
	env.ssil_enabled = false
	env.ssil_radius = 3.5
	env.ssil_intensity = 0.75
	env.ssr_enabled = false
	env.ssr_max_steps = 64
	env.sdfgi_enabled = false
	env.sdfgi_cascades = 4
	env.sdfgi_energy = 0.85

	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_strength = 1.1
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.08
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN

	env.fog_enabled = true
	env.volumetric_fog_enabled = true
	env.volumetric_fog_anisotropy = 0.6

	if sun != null:
		sun.shadow_enabled = true
		sun.shadow_bias = 0.08
		sun.shadow_normal_bias = 1.5
		sun.shadow_blur = 2.4
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.directional_shadow_max_distance = 180.0

	if water_mesh != null:
		_water_mat = water_mesh.material_override as ShaderMaterial
		_make_distant_ocean()

func _make_distant_ocean() -> void:
	# Estende o mar além da malha detalhada de 260 m.
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/oceano_distante.gdshader")
	var sizes := [Vector2(3600, 1672), Vector2(3600, 1672),
		Vector2(1672, 256), Vector2(1672, 256)]
	var centers := [Vector3(0, -0.12, -964), Vector3(0, -0.12, 964),
		Vector3(-964, -0.12, 0), Vector3(964, -0.12, 0)]
	for i in 4:
		var plane := PlaneMesh.new()
		plane.size = sizes[i]
		var part := MeshInstance3D.new()
		part.name = "MarDistante%d" % i
		part.mesh = plane
		part.material_override = mat
		part.position = centers[i]
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)


func _apply_all(depth: float) -> void:
	if world_env == null or world_env.environment == null or sun == null:
		return
	var env := world_env.environment

	# --- Ciclo Dia / Entardecer / Noite ---
	var angle := (time_of_day - 0.25) * TAU
	var sun_dir := Vector3(cos(angle) * 0.78, sin(angle), -0.45 * cos(angle)).normalized()
	var elev := sun_dir.y
	night_amount = 1.0 - smoothstep(-0.10, 0.18, elev)
	var sunset := clampf(1.0 - absf(elev - 0.08) / 0.22, 0.0, 1.0) * (1.0 - night_amount * 0.5)

	# Lua gigante perto do horizonte à noite
	var moon_dir := Vector3(-0.35, 0.24, -0.90).normalized()

	if _sky_mat != null:
		var day_top := Color(0.08, 0.32, 0.47)
		var day_hor := Color(0.72, 0.80, 0.75)
		var dusk_top := Color(0.20, 0.19, 0.34)
		var dusk_hor := Color(0.91, 0.48, 0.26)
		var night_top := Color(0.010, 0.018, 0.034)
		var night_hor := Color(0.030, 0.050, 0.082)

		var top_c := day_top.lerp(dusk_top, sunset).lerp(night_top, night_amount)
		var hor_c := day_hor.lerp(dusk_hor, sunset).lerp(night_hor, night_amount)
		_sky_mat.set_shader_parameter("top_color", top_c)
		_sky_mat.set_shader_parameter("horizon_color", hor_c)
		_sky_mat.set_shader_parameter("sun_dir", sun_dir)
		_sky_mat.set_shader_parameter("sun_color", Color(1.0, 0.97, 0.88).lerp(Color(1.0, 0.58, 0.32), sunset))
		_sky_mat.set_shader_parameter("moon_dir", moon_dir)
		_sky_mat.set_shader_parameter("night_amount", night_amount)

	# --- Maré da Lua + cor da água + caminho de luz especular do sol/lua na superfície ---
	if _water_mat != null and not Engine.is_editor_hint():
		var wh := lerpf(0.85, 1.55, night_amount)
		var ws := lerpf(0.58, 0.92, night_amount)
		var fm := lerpf(0.92, 1.0, night_amount)
		_water_mat.set_shader_parameter("wave_height", wh)
		_water_mat.set_shader_parameter("wave_speed", ws)
		_water_mat.set_shader_parameter("foam_amount", fm)
		var sh_col := Color(0.12, 0.55, 0.53).lerp(Color(0.02, 0.08, 0.13), night_amount * 0.9)
		var dp_col := Color(0.025, 0.19, 0.28).lerp(Color(0.005, 0.02, 0.04), night_amount * 0.92)
		_water_mat.set_shader_parameter("shallow_color", sh_col)
		_water_mat.set_shader_parameter("deep_color", dp_col)
		var glint_dir := sun_dir if night_amount < 0.65 else moon_dir
		var glint_col := Color(1.0, 0.97, 0.88).lerp(Color(1.0, 0.64, 0.36), sunset).lerp(Color(0.68, 0.82, 0.98), night_amount)
		_water_mat.set_shader_parameter("sun_dir", glint_dir)
		_water_mat.set_shader_parameter("sun_glint_color", glint_col)
		_water_mat.set_shader_parameter("sun_glint_strength", lerpf(2.1, 0.95, night_amount))
		OceanWaves.sync_from_material(_water_mat)

	# --- Luz por profundidade (contínua, sem degraus) + ZONA SECA dentro da cápsula ---
	var player_dry := false
	if not Engine.is_editor_hint() and get_tree().current_scene != null:
		var jp := get_tree().current_scene.get_node_or_null("Jogador")
		if jp != null and "inside_capsule" in jp:
			player_dry = bool(jp.get("inside_capsule"))
	var submerge := 0.0 if player_dry else clampf(depth / 1.0, 0.0, 1.0)
	var d_pos := 0.0 if player_dry else maxf(depth, 0.0)
	var mid := clampf((d_pos - 10.0) / 45.0, 0.0, 1.0)
	var abyss := clampf((d_pos - 42.0) / 68.0, 0.0, 1.0)
	if _sky_mat != null:
		_sky_mat.set_shader_parameter("underwater_amount", smoothstep(0.1, 1.5, d_pos))
		_sky_mat.set_shader_parameter("water_depth", abyss)

	# Direção da luz principal: Sol de dia, Lua azul-prateada à noite!
	var active_dir := sun_dir if night_amount < 0.65 else moon_dir
	if active_dir.y < 0.12:
		active_dir.y = 0.12
		active_dir = active_dir.normalized()
	sun.global_transform.basis = Basis.looking_at(-active_dir, Vector3.UP)

	var surf_sun_col := Color(0.95, 0.94, 0.90).lerp(Color(0.94, 0.56, 0.36), sunset).lerp(Color(0.58, 0.72, 0.92), night_amount)
	var water_sun_col := Color(0.72, 0.88, 0.86).lerp(Color(0.20, 0.36, 0.44), mid).lerp(Color(0.32, 0.48, 0.68), night_amount * 0.5)
	sun.light_color = surf_sun_col.lerp(water_sun_col, submerge)

	var surf_energy := lerpf(1.65, 0.38, night_amount)
	var water_energy := lerpf(1.55, 0.28, mid)
	water_energy = lerpf(water_energy, 0.015, abyss) * lerpf(1.0, 0.32, night_amount)
	sun.light_energy = lerpf(surf_energy, water_energy, submerge)
	sun.light_volumetric_fog_energy = lerpf(1.0, lerpf(1.4, 0.25, abyss), submerge)

	# Exposição ACES e contraste "Cartoon Assustador":
	# De dia no raso = céu azul vivo e alta saturação; à noite ou no fundo = terror sombrio!
	var dread := maxf(night_amount * 0.88, clampf((d_pos - 16.0) / 40.0, 0.0, 1.0))
	env.tonemap_exposure = lerpf(1.08, lerpf(1.08, 0.84, abyss), submerge)
	env.adjustment_saturation = lerpf(1.10, 0.72, dread)
	env.adjustment_contrast = lerpf(1.05, 1.15, dread)

	# Luz ambiente (viva de dia no raso; escurece até quase preto no fundo/noite)
	var amb_surf := Color(0.48, 0.64, 0.76).lerp(Color(0.05, 0.08, 0.13), night_amount)
	var amb_shallow := Color(0.20, 0.56, 0.53).lerp(Color(0.03, 0.07, 0.11), night_amount * 0.88)
	var amb_mid := Color(0.045, 0.13, 0.19).lerp(Color(0.012, 0.025, 0.045), night_amount * 0.75)
	var amb_abyss := Color(0.005, 0.010, 0.016)
	var amb_water := amb_shallow.lerp(amb_mid, mid).lerp(amb_abyss, abyss)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = amb_surf.lerp(amb_water, submerge)
	var amb_e_water := lerpf(0.95, 0.34, mid)
	amb_e_water = lerpf(amb_e_water, 0.06, abyss)
	env.ambient_light_energy = lerpf(lerpf(0.72, 0.26, night_amount), amb_e_water, submerge)

	# Névoa suave no horizonte de dia + fog volumétrico pesado no fundo/noite
	var fog_surf := Color(0.62, 0.82, 0.90).lerp(Color(0.025, 0.045, 0.075), night_amount)
	var fog_shallow := Color(0.14, 0.42, 0.48).lerp(Color(0.02, 0.05, 0.08), night_amount * 0.85)
	var fog_mid := Color(0.03, 0.09, 0.13)
	var fog_abyss := Color(0.004, 0.008, 0.014)
	var fog_water := fog_shallow.lerp(fog_mid, mid).lerp(fog_abyss, abyss)
	# Cada bioma tinge a água de forma sutil (some no abismo escuro).
	fog_water = fog_water.lerp(_biome_tint * lerpf(0.55, 0.12, night_amount), 0.20 * (1.0 - abyss) * submerge)
	if _sky_mat != null:
		_sky_mat.set_shader_parameter("water_horizon_color", fog_water)

	env.fog_light_color = fog_surf.lerp(fog_water, submerge)
	# A água encobre o horizonte distante com a mesma cor da névoa local.
	env.fog_density = 0.0004 if player_dry else lerpf(0.0042, lerpf(0.018, 0.045, abyss), submerge)
	env.fog_sky_affect = 0.12 if player_dry else lerpf(0.45, 0.25, submerge)

	env.volumetric_fog_albedo = Color(1.0, 0.88, 0.72) if player_dry else fog_surf.lerp(fog_water * 1.2, submerge)
	env.volumetric_fog_density = 0.0004 if player_dry else lerpf(0.0032, lerpf(0.010, 0.046, abyss), submerge)
	env.volumetric_fog_length = lerpf(180.0, lerpf(105.0, 44.0, abyss), submerge)
	env.volumetric_fog_ambient_inject = lerpf(0.15, lerpf(0.70, 0.10, abyss), submerge)
	env.volumetric_fog_emission = fog_water * lerpf(0.20, 0.02, abyss) * submerge
	env.volumetric_fog_sky_affect = lerpf(0.25, 0.35, submerge)
