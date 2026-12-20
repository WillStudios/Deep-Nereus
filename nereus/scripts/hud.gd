class_name DeepHud
extends CanvasLayer
## HUD limpo DREDGE + Inventário (Tab) + Registro Lore + Vinheta oxigênio + Tela inicial DEEP.

var _player: DeepPlayer
var _oxy_bar: ProgressBar
var _oxy_label: Label
var _depth_label: Label
var _prompt_label: Label
var _hatch_prompt := ""
var _ray_prompt := ""

var _post_rect: ColorRect
var _post_mat: ShaderMaterial

var _inv_panel: PanelContainer
var _inv_list: VBoxContainer
var _zone_label: Label
var _bars := {}
var _bar_rows := {}
var _hud_timer := 0.0
var _lore_panel: PanelContainer
var _lore_title: Label
var _lore_body: Label
var _toast_box: VBoxContainer
var _title_screen: ColorRect
var _fabricator: PanelContainer
var _objective: Label
var _navigation: Label
var _nav_timer := 0.0
var _base: Node3D


func _ready() -> void:
	_player = get_parent() as DeepPlayer
	_build_ui()
	if _player != null:
		_player.oxygen_changed.connect(_on_oxygen_changed)
		_player.depth_changed.connect(_on_depth_changed)
		_on_oxygen_changed(_player.oxygen, DeepPlayer.MAX_OXYGEN)
		_on_depth_changed(_player.depth_m)
		var hatch := _player.get_node_or_null("EscotilhaController") as HatchController
		if hatch != null:
			hatch.prompt_changed.connect(func(txt: String) -> void:
				_hatch_prompt = txt
				_refresh_prompt())
		var ray := _player.get_node_or_null("Head/Camera3D/InteractionRay") as InteractionRay
		if ray != null:
			ray.target_changed.connect(func(txt: String) -> void:
				_ray_prompt = txt
				_refresh_prompt())

	Inventory.changed.connect(_refresh_inventory)
	Inventory.changed.connect(_refresh_objective)
	Inventory.notify.connect(_show_toast)
	Inventory.lore_opened.connect(_open_lore)
	Inventory.zone_changed.connect(func(zone_name: String) -> void:
		if _zone_label != null:
			_zone_label.text = "ZONA  ·  " + zone_name)
	_refresh_inventory()
	_refresh_objective()

	# Mostra tela inicial DEEP somente quando rodando o jogo normalmente (não no editor/headless).
	if not DisplayServer.get_name().to_lower().contains("headless"):
		_show_title_screen()


