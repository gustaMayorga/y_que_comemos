class_name VehicleModel
## Construye la malla de cada vehículo con piezas simples.

static func build(v: Vehicle) -> void:
	var m := v.model
	var paint := Look.surface({"buggy": Color(0.50, 0.44, 0.30), "tank": Color(0.34, 0.37, 0.24), "heli": Color(0.24, 0.29, 0.24),
		"plane": Color(0.48, 0.52, 0.56), "drone": Color(0.16, 0.17, 0.19)}[v.type], 0.6, 0.55, 0.25, 0.25)
	var dark := Look.mat(Color(0.08, 0.08, 0.09), 0.6, 0.3)
	var glass := Look.mat(Color(0.10, 0.20, 0.26), 0.08, 0.6)
	var steel := Look.mat(Color(0.35, 0.36, 0.38), 0.35, 0.8)
	match v.type:
		"buggy":
			Look.part(m, Look.box(Vector3(1.6, 0.45, 3.4)), paint, Vector3(0, 0.65, 0))
			Look.part(m, Look.box(Vector3(1.5, 0.28, 1.0)), paint, Vector3(0, 0.95, -1.1), Vector3(-8, 0, 0))
			Look.part(m, Look.box(Vector3(1.4, 0.5, 0.06)), glass, Vector3(0, 1.25, -0.5), Vector3(25, 0, 0))
			for x in [-0.72, 0.72]:
				Look.part(m, Look.cyl(0.04, 0.04, 1.15), dark, Vector3(x, 1.35, 0.75))
				Look.part(m, Look.cyl(0.04, 0.04, 1.3), dark, Vector3(x, 1.6, 0.05), Vector3(70, 0, 0))
			Look.part(m, Look.box(Vector3(1.5, 0.06, 0.9)), dark, Vector3(0, 1.92, 0.5))
			for x in [-0.45, 0.45]:
				Look.part(m, Look.ball(0.11), Look.mat(Color(1, 0.95, 0.8), 0.2, 0.0, 1.5), Vector3(x, 0.85, -1.7))
			_wheels(v, [-0.92, 0.92], [-1.2, 1.2], 0.42, 0.34)
			_turret(v, Vector3(0, 2.0, 0.5), steel, 0.9, 0.035, Vector3(0.22, 0.2, 0.5))
		"tank":
			Look.part(m, Look.box(Vector3(2.1, 0.8, 5.2)), paint, Vector3(0, 0.95, 0))
			Look.part(m, Look.box(Vector3(3.1, 0.18, 5.4)), paint, Vector3(0, 1.3, 0))
			for x in [-1.25, 1.25]:
				Look.part(m, Look.box(Vector3(0.6, 0.85, 5.0)), dark, Vector3(x, 0.6, 0))
			_wheels(v, [-1.45, 1.45], [-1.9, -0.95, 0.0, 0.95, 1.9], 0.38, 0.2)
			_turret(v, Vector3(0, 1.75, 0.2), paint, 3.6, 0.1, Vector3(1.9, 0.7, 2.5))
		"heli":
			Look.part(m, Look.ball(1.0, 16), glass, Vector3(0, 1.35, -1.5)).scale = Vector3(0.95, 0.95, 1.3)
			Look.part(m, Look.box(Vector3(1.7, 1.5, 2.6)), paint, Vector3(0, 1.4, 0))
			Look.part(m, Look.cyl(0.18, 0.5, 4.0), paint, Vector3(0, 1.7, 3.1), Vector3(90, 0, 0))
			Look.part(m, Look.box(Vector3(0.12, 1.3, 0.8)), paint, Vector3(0, 2.3, 4.9), Vector3(-20, 0, 0))
			Look.part(m, Look.box(Vector3(2.2, 0.08, 0.5)), paint, Vector3(0, 1.8, 4.5))
			for x in [-0.95, 0.95]:
				Look.part(m, Look.cyl(0.05, 0.05, 3.2), dark, Vector3(x, 0.2, -0.1), Vector3(90, 0, 0))
				Look.part(m, Look.box(Vector3(0.06, 0.7, 0.06)), dark, Vector3(x * 0.85, 0.5, -0.8))
				Look.part(m, Look.box(Vector3(0.06, 0.7, 0.06)), dark, Vector3(x * 0.85, 0.5, 0.7))
				Look.part(m, Look.cyl(0.17, 0.17, 1.1), dark, Vector3(x * 1.35, 1.1, -0.2), Vector3(90, 0, 0))
			_rotor(v, Vector3(0, 2.5, 0), 4.0, dark, Vector3.ZERO)
			_rotor(v, Vector3(0.18, 2.5, 5.0), 0.8, dark, Vector3(0, 0, 90))
			_barrel_only(v, Vector3(0, 0.5, -2.3))
		"plane":
			Look.part(m, Look.cyl(0.55, 0.62, 3.8, 14), paint, Vector3(0, 1.3, -0.7), Vector3(90, 0, 0))
			Look.part(m, Look.cyl(0.55, 0.16, 2.8, 14), paint, Vector3(0, 1.35, 2.5), Vector3(-90, 0, 0))
			Look.part(m, Look.cyl(0.12, 0.55, 0.9, 14), steel, Vector3(0, 1.3, -3.0), Vector3(-90, 0, 0))
			Look.part(m, Look.box(Vector3(9.6, 0.12, 1.6)), paint, Vector3(0, 1.15, -0.9))
			Look.part(m, Look.box(Vector3(3.4, 0.09, 0.9)), paint, Vector3(0, 1.5, 3.4))
			Look.part(m, Look.box(Vector3(0.1, 1.3, 1.0)), paint, Vector3(0, 2.0, 3.4), Vector3(-15, 0, 0))
			Look.part(m, Look.ball(0.48, 14), glass, Vector3(0, 1.82, -0.5)).scale = Vector3(0.85, 0.85, 1.9)
			for x in [-1.5, 1.5]:
				Look.part(m, Look.box(Vector3(0.1, 0.9, 0.1)), dark, Vector3(x, 0.7, -0.9))
				Look.part(m, Look.cyl(0.28, 0.28, 0.18), dark, Vector3(x, 0.28, -0.9), Vector3(0, 0, 90))
				Look.part(m, Look.cyl(0.13, 0.13, 1.2), dark, Vector3(x * 1.6, 0.95, -0.9), Vector3(90, 0, 0))
			_rotor(v, Vector3(0, 1.3, -3.45), 1.3, dark, Vector3(90, 0, 0))
			_barrel_only(v, Vector3(0, 1.0, -3.8))
		"drone":
			Look.part(m, Look.box(Vector3(0.34, 0.14, 0.5)), paint, Vector3(0, 0.3, 0))
			Look.part(m, Look.ball(0.08), glass, Vector3(0, 0.22, -0.25))
			for x in [-0.36, 0.36]:
				for z in [-0.36, 0.36]:
					Look.part(m, Look.box(Vector3(0.05, 0.05, 0.5)), dark, Vector3(x * 0.5, 0.33, z * 0.5), Vector3(0, 45 if x * z > 0 else -45, 0))
					_rotor(v, Vector3(x, 0.42, z), 0.24, dark, Vector3.ZERO)
			Look.part(m, Look.ball(0.035), Look.mat(Color(1, 0.15, 0.1), 0.3, 0.0, 4.0), Vector3(0, 0.39, 0.22))
			_barrel_only(v, Vector3(0, 0.1, -0.5))

