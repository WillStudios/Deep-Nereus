extends Node
## Inventário global simples de Deep: Nereus (aberto com Tab).

signal changed()
signal item_added(id: StringName, display_name: String, total: int)
signal notify(text: String, color: Color)
signal lore_opened(title: String, body: String)
signal zone_changed(zone_name: String)
signal discovery_made(kind: StringName, id: StringName)

const NAMES := {
	&"ferro": "Minério de Ferro",
	&"cobre": "Minério de Cobre",
	&"ouro": "Minério de Ouro",
	&"cristal": "Cristal de Nereus",
	&"amostra_organica": "Amostra Orgânica",
	&"carne_peixe": "Carne Crua",
	&"gel_bioluminescente": "Gel Bioluminescente",
	&"amostra_casco": "Amostra de Casco",
	&"quitina": "Quitina de Caranguejo",
	&"perola": "Pérola Abissal",
	&"dado_biologico": "Dado Biológico",
	&"carne_cozida": "Carne Cozida",
	&"agua_bolsa": "Água do Peixe-Bolsa",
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
	&"perola": Color(0.86, 0.90, 1.0),
	&"dado_biologico": Color(0.58, 0.82, 1.0),
	&"carne_cozida": Color(0.72, 0.42, 0.26),
	&"agua_bolsa": Color(0.5, 0.8, 1.0),
}

var items: Dictionary = {}
var lore_found: Array[String] = []
var reef_restored := false
var upgrades: Dictionary = {}
## Diário de exploração: zonas visitadas, espécies registradas e caches abertos.
var zones_found: Array[StringName] = []
var species_found: Array[StringName] = []
var caches_opened: Array[StringName] = []
var current_zone := ""

const TOTAL_ZONES := 3
const TOTAL_SPECIES := 8
const TOTAL_CACHES := 9

const RECIPES := {
	&"tanque": {"name": "Tanque I (+30 s de oxigênio)", "cost": {&"ferro": 2}, "requires": &""},
	&"tanque2": {"name": "Tanque II (+60 s de oxigênio)", "cost": {&"ferro": 2, &"cobre": 1}, "requires": &"tanque"},
	&"tanque3": {"name": "Tanque III (+120 s de oxigênio)", "cost": {&"ouro": 2, &"cristal": 1}, "requires": &"tanque2"},
	&"traje_termico": {"name": "Traje de mergulho (isolamento térmico)", "cost": {&"amostra_organica": 2, &"quitina": 1}, "requires": &""},
	&"traje_reforcado": {"name": "Traje reforçado (quase sem frio)", "cost": {&"ouro": 1, &"quitina": 2}, "requires": &"traje_termico"},
	&"lanterna": {"name": "Lanterna estanque [F]", "cost": {&"cristal": 1, &"cobre": 1}, "requires": &""},
	&"traje": {"name": "Traje de profundidade", "cost": {&"ferro": 3, &"cristal": 2}, "requires": &"tanque"},
	&"farol": {"name": "Farol biológico", "cost": {&"gel_bioluminescente": 2, &"ouro": 1}, "requires": &"traje"},
	&"propulsor": {"name": "Propulsor de nado (+25% velocidade)", "cost": {&"cobre": 3, &"ouro": 1}, "requires": &"tanque"},
	&"sonar": {"name": "Sonar de descoberta (revela caches)", "cost": {&"cristal": 2, &"dado_biologico": 2}, "requires": &"tanque"},
	&"casco_abissal": {"name": "Casco abissal (150 m)", "cost": {&"perola": 3, &"ouro": 2, &"dado_biologico": 3}, "requires": &"farol"},
}

## Receitas repetíveis (cozinha do fabricador).
const COOKING := {
	&"carne_cozida": {"name": "Cozinhar carne (+45 fome)", "cost": {&"carne_peixe": 1}, "yields": &"carne_cozida"},
}

func can_cook(id: StringName) -> bool:
	if not COOKING.has(id):
		return false
	for item: StringName in COOKING[id]["cost"]:
		if count(item) < int(COOKING[id]["cost"][item]):
			return false
	return true

func cook(id: StringName) -> bool:
	if not can_cook(id):
		return false
	for item: StringName in COOKING[id]["cost"]:
		consume(item, int(COOKING[id]["cost"][item]))
	add(COOKING[id]["yields"], 1)
	return true

func swim_multiplier() -> float:
	return 1.25 if upgrades.has(&"propulsor") else 1.0

func has_sonar() -> bool:
	return upgrades.has(&"sonar")

func enter_zone(id: StringName, zone_name: String) -> bool:
	current_zone = zone_name
	zone_changed.emit(zone_name)
	if zones_found.has(id):
		return false
	zones_found.append(id)
	discovery_made.emit(&"zona", id)
	notify.emit("Nova zona descoberta: %s" % zone_name, Color(0.55, 0.90, 0.94))
	changed.emit()
	return true

## Registra uma espécie escaneada. A primeira vez rende um Dado Biológico.
func register_species(id: StringName, display: String) -> bool:
	if species_found.has(id):
		return false
	species_found.append(id)
	discovery_made.emit(&"especie", id)
	notify.emit("Espécie registrada: %s" % display, Color(0.58, 0.82, 1.0))
	add(&"dado_biologico", 1)
	return true

## Morte: perde metade (arredondada para cima) de cada pilha de itens.
func lose_half_items() -> void:
	for id: StringName in items.keys():
		var n := int(items[id])
		var left := n - int(ceil(n / 2.0))
		if left <= 0:
			items.erase(id)
		else:
			items[id] = left
	changed.emit()
	notify.emit("Você perdeu metade dos itens.", Color(0.95, 0.45, 0.40))

func register_cache(id: StringName) -> bool:
	if caches_opened.has(id):
		return false
	caches_opened.append(id)
	discovery_made.emit(&"cache", id)
	changed.emit()
	return true

func exploration_summary() -> String:
	return "Zonas %d/%d  ·  Espécies %d/%d  ·  Caches %d/%d" % [zones_found.size(), TOTAL_ZONES,
		species_found.size(), TOTAL_SPECIES, caches_opened.size(), TOTAL_CACHES]

func oxygen_capacity() -> float:
	# Começa com 20 s; cada tanque soma segundos.
	var cap := 20.0
	if upgrades.has(&"tanque"):
		cap += 30.0
	if upgrades.has(&"tanque2"):
		cap += 60.0
	if upgrades.has(&"tanque3"):
		cap += 120.0
	return cap

func depth_rating() -> float:
	if upgrades.has(&"casco_abissal"):
		return 150.0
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
	config.set_value("progress", "zones", zones_found)
	config.set_value("progress", "species", species_found)
	config.set_value("progress", "caches", caches_opened)
	return config.save("user://nereus_checkpoint.cfg")

func load_checkpoint() -> void:
	var config := ConfigFile.new()
	if config.load("user://nereus_checkpoint.cfg") != OK:
		return
	items = config.get_value("progress", "items", {})
	upgrades = config.get_value("progress", "upgrades", {})
	lore_found.assign(config.get_value("progress", "lore", []))
	reef_restored = bool(config.get_value("progress", "reef_restored", false))
	zones_found.assign(config.get_value("progress", "zones", []))
	species_found.assign(config.get_value("progress", "species", []))
	caches_opened.assign(config.get_value("progress", "caches", []))
	changed.emit()

func _ready() -> void:
	load_checkpoint()


func reset() -> void:
	items.clear()
	lore_found.clear()
	reef_restored = false
	upgrades.clear()
	zones_found.clear()
	species_found.clear()
	caches_opened.clear()
	current_zone = ""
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
