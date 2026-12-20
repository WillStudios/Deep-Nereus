extends Node
## Inventário global simples de Deep: Nereus (aberto com Tab).

signal changed()
signal item_added(id: StringName, display_name: String, total: int)
signal notify(text: String, color: Color)
signal lore_opened(title: String, body: String)

const NAMES := {
	&"ferro": "Minério de Ferro",
	&"cobre": "Minério de Cobre",
	&"ouro": "Minério de Ouro",
	&"cristal": "Cristal de Nereus",
	&"amostra_organica": "Amostra Orgânica",
	&"carne_peixe": "Carne de Peixe",
	&"gel_bioluminescente": "Gel Bioluminescente",
	&"amostra_casco": "Amostra de Casco",
	&"quitina": "Quitina de Caranguejo",
}

const COLORS := {
	&"ferro": Color(0.72, 0.75, 0.78),
	&"cobre": Color(0.84, 0.56, 0.36),
	&"ouro": Color(0.92, 0.78, 0.36),
	&"cristal": Color(0.55, 0.90, 0.94),
	&"amostra_organica": Color(0.52, 0.84, 0.62),
	&"carne_peixe": Color(0.86, 0.68, 0.54),
	&"gel_bioluminescente": Color(0.92, 0.45, 0.82),
	&"amostra_casco": Color(0.64, 0.78, 0.62),
	&"quitina": Color(0.82, 0.52, 0.42),
}

var items: Dictionary = {}
var lore_found: Array[String] = []
var reef_restored := false
var upgrades: Dictionary = {}

const RECIPES := {
	&"tanque": {"name": "Tanque ampliado", "cost": {&"ferro": 2, &"cobre": 1}, "requires": &""},
	&"traje": {"name": "Traje de profundidade", "cost": {&"ferro": 3, &"cristal": 2}, "requires": &"tanque"},
	&"farol": {"name": "Farol biológico", "cost": {&"gel_bioluminescente": 2, &"ouro": 1}, "requires": &"traje"},
}

func oxygen_capacity() -> float:
	return 150.0 if upgrades.has(&"tanque") else 90.0

func depth_rating() -> float:
	return 85.0 if upgrades.has(&"traje") else 35.0

func can_craft(id: StringName) -> bool:
	if not RECIPES.has(id) or upgrades.has(id):
		return false
	var recipe: Dictionary = RECIPES[id]
	var required: StringName = recipe["requires"]
	if required != &"" and not upgrades.has(required):
		return false
	for item: StringName in recipe["cost"]:
		if count(item) < int(recipe["cost"][item]):
			return false
	return true

func craft(id: StringName) -> bool:
	if not can_craft(id):
		return false
	var recipe: Dictionary = RECIPES[id]
	for item: StringName in recipe["cost"]:
		consume(item, int(recipe["cost"][item]))
	upgrades[id] = true
	changed.emit()
	notify.emit("Melhoria instalada: %s" % recipe["name"], Color(0.45, 0.92, 0.76))
	return true

func save_checkpoint() -> Error:
	var config := ConfigFile.new()
	config.set_value("progress", "items", items)
	config.set_value("progress", "upgrades", upgrades)
	config.set_value("progress", "lore", lore_found)
	config.set_value("progress", "reef_restored", reef_restored)
	return config.save("user://nereus_checkpoint.cfg")

func load_checkpoint() -> void:
	var config := ConfigFile.new()
	if config.load("user://nereus_checkpoint.cfg") != OK:
		return
	items = config.get_value("progress", "items", {})
	upgrades = config.get_value("progress", "upgrades", {})
	lore_found.assign(config.get_value("progress", "lore", []))
	reef_restored = bool(config.get_value("progress", "reef_restored", false))
	changed.emit()

func _ready() -> void:
	load_checkpoint()


func reset() -> void:
	items.clear()
	lore_found.clear()
	reef_restored = false
	upgrades.clear()
	changed.emit()


func add(id: StringName, amount: int = 1) -> int:
	if amount <= 0:
		return count(id)
	items[id] = count(id) + amount
	var label := display_name(id)
	item_added.emit(id, label, int(items[id]))
	notify.emit("+%d %s" % [amount, label], color_of(id))
	changed.emit()
	return int(items[id])


func consume(id: StringName, amount: int = 1) -> bool:
	if amount <= 0 or count(id) < amount:
		return false
	items[id] = count(id) - amount
	if int(items[id]) <= 0:
		items.erase(id)
	changed.emit()
	return true


func count(id: StringName) -> int:
	return int(items.get(id, 0))


func display_name(id: StringName) -> String:
	return String(NAMES.get(id, String(id)))


func color_of(id: StringName) -> Color:
	return COLORS.get(id, Color(0.85, 0.90, 0.90)) as Color


func open_lore(title: String, body: String) -> void:
	if not lore_found.has(title):
		lore_found.append(title)
		changed.emit()
	lore_opened.emit(title, body)
