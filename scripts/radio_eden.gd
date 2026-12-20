class_name RadioEden
extends Area3D
## Transmissor recuperável com antena móvel e áudio posicional.

var station_id := 0
var _dish: Node3D
var _beacon: MeshInstance3D
var _glow: StandardMaterial3D
var _audio: AudioStreamPlayer3D
var _t := 0.0

const TITLES := ["SINAL 01 · CARGA NÁUFRAGA", "SINAL 02 · JARDIM DE CRISTAIS", "SINAL 03 · ESCUTA ABISSAL"]
const LOGS := [
	"O cargueiro EDEN perdeu energia durante o transporte da matriz. A tripulação seguiu o sinal azul até o jardim. O transmissor ainda guarda a rota.",
	"Os cristais amplificam os pulsos da matriz. Uma forma de vida colossal responde às frequências baixas. A estação de escuta está além da fronteira do abismo.",
	"A estação registrou a passagem do TITÃ. Seu canto acompanha a corrente profunda. Observe a criatura à distância e retorne à cápsula para arquivar a expedição."
]

func _ready() -> void:
	add_to_group(&"deep_interactive")
	add_to_group(&"deep_radio")
	collision_layer = 2
	monitoring = false
	var dark := _mat(Color(0.12, 0.22, 0.25))
	var orange := _mat(Color(0.80, 0.32, 0.12))
	_glow = _mat(Color(0.18, 0.87, 0.77))
	_glow.emission_enabled = true
	_glow.emission = Color(0.18, 0.87, 0.77)
	_glow.emission_energy_multiplier = 1.8
	var solid := StaticBody3D.new()
	add_child(solid)
	_box(solid, Vector3(1.45, 0.36, 1.45), Vector3(0, 0.18, 0), dark)
	_box(solid, Vector3(0.68, 1.25, 0.68), Vector3(0, 0.93, 0), orange)
	_box(solid, Vector3(0.18, 0.85, 0.18), Vector3(0, 1.86, 0), dark)
	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.45
	col.shape = sphere
	col.position.y = 1.2
	add_child(col)
	_dish = Node3D.new()
	_dish.position.y = 2.22
	add_child(_dish)
	var dish_mesh := CylinderMesh.new()
	dish_mesh.top_radius = 0.72
	dish_mesh.bottom_radius = 0.17
	dish_mesh.height = 0.26
	var dish := MeshInstance3D.new()
	dish.mesh = dish_mesh
	dish.material_override = orange
	dish.rotation.x = 0.65
	_dish.add_child(dish)
	var rim := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.65
	ring.outer_radius = 0.74
	rim.mesh = ring
	rim.material_override = _glow
	rim.rotation.x = 0.65
	rim.position = Vector3(0, 0.11, 0)
	_dish.add_child(rim)
	_beacon = MeshInstance3D.new()
	var bulb := SphereMesh.new()
	bulb.radius = 0.12
	bulb.height = 0.24
	_beacon.mesh = bulb
	_beacon.material_override = _glow
	_beacon.position = Vector3(0, 0.28, 0.18)
	_dish.add_child(_beacon)
	var light := OmniLight3D.new()
	light.position.y = 2.5
	light.light_color = Color(0.25, 0.83, 0.85)
	light.light_energy = 2.0
	light.omni_range = 12
	add_child(light)
	_audio = AudioStreamPlayer3D.new()
	_audio.stream = _ping()
	_audio.volume_db = -15
	_audio.max_distance = 24
	_audio.unit_size = 4
	add_child(_audio)

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.52
	m.metallic = 0.35
	return m

func _box(parent: StaticBody3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var b := BoxMesh.new()
	b.size = size
	var mesh := MeshInstance3D.new()
	mesh.mesh = b
	mesh.material_override = mat
	mesh.position = pos
	add_child(mesh)
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = pos
	parent.add_child(col)

func _process(delta: float) -> void:
	_t += delta
	if _dish != null:
		_dish.rotation.y = sin(_t * 0.38 + station_id) * 0.8
		_beacon.scale = Vector3.ONE * (0.85 + sin(_t * 2.7) * 0.15)

func interact_label() -> String:
	return "E — Ouvir transmissão EDEN %02d" % (station_id + 1)

func on_interact(_player: DeepPlayer) -> void:
	_audio.play()
	Inventory.open_lore(TITLES[station_id], LOGS[station_id])

func _ping() -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * 0.55)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / rate
		var env := sin(PI * t / 0.55) * exp(-t * 3.0)
		var sample := int(sin(TAU * (620.0 * t + 80.0 * t * t)) * env * 16000)
		data[i * 2] = sample & 255
		data[i * 2 + 1] = (sample >> 8) & 255
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav
