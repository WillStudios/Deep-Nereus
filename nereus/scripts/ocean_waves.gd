class_name OceanWaves
extends RefCounted
## Mesma matemática das 6 ondas Gerstner + domain warp de assets/agua/deep_agua.gdshader.
## Permite que a cápsula e o jogador flutuem e inclinem exatamente junto com as ondas.

const WAVES := [
	Vector4(0.92, 0.39, 0.14, 31.7),
	Vector4(-0.47, 0.88, 0.12, 19.3),
	Vector4(0.28, -0.96, 0.10, 12.7),
	Vector4(-0.85, -0.52, 0.08, 7.9),
	Vector4(0.66, 0.75, 0.06, 4.7),
	Vector4(-0.91, 0.41, 0.05, 2.9),
]

static var _wave_height := 0.85
static var _wave_speed := 0.58
static var _synced := false


static func sync_from_material(mat: ShaderMaterial) -> void:
	if mat == null:
		return
	var wh: Variant = mat.get_shader_parameter("wave_height")
	var ws: Variant = mat.get_shader_parameter("wave_speed")
	if wh != null:
		_wave_height = float(wh)
	if ws != null:
		_wave_speed = float(ws)
	_synced = true


static func _ensure_synced() -> void:
	if _synced:
		return
	_synced = true
	var mat := load("res://assets/agua/deep_agua_material.tres") as ShaderMaterial
	if mat != null:
		sync_from_material(mat)


static func now() -> float:
	return float(Time.get_ticks_msec()) * 0.001


static func height_at(x: float, z: float, t: float = -1.0) -> float:
	_ensure_synced()
	var time_s := now() if t < 0.0 else t
	var warp_x := sin(z * 0.055 + time_s * 0.18) * 2.2 + cos(x * 0.037 - time_s * 0.13) * 1.4
	var warp_z := cos(x * 0.061 + time_s * 0.16) * 2.2 + sin(z * 0.043 + time_s * 0.11) * 1.4
	var px := x + warp_x
	var pz := z + warp_z

	var y := 0.0
	for w: Vector4 in WAVES:
		var steep := w.z * _wave_height
		var k := TAU / w.w
		var c := sqrt(9.8 / k) * _wave_speed
		var d := Vector2(w.x, w.y).normalized()
		var f := k * (d.x * px + d.y * pz - c * time_s)
		var a := steep / k
		y += a * sin(f)
	return y


static func normal_at(x: float, z: float, t: float = -1.0, step: float = 0.9) -> Vector3:
	var time_s := now() if t < 0.0 else t
	var h_l := height_at(x - step, z, time_s)
	var h_r := height_at(x + step, z, time_s)
	var h_b := height_at(x, z - step, time_s)
	var h_f := height_at(x, z + step, time_s)
	return Vector3(h_l - h_r, 2.0 * step, h_b - h_f).normalized()
