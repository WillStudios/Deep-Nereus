class_name EquipmentModels
extends RefCounted
## Modelos 3D procedurais: tanque de oxigênio (tier 1–3), lanterna estanque e peixe-bolsa.
## Todos orientados com a frente em -Z (equipamentos) ou +Z (peixe-bolsa, como as demais criaturas).


static func _mat(color: Color, metallic: float = 0.0, rough: float = 0.5, emit: Color = Color.BLACK, emit_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = rough
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_e
	return m


static func _mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


static func _cyl(r: float, h: float, seg := 20) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func _sph(r: float, sq := 1.0) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0 * sq
	s.radial_segments = 20
	s.rings = 10
	return s


## Tanque nas costas. tier 1 = um cilindro, 2 = dois, 3 = três com faixa luminosa.
static func tank(tier: int) -> Node3D:
	var root := Node3D.new()
	root.name = "TanqueOxigenio"
	var shell: Color = [Color(0.86, 0.70, 0.18), Color(0.20, 0.55, 0.70), Color(0.62, 0.10, 0.12)][clampi(tier - 1, 0, 2)]
	var paint := _mat(shell, 0.55, 0.32)
	var steel := _mat(Color(0.62, 0.65, 0.68), 0.9, 0.28)
	var dark := _mat(Color(0.07, 0.08, 0.09), 0.3, 0.6)
	var offsets: Array = [[0.0], [-0.085, 0.085], [-0.16, 0.0, 0.16]][clampi(tier - 1, 0, 2)]
	for x: float in offsets:
		var h := 0.52
		var rad := 0.075 if tier > 1 else 0.10
		_mesh(root, _cyl(rad, h), paint, Vector3(x, 0, 0))
		_mesh(root, _sph(rad, 0.55), paint, Vector3(x, h * 0.5, 0))
		_mesh(root, _sph(rad, 0.45), paint, Vector3(x, -h * 0.5, 0))
		_mesh(root, _cyl(0.022, 0.07, 10), steel, Vector3(x, h * 0.5 + rad * 0.55, 0))
		_mesh(root, _cyl(rad + 0.004, 0.025), dark, Vector3(x, 0.10, 0))
		_mesh(root, _cyl(rad + 0.004, 0.025), dark, Vector3(x, -0.12, 0))
		if tier == 3:
			_mesh(root, _cyl(rad + 0.003, 0.018), _mat(Color(0.2, 0.95, 0.9), 0.0, 0.3, Color(0.2, 0.95, 0.9), 2.2), Vector3(x, 0.0, 0.0))
	# Barramento, manômetro e válvula central
	var span := 0.34 if tier == 3 else (0.19 if tier == 2 else 0.0)
	_mesh(root, _cyl(0.028, maxf(span, 0.06) + 0.1, 12), steel, Vector3(0, 0.32, 0.0), Vector3(0, 0, PI * 0.5))
	var gauge := _mesh(root, _cyl(0.045, 0.02, 20), steel, Vector3(0.0, 0.40, 0.09), Vector3(PI * 0.5, 0, 0))
	_mesh(gauge, _cyl(0.037, 0.004, 20), _mat(Color(0.9, 0.95, 0.9), 0.0, 0.2, Color(0.4, 1.0, 0.6), 0.6), Vector3(0, 0.011, 0))
	# Cintas de nylon
	_mesh(root, BoxMesh.new(), dark, Vector3(0, 0.12, -0.002), Vector3.ZERO, Vector3(0.48 if tier == 3 else (0.34 if tier == 2 else 0.24), 0.05, 0.22))
	_mesh(root, BoxMesh.new(), dark, Vector3(0, -0.10, -0.002), Vector3.ZERO, Vector3(0.48 if tier == 3 else (0.34 if tier == 2 else 0.24), 0.05, 0.22))
	# Mangueira do regulador
	var hose := TorusMesh.new()
	hose.inner_radius = 0.012
	hose.outer_radius = 0.022
	_mesh(root, hose, dark, Vector3(0.12, 0.42, 0.06), Vector3(PI * 0.5, 0.0, 0.0), Vector3(2.4, 2.4, 2.4))
	return root


## Lanterna estanque de mergulho. A lente emissiva fica em meta "lens".
static func flashlight() -> Node3D:
	var root := Node3D.new()
	root.name = "Lanterna"
	var body := _mat(Color(0.10, 0.12, 0.14), 0.75, 0.35)
	var grip := _mat(Color(0.03, 0.03, 0.035), 0.1, 0.85)
	var accent := _mat(Color(0.95, 0.62, 0.10), 0.6, 0.4)
	var chrome := _mat(Color(0.75, 0.78, 0.8), 1.0, 0.15)
	var x := Vector3(PI * 0.5, 0, 0)
	_mesh(root, _cyl(0.034, 0.24, 24), body, Vector3(0, 0, 0.02), x)
	for i in 5:
		_mesh(root, _cyl(0.0355, 0.012, 24), grip, Vector3(0, 0, 0.09 - float(i) * 0.03), x)
	_mesh(root, _cyl(0.037, 0.016, 24), accent, Vector3(0, 0, 0.14), x)
	# Cabeça com refletor cônico e lente
	var head := CylinderMesh.new()
	head.top_radius = 0.062
	head.bottom_radius = 0.040
	head.height = 0.085
	head.radial_segments = 28
	_mesh(root, head, body, Vector3(0, 0, -0.14), x)
	_mesh(root, _cyl(0.064, 0.012, 28), chrome, Vector3(0, 0, -0.186), x)
	var refl := CylinderMesh.new()
	refl.top_radius = 0.052
	refl.bottom_radius = 0.015
	refl.height = 0.05
	_mesh(root, refl, chrome, Vector3(0, 0, -0.165), x)
	var lens_mat := _mat(Color(0.85, 0.95, 1.0, 1.0), 0.0, 0.05, Color(0.8, 0.95, 1.0), 0.0)
	lens_mat.emission_enabled = true
	_mesh(root, _cyl(0.050, 0.006, 28), lens_mat, Vector3(0, 0, -0.194), x)
	# Botão e argola de pulso
	_mesh(root, _sph(0.011), accent, Vector3(0, 0.036, 0.0))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.02
	ring.outer_radius = 0.028
	_mesh(root, ring, grip, Vector3(0, -0.04, 0.12), Vector3(0, PI * 0.5, 0))
	root.set_meta("lens", lens_mat)
	return root


## Peixe-bolsa: corpo globoso, barriga clara, olhos grandes, espinhos e cauda leque. Frente = +Z.
static func puffer() -> Node3D:
	var root := Node3D.new()
	root.name = "Modelo"
	var skin := _mat(Color(0.78, 0.62, 0.30), 0.0, 0.55)
	var belly := _mat(Color(0.96, 0.90, 0.74), 0.0, 0.6)
	var fin := _mat(Color(0.88, 0.50, 0.22), 0.0, 0.5)
	var spot := _mat(Color(0.25, 0.16, 0.08), 0.0, 0.7)
	_mesh(root, _sph(0.30), skin, Vector3.ZERO, Vector3.ZERO, Vector3(0.95, 0.92, 1.12))
	_mesh(root, _sph(0.27), belly, Vector3(0, -0.08, 0.02), Vector3.ZERO, Vector3(0.9, 0.7, 1.05))
	for sgn in [-1.0, 1.0]:
		var eye := _mesh(root, _sph(0.075), _mat(Color(0.97, 0.97, 0.95), 0.0, 0.15), Vector3(sgn * 0.20, 0.10, 0.22))
		_mesh(eye, _sph(0.045), _mat(Color(0.02, 0.02, 0.03), 0.0, 0.1), Vector3(sgn * 0.02, 0.0, 0.045))
		var pf := _mesh(root, _sph(0.09), fin, Vector3(sgn * 0.29, -0.04, 0.05), Vector3(0, 0, sgn * 0.5), Vector3(0.25, 0.85, 1.2))
		pf.name = "NadadeiraPeitoral%s" % ("D" if sgn > 0 else "E")
	_mesh(root, _sph(0.04), spot, Vector3(0, -0.04, 0.35))
	var tail := _mesh(root, _sph(0.16), fin, Vector3(0, 0.0, -0.40), Vector3.ZERO, Vector3(0.12, 0.95, 1.1))
	tail.name = "Cauda"
	var spike := CylinderMesh.new()
	spike.top_radius = 0.0
	spike.bottom_radius = 0.012
	spike.height = 0.07
	spike.radial_segments = 5
	spike.rings = 1
	for i in 22:
		var a := float(i) * 2.399963
		var yy := 1.0 - (float(i) + 0.5) / 22.0 * 1.6
		var rr := sqrt(maxf(1.0 - yy * yy, 0.0))
		var dir := Vector3(cos(a) * rr, yy * 0.8, sin(a) * rr * 1.1).normalized()
		var s := _mesh(root, spike, spot, dir * Vector3(0.29, 0.28, 0.33))
		s.look_at_from_position(s.position, s.position + dir, Vector3.UP)
		s.rotate_object_local(Vector3.RIGHT, -PI * 0.5)
	return root