func _unhandled_input(event: InputEvent) -> void:
	if _title_screen != null and _title_screen.visible:
		return
	if _fabricator != null and _fabricator.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_C, KEY_ESCAPE]:
			_close_fabricator()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_C:
		if _player != null and _player.inside_capsule and not _player.controls_locked:
			_open_fabricator()
			get_viewport().set_input_as_handled()
		return
	if _lore_panel != null and _lore_panel.visible:
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel"):
			_close_lore()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("inventory"):
		_toggle_inventory()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel") and _inv_panel != null and _inv_panel.visible:
		_toggle_inventory()
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	_objective = Label.new()
	_objective.position = Vector2(22, 20)
	_objective.add_theme_font_size_override("font_size", 15)
	_objective.add_theme_color_override("font_color", Color(0.72, 0.91, 0.83))
	_objective.add_theme_color_override("font_outline_color", Color(0.01, 0.04, 0.06, 0.9))
	_objective.add_theme_constant_override("outline_size", 4)
	_objective.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_objective)
	_navigation = Label.new()
	_navigation.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_navigation.offset_left = -190
	_navigation.offset_right = 190
	_navigation.offset_top = 18
	_navigation.offset_bottom = 44
	_navigation.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_navigation.add_theme_color_override("font_color", Color(0.58, 0.87, 0.82))
	_navigation.add_theme_color_override("font_outline_color", Color(0.01, 0.04, 0.06))
	_navigation.add_theme_constant_override("outline_size", 4)
	_navigation.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_navigation)
	# --- 1. Vinheta + grão de filme + pulso oxigênio baixo ---
	_post_rect = ColorRect.new()
	_post_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := load("res://shaders/tela_post.gdshader") as Shader
	if sh != null:
		_post_mat = ShaderMaterial.new()
		_post_mat.shader = sh
		_post_rect.material = _post_mat
	add_child(_post_rect)

	# --- 2. Bloco Oxigênio e Profundidade (inferior esquerdo) ---
	var panel := _styled_panel()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	panel.offset_left = 20.0
	panel.offset_right = 274.0
	panel.offset_top = -200.0
	panel.offset_bottom = -20.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	var top_row := HBoxContainer.new()
	vbox.add_child(top_row)

	_oxy_label = Label.new()
	_oxy_label.text = "Oxigênio  90s"
	_oxy_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_oxy_label.add_theme_font_size_override("font_size", 14)
	_oxy_label.add_theme_color_override("font_color", Color(0.84, 0.91, 0.90))
	top_row.add_child(_oxy_label)

	_depth_label = Label.new()
	_depth_label.text = "0.0 m"
	_depth_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_depth_label.add_theme_font_size_override("font_size", 14)
	_depth_label.add_theme_color_override("font_color", Color(0.68, 0.80, 0.78))
	top_row.add_child(_depth_label)

	_zone_label = Label.new()
	_zone_label.text = ""
	_zone_label.add_theme_font_size_override("font_size", 12)
	_zone_label.add_theme_color_override("font_color", Color(0.55, 0.90, 0.94))
	vbox.add_child(_zone_label)

	_oxy_bar = ProgressBar.new()
	_oxy_bar.min_value = 0.0
	_oxy_bar.max_value = 100.0
	_oxy_bar.value = 100.0
	_oxy_bar.show_percentage = false
	_oxy_bar.custom_minimum_size = Vector2(224.0, 12.0)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.12, 0.13, 0.9)
	bg.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.32, 0.66, 0.64, 0.95)
	fill.set_corner_radius_all(3)
	_oxy_bar.add_theme_stylebox_override("background", bg)
	_oxy_bar.add_theme_stylebox_override("fill", fill)
	vbox.add_child(_oxy_bar)
	for key in ["fome", "sede", "temp", "vida", "bateria"]:
		var info: Array = {"fome": ["Fome", Color(0.88, 0.62, 0.30)], "sede": ["Sede", Color(0.38, 0.70, 0.95)],
			"temp": ["Calor", Color(0.95, 0.45, 0.30)], "vida": ["Vida", Color(0.85, 0.28, 0.32)],
			"bateria": ["Lanterna", Color(0.95, 0.90, 0.55)]}[key]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var lab := Label.new()
		lab.text = info[0]
		lab.custom_minimum_size = Vector2(62, 0)
		lab.add_theme_font_size_override("font_size", 11)
		lab.add_theme_color_override("font_color", Color(0.72, 0.80, 0.80))
		row.add_child(lab)
		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = 100.0
		bar.value = 100.0
		bar.show_percentage = false
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size = Vector2(150.0, 6.0)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var bbg := StyleBoxFlat.new()
		bbg.bg_color = Color(0.08, 0.12, 0.13, 0.9)
		bbg.set_corner_radius_all(2)
		var bfill := StyleBoxFlat.new()
		bfill.bg_color = info[1]
		bfill.set_corner_radius_all(2)
		bar.add_theme_stylebox_override("background", bbg)
		bar.add_theme_stylebox_override("fill", bfill)
		row.add_child(bar)
		vbox.add_child(row)
		_bars[key] = bar
		_bar_rows[key] = row
	_bar_rows["vida"].visible = false
	_bar_rows["bateria"].visible = false

	# --- 3. Prompt central de interação ---
	_prompt_label = Label.new()
	_prompt_label.text = ""
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_label.offset_left = -280.0
	_prompt_label.offset_right = 280.0
	_prompt_label.offset_top = -86.0
	_prompt_label.offset_bottom = -50.0
	_prompt_label.add_theme_font_size_override("font_size", 17)
	_prompt_label.add_theme_color_override("font_color", Color(0.94, 0.88, 0.72))
	_prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_prompt_label)

	# --- 4. Dica discreta (inferior direito) ---
	var hint := Label.new()
	hint.text = "E interagir  ·  F lanterna  ·  G comer  ·  Tab inventário  ·  C fabricar"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.offset_left = -360.0
	hint.offset_right = -20.0
	hint.offset_top = -42.0
	hint.offset_bottom = -18.0
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.62, 0.72, 0.72, 0.75))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)

	# --- 5. Notificações (superior direito) ---
	_toast_box = VBoxContainer.new()
	_toast_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_toast_box.offset_left = -340.0
	_toast_box.offset_right = -20.0
	_toast_box.offset_top = 20.0
	_toast_box.offset_bottom = 260.0
	_toast_box.add_theme_constant_override("separation", 6)
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast_box)

	# --- 6. Painel de Inventário (Tab) ---
	_inv_panel = _styled_panel()
	_inv_panel.visible = false
	_inv_panel.set_anchors_preset(Control.PRESET_CENTER)
	_inv_panel.offset_left = -210.0
	_inv_panel.offset_right = 210.0
	_inv_panel.offset_top = -180.0
	_inv_panel.offset_bottom = 180.0
	add_child(_inv_panel)

	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 8)
	_inv_panel.add_child(iv)
	var ititle := Label.new()
	ititle.text = "INVENTÁRIO  (Tab para fechar)"
	ititle.add_theme_font_size_override("font_size", 15)
	ititle.add_theme_color_override("font_color", Color(0.86, 0.92, 0.90))
	iv.add_child(ititle)
	_inv_list = VBoxContainer.new()
	_inv_list.add_theme_constant_override("separation", 5)
	iv.add_child(_inv_list)

	# --- 7. Painel de Lore (Ruína EDEN / Operação TITÃ) ---
	_lore_panel = _styled_panel()
	_lore_panel.visible = false
	_lore_panel.set_anchors_preset(Control.PRESET_CENTER)
	_lore_panel.offset_left = -310.0
	_lore_panel.offset_right = 310.0
	_lore_panel.offset_top = -190.0
	_lore_panel.offset_bottom = 190.0
	add_child(_lore_panel)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 10)
	_lore_panel.add_child(lv)
	_lore_title = Label.new()
	_lore_title.add_theme_font_size_override("font_size", 18)
	_lore_title.add_theme_color_override("font_color", Color(0.62, 0.90, 0.92))
	lv.add_child(_lore_title)
	_lore_body = Label.new()
	_lore_body.autowrap_mode = TextServer.AUTOWRAP_WORD
	_lore_body.add_theme_font_size_override("font_size", 14)
	_lore_body.add_theme_color_override("font_color", Color(0.86, 0.90, 0.88))
	lv.add_child(_lore_body)
	var lclose := Label.new()
	lclose.text = "Pressione E ou Esc para fechar"
	lclose.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lclose.add_theme_font_size_override("font_size", 12)
	lclose.add_theme_color_override("font_color", Color(0.65, 0.74, 0.74))
	lv.add_child(lclose)

	# --- 8. Tela Inicial DEEP ---
	_title_screen = ColorRect.new()
	_title_screen.visible = false
	_title_screen.color = Color(0.015, 0.045, 0.06, 0.56)
	_title_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_title_screen)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_screen.add_child(center)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 14)
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(tv)

	var station := Label.new()
	station.text = "EXPEDIÇÃO  /  OCEANO ABISSAL"
	station.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	station.add_theme_font_size_override("font_size", 13)
	station.add_theme_color_override("font_color", Color(0.72, 0.79, 0.73))
	tv.add_child(station)

	var title := Label.new()
	title.text = "DEEP : NEREUS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var title_font := SystemFont.new()
	title_font.font_names = PackedStringArray(["Georgia", "Cambria", "serif"])
	title.add_theme_font_override("font", title_font)
	title.add_theme_font_size_override("font_size", 58)
	title.add_theme_color_override("font_color", Color(0.86, 0.93, 0.92))
	tv.add_child(title)

	var rule := ColorRect.new()
	rule.color = Color(0.52, 0.72, 0.68, 0.8)
	rule.custom_minimum_size = Vector2(180, 1)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(rule)

	var sub := Label.new()
	sub.text = "NEREUS  ·  PROJETO EDEN"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color(0.55, 0.76, 0.76))
	tv.add_child(sub)

	var btn := Button.new()
	btn.text = "  JOGAR  "
	btn.custom_minimum_size = Vector2(200.0, 48.0)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 18)
	btn.pressed.connect(_start_game)
	tv.add_child(btn)


func _styled_panel() -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.04, 0.07, 0.08, 0.80)
	s.border_color = Color(0.28, 0.44, 0.44, 0.62)
	s.set_border_width_all(1)
	s.set_corner_radius_all(6)
	s.set_content_margin_all(14)
	p.add_theme_stylebox_override("panel", s)
	return p

func _process(delta: float) -> void:
	_nav_timer -= delta
	if _nav_timer > 0.0 or _player == null or _navigation == null:
		return
	_nav_timer = 0.25
	if _base == null:
		var root := get_tree().current_scene
		if root != null:
			_base = root.get_node_or_null("Capsula") as Node3D
	if _base == null:
		return
	if _player.inside_capsule:
		_navigation.text = "BASE EDEN  ·  C Fabricar"
		return
	var cam := _player.camera
	if cam == null:
		return
	var dir := _base.global_position - cam.global_position
	var local_dir := cam.global_transform.basis.inverse() * dir
	var bearing := atan2(local_dir.x, -local_dir.z)
	var arrow := "↑"
	if absf(bearing) > 2.35:
		arrow = "↓"
	elif bearing > 0.35:
		arrow = "→"
	elif bearing < -0.35:
		arrow = "←"
	_navigation.text = "%s  BASE EDEN  ·  %d m" % [arrow, roundi(dir.length())]
	if Inventory.has_sonar():
		var cache := ExplorationManager.nearest_cache(get_tree(), cam.global_position)
		if cache != null:
			var cdir := cache.global_position - cam.global_position
			var cl := cam.global_transform.basis.inverse() * cdir
			var cb := atan2(cl.x, -cl.z)
			var carrow := "↑" if absf(cb) < 0.35 else ("↓" if absf(cb) > 2.35 else ("→" if cb > 0 else "←"))
			_navigation.text += "\n%s  SONAR · CACHE  ·  %d m" % [carrow, roundi(cdir.length())]
	if Inventory.upgrades.has(&"traje") and not Inventory.lore_found.has("REGISTRO EDEN-09 · OPERAÇÃO TITÃ"):
		var ruins := get_tree().get_nodes_in_group("deep_ruin")
		if not ruins.is_empty():
			var ruin := ruins[0] as Node3D
			var signal_dir := ruin.global_position - cam.global_position
			var local_signal := cam.global_transform.basis.inverse() * signal_dir
			var angle := atan2(local_signal.x, -local_signal.z)
			var sign_arrow := "↑" if absf(angle) < 0.35 else ("↓" if absf(angle) > 2.35 else ("→" if angle > 0 else "←"))
			_navigation.text += "\n%s  SINAL EDEN  ·  %d m" % [sign_arrow, roundi(signal_dir.length())]

