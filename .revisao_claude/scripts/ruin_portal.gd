class_name RuinPortal
extends Area3D
## Etapa 8 — Portal da Ruína do Projeto EDEN em (82, y_terreno, 18).
## Usa modelos CC0 da Kenney Nature Kit (statue_ring + obelisk + colunas danificadas).
## Luz ciano fraca + luz quente de tecnologia humana; interação E revela a Operação TITÃ.

const LORE_TITLE := "REGISTRO EDEN-09 · OPERAÇÃO TITÃ"
const LORE_BODY := (
	"ARQUIVO RECUPERADO — ESTAÇÃO SUBMERSA DO PROJETO EDEN\n\n"
	+ "A tecnologia MATRIZ foi ativada sem contenção biológica completa. Em vez de apenas "
	+ "remediar o recife, o pulso estimulou crescimento acelerado nos organismos profundos.\n\n"
	+ "A OPERAÇÃO TITÃ criou espécimes colossais para restaurar grandes bacias oceânicas. "
	+ "Eles sobreviveram à evacuação. Continuam atravessando as fossas abaixo de 60 metros.\n\n"
	+ "NOTA FINAL: Nereus responde à restauração. Cure o recife raso antes de descer mais fundo."
)

var _light: OmniLight3D
var _t := 0.0


func _ready() -> void:
	add_to_group(&"deep_interactive")
	add_to_group(&"deep_ruin")
	monitorable = true
	monitoring = false

	var ring_scene := load("res://assets/models/kenney_nature/statue_ring.glb") as PackedScene
	if ring_scene != null:
		var ring := ring_scene.instantiate() as Node3D
		ring.name = "AnelPortal"
		ring.scale = Vector3.ONE * 4.5
		add_child(ring)

	var col_scene := load("res://assets/models/kenney_nature/statue_columnDamaged.glb") as PackedScene
	if col_scene != null:
		for side in [-1.0, 1.0]:
			var col_node := col_scene.instantiate() as Node3D
			col_node.position = Vector3(side * 3.4, 0.0, 0.8)
			col_node.scale = Vector3.ONE * 3.2
			col_node.rotation.y = side * 0.4
			add_child(col_node)

	var ob_scene := load("res://assets/models/kenney_nature/statue_obelisk.glb") as PackedScene
	if ob_scene != null:
		var ob := ob_scene.instantiate() as Node3D
		ob.position = Vector3(0.0, 0.0, -3.2)
		ob.scale = Vector3.ONE * 3.6
		add_child(ob)

	# Colisões físicas simples (caixas) para pilares do portal, colunas laterais e obelisco.
	var solid := StaticBody3D.new()
	solid.name = "ColisaoRuina_col"
	add_child(solid)
	_add_solid_box(solid, "PilarAnelEsq", Vector3(1.2, 4.8, 1.2), Vector3(-2.1, 2.4, 0.0))
	_add_solid_box(solid, "PilarAnelDir", Vector3(1.2, 4.8, 1.2), Vector3(2.1, 2.4, 0.0))
	_add_solid_box(solid, "ColunaEsq", Vector3(1.3, 3.6, 1.3), Vector3(-3.4, 1.8, 0.8))
	_add_solid_box(solid, "ColunaDir", Vector3(1.3, 3.6, 1.3), Vector3(3.4, 1.8, 0.8))
	_add_solid_box(solid, "Obelisco", Vector3(1.4, 5.2, 1.4), Vector3(0.0, 2.6, -3.2))

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 4.6
	col.shape = sph
	col.position = Vector3(0.0, 2.4, 0.0)
	add_child(col)

	_light = OmniLight3D.new()
	_light.position = Vector3(0.0, 2.8, 0.0)
	_light.light_color = Color(0.45, 0.86, 0.90)
	_light.light_energy = 2.2
	_light.omni_range = 20.0
	_light.shadow_enabled = false
	add_child(_light)

	var warm := OmniLight3D.new()
	warm.position = Vector3(0.0, 1.2, 1.8)
	warm.light_color = Color(1.0, 0.72, 0.42)
	warm.light_energy = 1.5
	warm.omni_range = 12.0
	warm.shadow_enabled = false
	add_child(warm)


func _process(delta: float) -> void:
	if _light != null:
		_t += delta
		_light.light_energy = 1.8 + 0.55 * (0.5 + 0.5 * sin(_t * 1.1))


func interact_label() -> String:
	return "E — Examinar Ruína EDEN (Registro Operação TITÃ)"


func on_interact(_player: DeepPlayer) -> void:
	Inventory.open_lore(LORE_TITLE, LORE_BODY)


func _add_solid_box(parent: StaticBody3D, n: String, sz: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.name = n
	var bx := BoxShape3D.new()
	bx.size = sz
	cs.shape = bx
	cs.position = pos
	parent.add_child(cs)