static func _wheels(v: Vehicle, xs: Array, zs: Array, r: float, w: float) -> void:
	for x in xs:
		for z in zs:
			var n := Node3D.new()
			n.position = Vector3(x, r, z)
			n.rotation_degrees.z = 90
			v.model.add_child(n)
			Look.part(n, Look.cyl(r, r, w, 14), Look.mat(Color(0.07, 0.07, 0.07), 0.95))
			Look.part(n, Look.cyl(r * 0.5, r * 0.5, w + 0.03, 6), Look.mat(Color(0.35, 0.36, 0.38), 0.35, 0.8))
			v.wheels.append(n)

static func _turret(v: Vehicle, p: Vector3, m: Material, length: float, r: float, s: Vector3) -> void:
	var t := Node3D.new()
	t.position = p
	v.add_child(t)
	Look.part(t, Look.box(s), m)
	var piv := Node3D.new()
	t.add_child(piv)
	Look.part(piv, Look.cyl(r, r, length), Look.mat(Color(0.12, 0.13, 0.12), 0.45, 0.6), Vector3(0, 0, -s.z / 2 - length / 2), Vector3(90, 0, 0))
	var b := Node3D.new()
	b.position = Vector3(0, 0, -s.z / 2 - length - 0.2)
	piv.add_child(b)
	v.turret = t
	v.barrel = b

static func _barrel_only(v: Vehicle, p: Vector3) -> void:
	var piv := Node3D.new()
	v.add_child(piv)
	var b := Node3D.new()
	b.position = p
	piv.add_child(b)
	v.barrel = b

static func _rotor(v: Vehicle, p: Vector3, r: float, m: Material, rot: Vector3) -> void:
	var hold := Node3D.new()
	hold.position = p
	hold.rotation_degrees = rot
	v.model.add_child(hold)
	var n := Node3D.new()
	hold.add_child(n)
	Look.part(n, Look.box(Vector3(r * 2, 0.03 + r * 0.01, maxf(0.05, r * 0.07))), m)
	Look.part(n, Look.box(Vector3(maxf(0.05, r * 0.07), 0.03 + r * 0.01, r * 2)), m)
	v.spinners.append(n)