func _refresh_objective() -> void:
	if _objective == null:
		return
	var task := "Colete ferro e cobre. Instale o tanque na cápsula [C]."
	if Inventory.upgrades.has(&"tanque"):
		task = "Explore os cristais e instale o traje de profundidade [C]."
	if Inventory.upgrades.has(&"traje"):
		task = "Procure a ruína EDEN nas águas profundas."
	if Inventory.upgrades.has(&"traje") and not Inventory.upgrades.has(&"farol"):
		task = "Procure a ruína EDEN. Escaneie fauna [E] e abra caches para o farol e o sonar."
	if Inventory.lore_found.has("REGISTRO EDEN-09 · OPERAÇÃO TITÃ"):
		task = "Retorne à cápsula e salve. Complete o diário e instale o casco abissal."
	_objective.text = "MISSÃO  /  " + task

func _open_fabricator() -> void:
	if _fabricator != null:
		return
	var panel := preload("res://scripts/fabricator_panel.gd").new()
	_fabricator = panel
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -240
	panel.offset_right = 240
	panel.offset_top = -215
	panel.offset_bottom = 215
	add_child(panel)
	panel.closed.connect(_close_fabricator)
	_player.controls_locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _close_fabricator() -> void:
	if _fabricator != null:
		_fabricator.queue_free()
		_fabricator = null
	if _player != null:
		_player.controls_locked = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _show_title_screen() -> void:
	_title_screen.visible = true
	if _player != null:
		_player.controls_locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _start_game() -> void:
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_title_screen, "modulate:a", 0.0, 0.45)
	await tw.finished
	_title_screen.visible = false
	if _player != null:
		_player.controls_locked = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _toggle_inventory() -> void:
	var open := not _inv_panel.visible
	_inv_panel.visible = open
	if _player != null:
		_player.controls_locked = open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	if open:
		_refresh_inventory()


