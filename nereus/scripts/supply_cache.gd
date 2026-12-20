class_name SupplyCache
extends Area3D
## Cache de suprimentos EDEN escondido no fundo. Abre com E e entrega materiais
## de acordo com o bioma. Com o Sonar instalado, emite um feixe de luz visível de longe.

var cache_id: StringName = &"cache_0"
var biome := Biome.Id.RECIFE

const LOOT := {
	Biome.Id.RECIFE: {&"ferro": 2, &"cobre": 1, &"perola": 1},
	Biome.Id.CRISTAIS: {&"cristal": 2, &"ouro": 1, &"perola": 1},
	Biome.Id.ABISSO: {&"ouro": 2, &"perola": 2, &"gel_bioluminescente": 1},
}

var _opened := false
var _lid: Node3D
var _light: OmniLight3D
var _beacon: MeshInstance3D
var _glow_mat: StandardMaterial3D
var _t := 0.0


func _ready() -> void:
	add_to_group(&"deep_interactive")
	add_to_group(&"deep_cache")
	monitorable = true
	monitoring = false
	_opened = Inventory.caches_opened.has(cache_id)
	_build()
	var shape := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.3
	shape.shape = sph
	shape.position = Vector3(0, 0.45, 0)
	add_child(shape)
	Inventory.changed.connect(_refresh_beacon)
	if _opened:
		_lid.rotation.x = -1.85
		_set_opened_look()
	_refresh_beacon()


func _build() -> void:
	var hull := StandardMaterial3D.new()
	hull.albedo_color = Color(0.20, 0.30, 0.34)
	hull.metallic = 0.7
	hull.roughness = 0.42
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.albedo_color = Color(0.2, 0.9, 0.9)
	_glow_mat.emission_enabled = true
	_glow_mat.emission = Color(0.25, 0.95, 0.90)
	_glow_mat.emission_energy_multiplier = 1.6
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.3, 0.55, 0.85)
	body.mesh = bm
	body.material_override = hull
	body.position = Vector3(0, 0.275, 0)
	add_child(body)
	var band := MeshInstance3D.new()
	var bandm := BoxMesh.new()
	bandm.size = Vector3(1.34, 0.08, 0.89)
	band.mesh = bandm
	band.material_override = _glow_mat
	band.position = Vector3(0, 0.50, 0)
	add_child(band)
	_lid = Node3D.new()
	_lid.position = Vector3(0, 0.55, -0.42)
	add_child(_lid)
	var lid_mesh := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(1.3, 0.16, 0.85)
	lid_mesh.mesh = lm
	lid_mesh.material_override = hull
	lid_mesh.position = Vector3(0, 0.08, 0.42)
	_lid.add_child(lid_mesh)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.4, 0.95, 0.9)
	_light.light_energy = 1.3
	_light.omni_range = 7.0
	_light.shadow_enabled = false
	_light.position = Vector3(0, 1.0, 0)
	add_child(_light)
	_beacon = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.05
	cyl.bottom_radius = 0.14
	cyl.height = 30.0
	cyl.radial_segments = 8
	cyl.cap_top = false
	cyl.cap_bottom = false
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bmat.albedo_color = Color(0.3, 0.95, 0.9, 0.28)
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cyl.material = bmat
	_beacon.mesh = cyl
	_beacon.position = Vector3(0, 15.0, 0)
	_beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beacon)


func _refresh_beacon() -> void:
	if _beacon != null:
		_beacon.visible = Inventory.has_sonar() and not _opened


func _set_opened_look() -> void:
	_glow_mat.emission_energy_multiplier = 0.25
	_light.light_energy = 0.35
	_refresh_beacon()


func _process(delta: float) -> void:
	if _opened:
		return
	_t += delta
	_glow_mat.emission_energy_multiplier = 1.3 + sin(_t * 2.4) * 0.5


func interact_label() -> String:
	return "Cache EDEN — vazio" if _opened else "E — Abrir cache de suprimentos EDEN"


func on_interact(_player: DeepPlayer) -> void:
	if _opened:
		return
	_opened = true
	Inventory.register_cache(cache_id)
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_lid, "rotation:x", -1.85, 0.7)
	_set_opened_look()
	var loot: Dictionary = LOOT.get(biome, LOOT[Biome.Id.RECIFE])
	for id: StringName in loot:
		Inventory.add(id, int(loot[id]))
