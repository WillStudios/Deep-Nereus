class_name DegradedReef
extends Area3D
## Etapa 9 — Área degradada (corais/plantas cinzentos da Kenney Nature Kit) perto da cápsula.
## Ao usar 3 Amostras Orgânicas nela, restaura com animação suave por Tweens:
## cor viva volta, bioluminescência acende e um cardume de peixes chega ao redor!

const REQUIRED_SAMPLES := 3

const REEF_MODELS := [
	"res://assets/models/kenney_nature/mushroom_redGroup.glb",
	"res://assets/models/kenney_nature/plant_bushDetailed.glb",
	"res://assets/models/kenney_nature/flower_purpleB.glb",
	"res://assets/models/kenney_nature/mushroom_tanGroup.glb",
	"res://assets/models/kenney_nature/flower_redB.glb",
]

var restored := false
var _coral_mats: Array[StandardMaterial3D] = []
var _coral_nodes: Array[Node3D] = []
var _light: OmniLight3D


func _ready() -> void:
	add_to_group(&"deep_interactive")
	add_to_group(&"deep_restoration")
	monitorable = true
	monitoring = false

	var offsets := [
		Vector3(0.0, 0.0, 0.0),
		Vector3(2.1, -0.1, 1.2),
		Vector3(-2.0, -0.15, 0.9),
		Vector3(0.9, -0.05, -2.1),
		Vector3(-1.4, -0.1, -1.8),
	]
	for i in offsets.size():
		var scene := load(REEF_MODELS[i % REEF_MODELS.size()]) as PackedScene
		if scene == null:
			continue
		var node := scene.instantiate() as Node3D
		if node == null:
			continue
		node.position = offsets[i]
		node.rotation.y = float(i) * 1.3
		node.scale = Vector3.ONE * (1.8 + float(i % 3) * 0.35)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.32, 0.34, 0.35) # Cinza degradado inicial
		mat.roughness = 0.85
		mat.emission_enabled = true
		mat.emission = Color(0.0, 0.0, 0.0)
		mat.emission_energy_multiplier = 0.0
		_apply_material_recursive(node, mat)
		_coral_mats.append(mat)
		_coral_nodes.append(node)
		add_child(node)

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 4.0
	col.shape = sph
	col.position = Vector3(0.0, 0.8, 0.0)
	add_child(col)

	_light = OmniLight3D.new()
	_light.position = Vector3(0.0, 1.8, 0.0)
	_light.light_color = Color(0.42, 0.88, 0.76)
	_light.light_energy = 0.0
	_light.omni_range = 16.0
	_light.shadow_enabled = false
	add_child(_light)
	if Inventory.reef_restored:
		restored = true
		remove_from_group("deep_interactive")
		monitorable = false
		_restore_visuals()


func _apply_material_recursive(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = mat
	for child in node.get_children():
		_apply_material_recursive(child, mat)


func interact_label() -> String:
	if restored:
		return ""
	var have := Inventory.count(&"amostra_organica")
	if have >= REQUIRED_SAMPLES:
		return "E — Restaurar Recife Degradado (3/3 Amostras Orgânicas)"
	return "Recife Degradado — precisa de 3 Amostras Orgânicas (tem %d/3)" % have


func on_interact(_player: DeepPlayer) -> void:
	if restored:
		return
	if Inventory.count(&"amostra_organica") < REQUIRED_SAMPLES:
		Inventory.notify.emit("Colete 3 Amostras Orgânicas perto dos corais para restaurar esta área.", Color(0.85, 0.72, 0.42))
		return
	Inventory.consume(&"amostra_organica", REQUIRED_SAMPLES)
	restored = true
	Inventory.reef_restored = true
	remove_from_group(&"deep_interactive")
	monitorable = false
	Inventory.notify.emit("Recife restaurado! A vida e a bioluminescência estão voltando.", Color(0.45, 0.94, 0.78))
	Inventory.changed.emit()
	_restore_visuals()

func _restore_visuals() -> void:
	var palette := [
		Color(0.28, 0.72, 0.62),
		Color(0.76, 0.42, 0.56),
		Color(0.42, 0.76, 0.52),
		Color(0.78, 0.58, 0.36),
		Color(0.36, 0.68, 0.78),
	]
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for i in _coral_mats.size():
		var mat := _coral_mats[i]
		var target_col: Color = palette[i % palette.size()]
		tw.tween_property(mat, "albedo_color", target_col, 2.2)
		tw.tween_property(mat, "emission", target_col.lightened(0.2), 2.2)
		tw.tween_property(mat, "emission_energy_multiplier", 1.15, 2.2)
		if i < _coral_nodes.size():
			tw.tween_property(_coral_nodes[i], "scale", _coral_nodes[i].scale * 1.18, 2.2)
	if _light != null:
		tw.tween_property(_light, "light_energy", 2.0, 2.2)

	# Cardume de peixes chega ao recife restaurado!
	for i in 5:
		var fish := ReefCreature.new()
		fish.kind = ReefCreature.Kind.PEIXE
		fish.orbit_radius = 4.2 + float(i) * 0.6
		fish.phase = float(i) * 1.25
		fish.position = global_position + Vector3(cos(float(i)) * 3.0, 1.8 + float(i % 2) * 0.8, sin(float(i)) * 3.0)
		get_parent().add_child(fish)