func _refresh_inventory() -> void:
	if _inv_list == null:
		return
	for c in _inv_list.get_children():
		c.queue_free()
	var journal := Label.new()
	journal.text = "Diário  ·  " + Inventory.exploration_summary()
	journal.autowrap_mode = TextServer.AUTOWRAP_WORD
	journal.add_theme_font_size_override("font_size", 13)
	journal.add_theme_color_override("font_color", Color(0.55, 0.90, 0.94))
	_inv_list.add_child(journal)
	if Inventory.items.is_empty():
		var empty := Label.new()
		empty.text = "Mochila vazia. Explore o recife e aperte E para coletar."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD
		empty.add_theme_color_override("font_color", Color(0.62, 0.72, 0.72))
		_inv_list.add_child(empty)
		return
	for id: StringName in Inventory.items:
		var lbl := Label.new()
		lbl.text = "%s  ×%d" % [Inventory.display_name(id), int(Inventory.items[id])]
		lbl.add_theme_color_override("font_color", Inventory.color_of(id))
		lbl.add_theme_font_size_override("font_size", 15)
		_inv_list.add_child(lbl)


func _open_lore(title: String, body: String) -> void:
	_lore_title.text = title
	_lore_body.text = body
	_lore_panel.visible = true
	if _player != null:
		_player.controls_locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_lore() -> void:
	_lore_panel.visible = false
	if _player != null:
		_player.controls_locked = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _show_toast(text: String, color: Color) -> void:
	if _toast_box == null:
		return
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", color)
	_toast_box.add_child(lbl)
	var tw := create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.5)
	tw.finished.connect(lbl.queue_free)


func _refresh_prompt() -> void:
	if _prompt_label == null:
		return
	_prompt_label.text = _hatch_prompt if not _hatch_prompt.is_empty() else _ray_prompt


func _on_oxygen_changed(current: float, maximum: float) -> void:
	if _oxy_bar == null:
		return
	var pct := clampf(current / maxf(maximum, 1.0), 0.0, 1.0)
	_oxy_bar.value = pct * 100.0
	_oxy_label.text = "Oxigênio  %ds" % int(ceil(current))
	var fill := _oxy_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if fill != null:
		if pct < 0.25:
			fill.bg_color = Color(0.82, 0.32, 0.28, 0.95)
		elif pct < 0.50:
			fill.bg_color = Color(0.78, 0.66, 0.34, 0.95)
		else:
			fill.bg_color = Color(0.32, 0.66, 0.64, 0.95)


func _physics_process(delta: float) -> void:
	if _player == null or _player.survival == null:
		return
	var sv := _player.survival
	if _post_mat != null:
		_post_mat.set_shader_parameter("low_oxygen", sv.screen_low_oxygen())
		_post_mat.set_shader_parameter("blink", sv.screen_blink())
		_post_mat.set_shader_parameter("cold", sv.screen_cold())
	_hud_timer -= delta
	if _hud_timer > 0.0:
		return
	_hud_timer = 0.1
	(_bars["fome"] as ProgressBar).value = sv.hunger
	(_bars["sede"] as ProgressBar).value = sv.thirst
	(_bars["temp"] as ProgressBar).value = sv.warmth
	(_bars["vida"] as ProgressBar).value = sv.health
	(_bars["bateria"] as ProgressBar).value = sv.battery
	_bar_rows["vida"].visible = sv.health < 99.0
	_bar_rows["bateria"].visible = sv.has_flashlight()
	# Barras críticas ficam vermelhas.
	for key in ["fome", "sede", "temp"]:
		var f := (_bars[key] as ProgressBar).get_theme_stylebox("fill") as StyleBoxFlat
		var v: float = (_bars[key] as ProgressBar).value
		f.bg_color.a = 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() * 0.008)) if v < 15.0 else 0.95
	_update_pressure_label()


func _update_pressure_label() -> void:
	if _depth_label == null:
		return
	var d := maxf(_player.depth_m, 0.0)
	_depth_label.text = "%.0f m  ·  %.1f atm" % [d, Survival.pressure_atm(d)]
	var over := d > Inventory.depth_rating()
	_depth_label.add_theme_color_override("font_color", Color(0.95, 0.40, 0.35) if over else Color(0.68, 0.80, 0.78))


func _on_depth_changed(depth_m: float) -> void:
	if _depth_label != null:
		_depth_label.text = "%.0f m  ·  %.1f atm" % [maxf(depth_m, 0.0), Survival.pressure_atm(depth_m)]
	if _post_mat != null:
		_post_mat.set_shader_parameter("underwater", 1.0 if depth_m > 0.2 else 0.0)
