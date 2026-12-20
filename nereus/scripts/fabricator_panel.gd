extends PanelContainer
## Fabricador da cápsula.

signal closed
var _rows: VBoxContainer
var _message: Label

func _ready() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.075, 0.09, 0.97)
	style.border_color = Color(0.29, 0.68, 0.64)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(22)
	add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	add_child(column)
	var heading := Label.new()
	heading.text = "FABRICADOR  /  EDEN"
	heading.add_theme_font_size_override("font_size", 22)
	heading.modulate = Color(0.58, 0.91, 0.82)
	column.add_child(heading)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 10)
	column.add_child(_rows)
	_message = Label.new()
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD
	_message.text = "Instale as melhorias em sequência."
	column.add_child(_message)
	var save := Button.new()
	save.text = "Salvar progresso"
	save.pressed.connect(_save)
	column.add_child(save)
	var close := Button.new()
	close.text = "Fechar  [C / Esc]"
	close.pressed.connect(func(): closed.emit())
	column.add_child(close)
	_refresh()

func _refresh() -> void:
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for id: StringName in Inventory.RECIPES:
		var recipe: Dictionary = Inventory.RECIPES[id]
		var button := Button.new()
		var costs := PackedStringArray()
		for item: StringName in recipe["cost"]:
			costs.append("%s %d/%d" % [Inventory.display_name(item), Inventory.count(item), recipe["cost"][item]])
		var installed := Inventory.upgrades.has(id)
		button.text = "%s%s\n%s" % [recipe["name"], "  ·  Instalado" if installed else "", "  ·  ".join(costs)]
		button.disabled = not Inventory.can_craft(id)
		button.pressed.connect(_craft.bind(id))
		_rows.add_child(button)
	for id: StringName in Inventory.COOKING:
		var recipe: Dictionary = Inventory.COOKING[id]
		var cook_btn := Button.new()
		var costs := PackedStringArray()
		for item: StringName in recipe["cost"]:
			costs.append("%s %d/%d" % [Inventory.display_name(item), Inventory.count(item), recipe["cost"][item]])
		cook_btn.text = "%s  ·  você tem %d\n%s" % [recipe["name"], Inventory.count(recipe["yields"]), "  ·  ".join(costs)]
		cook_btn.disabled = not Inventory.can_cook(id)
		cook_btn.pressed.connect(func() -> void:
			if Inventory.cook(id):
				_message.text = "Carne cozida! Pressione G fora do fabricador para comer."
				_refresh())
		_rows.add_child(cook_btn)

func _craft(id: StringName) -> void:
	if Inventory.craft(id):
		_message.text = "Melhoria instalada. Salve na cápsula para guardar o progresso."
		_refresh()

func _save() -> void:
	_message.text = "Progresso salvo." if Inventory.save_checkpoint() == OK else "Não foi possível salvar."
