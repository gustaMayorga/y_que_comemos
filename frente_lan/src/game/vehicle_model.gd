class_name VehicleModel
## Vehículos con silueta extruida (mismo sistema que las armas): una malla por tipo, en caché.

static var _mesh := {}

static func build(v: Vehicle) -> void:
	var dark := Look.mat(Color(0.05, 0.05, 0.055), 0.6, 0.3)
	if not _mesh.has(v.type):
		var g := GunModel.new()
		_shape(g, v.type)
		_mesh[v.type] = g.bake()
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh[v.type]
	v.model.add_child(mi)
	match v.type:
		"buggy":
			_wheels(v, [-0.86, 0.86], [-1.2, 1.2], 0.44, 0.32)
			_turret(v, Vector3(0, 2.02, 0.5), "buggy_gun", 0.9, 0.24)
		"tank":
			_wheels(v, [-1.32, 1.32], [-2.0, -1.2, -0.4, 0.4, 1.2, 2.0], 0.36, 0.5)
			_turret(v, Vector3(0, 1.42, 0.2), "tank_gun", 3.6, 1.25)
		"heli":
			_rotor(v, Vector3(0, 2.72, 0), 4.0, dark, Vector3.ZERO)
			_rotor(v, Vector3(0.2, 2.5, 5.0), 0.8, dark, Vector3(0, 0, 90))
			_barrel_only(v, Vector3(0, 0.5, -2.3))
		"plane":
			_rotor(v, Vector3(0, 1.3, -3.45), 1.3, dark, Vector3(90, 0, 0))
			_barrel_only(v, Vector3(0, 1.0, -3.8))
		"drone":
			for x in [-0.36, 0.36]:
				for z in [-0.36, 0.36]:
					_rotor(v, Vector3(x, 0.42, z), 0.24, dark, Vector3.ZERO)
			_barrel_only(v, Vector3(0, 0.1, -0.5))

static func _shape(g: GunModel, type: String) -> void:
	match type:
		"buggy":
			g.poly("camo_sand", [1.78, 0.55, 1.72, 0.92, 0.72, 1.08, 0.55, 1.02, -1.60, 1.02, -1.75, 0.95, -1.75, 0.55], 0.66, 0.06)
			for x in [-0.72, 0.72]: # guardabarros y estribos
				g.poly("camo_sand", [1.80, 0.86, 1.68, 1.02, 0.78, 1.08, 0.62, 0.90, 0.80, 0.98, 1.60, 0.93], 0.17, 0.02, x * 1.16)
				g.poly("camo_sand", [-0.62, 0.90, -0.78, 1.04, -1.70, 1.04, -1.80, 0.86, -1.62, 0.95, -0.80, 0.96], 0.17, 0.02, x * 1.16)
				g.bar("steel", -0.62, 0.62, 0.42, 0.50, 0.12, 0.02, x * 1.05)
				g.bar("camo_sand", -0.55, 0.50, 0.55, 1.00, 0.03, 0.01, x * 0.98)
				# jaula antivuelco
				g.poly("dark", [0.62, 1.05, 0.55, 1.05, 0.10, 1.90, 0.17, 1.92], 0.035, 0.01, x * 0.92)
				g.bar("dark", -1.02, 0.17, 1.88, 1.95, 0.035, 0.01, x * 0.92)
				g.poly("dark", [-0.98, 1.92, -1.05, 1.92, -1.25, 1.0, -1.18, 1.0], 0.035, 0.01, x * 0.92)
				g.tube("lamp", 1.72, 1.77, 0.80, 0.09, 0.09, x * 0.62)
				g.tube("dark", 1.66, 1.75, 0.80, 0.115, 0.115, x * 0.62)
				g.poly("dark", [0.10, 0.95, -0.40, 0.95, -0.55, 1.45, -0.45, 1.47, -0.32, 1.06, 0.10, 1.06], 0.22, 0.03, x * 0.5) # butacas
			g.poly("glass", [0.56, 1.10, 0.53, 1.10, 0.24, 1.68, 0.27, 1.68], 0.60, 0.004)
			g.bar("dark", -1.0, 0.12, 1.92, 1.97, 0.66, 0.01)
			for i in 6: # parrilla
				g.bar("dark", 1.74, 1.77, 0.62 + i * 0.05, 0.645 + i * 0.05, 0.28, 0.002)
			g.poly("steel", [1.80, 0.46, 1.92, 0.50, 1.92, 0.62, 1.80, 0.64], 0.70, 0.02)
			g.tube("steel", -1.95, -1.75, 0.95, 0.38, 0.38, 0.0, 0.2, 18) # auxilio
			g.tube("rubber", -1.97, -1.77, 0.95, 0.42, 0.42, 0.0, 0.26, 18)
			for x in [-0.45, 0.45]:
				g.bar("camo_green", -1.70, -1.15, 1.02, 1.28, 0.16, 0.03, x) # bidones
			g.tube("dark", -0.9, -0.89, 1.95, 0.0)
		"tank":
			g.poly("camo_green", [2.65, 0.92, 1.75, 1.42, -2.55, 1.42, -2.72, 1.10, -2.55, 0.55, 2.05, 0.48], 1.02, 0.05)
			for x in [-1.0, 1.0]:
				g.poly("camo_green", [2.60, 1.02, 2.35, 1.22, -2.60, 1.26, -2.72, 1.12, -2.72, 1.02], 0.42, 0.03, x * 1.32) # guardabarros
				for i in 6: # faldones
					g.bar("camo_green", -2.45 + i * 0.80, -1.68 + i * 0.80, 0.70, 1.06, 0.03, 0.015, x * 1.70)
				# oruga: lazo cerrado
				g.poly("rubber", [2.50, 0.62, 2.42, 0.86, 2.20, 0.95, -2.30, 0.95, -2.52, 0.82, -2.55, 0.55, -2.10, 0.02, 1.95, 0.02], 0.24, 0.02, x * 1.32)
				for i in 30:
					g.bar("steel", -2.05 + i * 0.135, -1.98 + i * 0.135, -0.005, 0.03, 0.27, 0.004, x * 1.32)
				g.tube("lamp", 2.20, 2.24, 1.28, 0.08, 0.08, x * 0.8)
				g.tube("steel", 1.95, 2.21, 1.28, 0.11, 0.11, x * 0.8)
				g.bar("camo_green", -2.3, -1.3, 1.26, 1.52, 0.30, 0.03, x * 1.35)
			for i in 9: # rejilla del motor
				g.bar("dark", -2.4 + i * 0.10, -2.34 + i * 0.10, 1.42, 1.45, 0.75, 0.004)
			for x in [-0.6, 0.6]:
				g.tube("steel", -2.90, -2.60, 1.05, 0.09, 0.09, x, 0.06)
			g.bar("camo_green", 1.05, 1.55, 1.42, 1.50, 0.28, 0.03, 0.45)
		"tank_gun":
			g.poly("camo_green", [1.25, 0.18, 1.18, 0.42, 0.55, 0.72, -1.05, 0.74, -1.70, 0.58, -1.75, 0.20, -0.9, 0.02, 0.9, 0.02], 0.82, 0.10)
			for x in [-1.0, 1.0]:
				g.poly("camo_green", [0.95, 0.14, 0.60, 0.58, -1.0, 0.62, -1.5, 0.45, -1.5, 0.16], 0.20, 0.06, x * 0.95)
				for i in 3:
					g.tube("steel", 0.28 + i * 0.13, 0.48 + i * 0.13, 0.66, 0.05, 0.05, x * 1.02)
			g.tube("camo_green", -0.45, 0.05, 0.84, 0.30, 0.30, 0.38, 0.0, 16)
			g.bar("glass", 0.02, 0.07, 0.78, 0.88, 0.16, 0.01, 0.38)
			g.bar("dark", 0.25, 0.60, 0.72, 0.92, 0.14, 0.02, -0.42)
			g.bar("glass", 0.58, 0.61, 0.76, 0.88, 0.10, 0.01, -0.42)
			g.tube("dark", -1.2, -1.19, 1.6, 0.0)
			g.bar("dark", -1.22, -1.20, 0.7, 2.3, 0.01, 0.002, 0.6) # antena
		"buggy_gun":
			g.tube("dark", -0.06, 0.06, -0.02, 0.16)
			g.poly("steel", [0.24, -0.06, 0.24, 0.08, -0.30, 0.10, -0.34, -0.05], 0.06, 0.01)
			g.bar("camo_green", -0.12, 0.12, -0.14, 0.06, 0.09, 0.01, -0.16)
			for x in [-1.0, 1.0]: # escudo
				g.poly("camo_sand", [0.20, -0.12, 0.16, 0.36, 0.13, 0.36, 0.17, -0.12], 0.17, 0.01, x * 0.27)
		"heli":
			g.poly("camo_green", [1.60, 0.66, 1.55, 1.15, 1.10, 1.70, 0.95, 2.18, 0.3, 2.40, -1.1, 2.36, -1.9, 2.05, -1.9, 1.40, -1.4, 0.72, -0.6, 0.60, 1.2, 0.58], 0.80, 0.16)
			g.poly("glass", [2.50, 1.10, 2.28, 1.55, 1.70, 2.02, 1.00, 2.16, 1.00, 1.28, 1.55, 1.02, 2.10, 0.92], 0.62, 0.20) # cabina
			g.poly("camo_green", [2.58, 0.98, 2.46, 1.18, 1.50, 1.20, 1.0, 1.32, 1.0, 0.62, 2.0, 0.66], 0.64, 0.14)
			for x in [-1.0, 1.0]:
				g.poly("camo_green", [2.28, 1.50, 2.22, 1.58, 1.62, 2.08, 1.0, 2.20, 1.0, 2.14, 1.60, 2.0], 0.03, 0.01, x * 0.62)
				g.poly("glass", [0.75, 1.30, 0.70, 1.95, -0.1, 1.98, -0.1, 1.30], 0.02, 0.005, x * 0.80)
				g.tube("dark", -1.75, 1.75, 0.20, 0.045, 0.045, x * 0.95) # patines
				g.poly("dark", [1.95, 0.42, 1.70, 0.16, 1.74, 0.24, 1.98, 0.46], 0.04, 0.008, x * 0.95)
				for f in [-0.8, 0.8]:
					g.bar("dark", f - 0.04, f + 0.04, 0.2, 0.75, 0.035, 0.008, x * 0.86)
				g.bar("steel", -0.15, 0.25, 1.02, 1.10, 0.35, 0.01, x * 1.05)
				g.tube("camo_green", -0.55, 0.60, 0.90, 0.17, 0.17, x * 1.28, 0.0, 16) # coheteras
				g.tube("dark", 0.60, 0.61, 0.90, 0.14, 0.14, x * 1.28)
				g.tube("steel", -1.75, -1.0, 2.20, 0.16, 0.20, x * 0.42, 0.12)
				g.bar("camo_green", -4.75, -4.25, 1.84, 1.90, 0.5, 0.01, x * 0.55)
			g.tube("camo_green", -5.0, -1.7, 1.86, 0.13, 0.36)
			g.poly("camo_green", [-4.55, 1.80, -5.05, 3.0, -5.40, 3.0, -5.15, 1.72], 0.05, 0.02)
			g.bar("steel", -0.12, 0.12, 2.3, 2.75, 0.10, 0.03)
			g.tube("dark", 1.5, 2.15, 0.52, 0.06, 0.05)
			g.bar("dark", 1.45, 1.75, 0.45, 0.66, 0.12, 0.03)
		"plane":
			g.poly("camo_grey", [2.60, 0.92, 2.60, 1.66, 1.6, 1.84, 0.1, 1.86, -1.2, 1.90, -3.9, 1.55, -3.9, 1.38, -1.5, 0.84, 0.6, 0.70, 2.0, 0.74], 0.46, 0.20)
			g.tube("camo_grey", 2.35, 3.15, 1.3, 0.56, 0.44, 0.0, 0.0, 20) # motor
			g.tube("steel", 3.15, 3.62, 1.3, 0.24, 0.03, 0.0, 0.0, 16)
			g.tube("dark", 3.14, 3.17, 1.3, 0.34)
			g.poly("glass", [1.10, 1.78, 0.72, 2.20, 0.0, 2.32, -0.8, 2.14, -1.2, 1.82], 0.30, 0.14)
			for f in [0.72, 0.0, -0.6]:
				g.bar("camo_grey", f - 0.02, f + 0.02, 1.8, 2.24, 0.31, 0.02)
			for x in [-1.0, 1.0]:
				_wing(g, "camo_grey", x, 0.4, 4.8, 1.75, 0.05, 1.15, 0.0, 1.10, 1.40, 0.15)
				_wing(g, "camo_grey", x, 0.1, 1.7, -2.95, -3.85, -3.25, -3.85, 1.50, 1.52, 0.08)
				for i in 3:
					g.tube("dark", 1.80 - i * 0.05, 2.20 - i * 0.1, 1.17 + i * 0.03, 0.022, 0.022, x * (1.7 + i * 0.25))
				g.tube("camo_green", 0.30, 1.50, 0.90, 0.12, 0.12, x * 2.4)
				g.tube("steel", 1.50, 1.75, 0.90, 0.12, 0.01, x * 2.4)
				g.bar("steel", 0.85, 0.97, 0.3, 1.1, 0.05, 0.01, x * 1.5)
				g.poly("rubber", [1.17, 0.18, 1.17, 0.38, 1.0, 0.56, 0.80, 0.56, 0.63, 0.38, 0.63, 0.18, 0.80, 0.0, 1.0, 0.0], 0.10, 0.03, x * 1.5)
				for i in 4: # escapes
					g.tube("dark", 2.25 - i * 0.16, 2.35 - i * 0.16, 1.45, 0.045, 0.045, x * 0.47)
			g.poly("camo_grey", [-2.75, 1.60, -3.45, 2.75, -3.85, 2.80, -3.95, 1.45], 0.05, 0.03)
			g.poly("rubber", [-3.52, 0.10, -3.52, 0.26, -3.66, 0.36, -3.78, 0.26, -3.78, 0.10, -3.66, 0.0], 0.05, 0.02)
			g.bar("steel", -3.70, -3.62, 0.2, 1.4, 0.03, 0.01)
		"drone":
			g.poly("camo_grey", [0.27, 0.27, 0.22, 0.36, -0.20, 0.38, -0.27, 0.31, -0.22, 0.24, 0.20, 0.23], 0.13, 0.03)
			g.bar("dark", -0.16, 0.10, 0.38, 0.43, 0.08, 0.015)
			g.tube("dark", 0.18, 0.28, 0.20, 0.06)
			g.tube("glass", 0.28, 0.285, 0.20, 0.045)
			for x in [-1.0, 1.0]:
				for f in [-1.0, 1.0]:
					var n := 6
					for i in n: # brazos en diagonal
						var t := (i + 0.5) / n
						g.bar("dark", f * 0.36 * t - 0.035, f * 0.36 * t + 0.035, 0.30, 0.34, 0.035, 0.005, x * 0.36 * t)
					g.bar("steel", f * 0.36 - 0.03, f * 0.36 + 0.03, 0.30, 0.41, 0.03, 0.01, x * 0.36)
				g.tube("dark", -0.25, 0.25, 0.03, 0.012, 0.012, x * 0.16, 0.0, 8)
				g.bar("dark", -0.01, 0.01, 0.03, 0.25, 0.01, 0.002, x * 0.15)
			g.bar("red_glow", -0.275, -0.26, 0.30, 0.34, 0.03, 0.002)

## Ala con planta trapezoidal: f0/f1 borde de ataque y fuga en la raíz, f2/f3 en la punta.
static func _wing(g: GunModel, m: String, side: float, x0: float, x1: float, f0: float, f1: float, f2: float, f3: float, y0: float, y1: float, th: float) -> void:
	var s := g._s(m)
	var r := [Vector3(side * x0, y0, -f0), Vector3(side * x0, y0, -f1), Vector3(side * x1, y1, -f3), Vector3(side * x1, y1, -f2)]
	var peak := [r[0].lerp(r[1], 0.3), r[3].lerp(r[2], 0.3)]
	for sg in [-1.0, 1.0]:
		var a: Vector3 = peak[0] + Vector3.UP * sg * th / 2
		var b: Vector3 = peak[1] + Vector3.UP * sg * th / 4
		g._quad(s, r[0], a, b, r[3], Vector3.UP * sg)
		g._quad(s, a, r[1], r[2], b, Vector3.UP * sg)

static func _wheels(v: Vehicle, xs: Array, zs: Array, r: float, w: float) -> void:
	for x in xs:
		for z in zs:
			var n := Node3D.new()
			n.position = Vector3(x, r, z)
			n.rotation_degrees.z = 90
			v.model.add_child(n)
			Look.part(n, Look.cyl(r, r, w, 20), Look.mat(Color(0.04, 0.04, 0.04), 0.95))
			Look.part(n, Look.cyl(r * 0.58, r * 0.58, w + 0.03, 8), GunModel.paint("camo_green"))
			v.wheels.append(n)

static func _turret(v: Vehicle, p: Vector3, shape: String, length: float, front: float) -> void:
	if not _mesh.has(shape):
		var g := GunModel.new()
		_shape(g, shape)
		_mesh[shape] = g.bake()
		var c := GunModel.new()
		if shape == "tank_gun":
			c.tube("camo_green", -0.15, 0.35, 0.0, 0.20, 0.16, 0.0, 0.0, 18)
			c.tube("camo_green", 0.3, length, 0.0, 0.085, 0.07, 0.0, 0.05, 18)
			c.tube("camo_green", length * 0.5, length * 0.5 + 0.45, 0.0, 0.115, 0.115, 0.0, 0.0, 18)
			c.tube("dark", length - 0.1, length + 0.12, 0.0, 0.10, 0.10, 0.0, 0.055, 18)
		else:
			c.tube("dark", 0.0, length, 0.0, 0.022, 0.02)
			c.tube("steel", 0.0, length * 0.55, 0.0, 0.04, 0.04)
			c.tube("dark", length - 0.02, length + 0.1, 0.0, 0.032, 0.032, 0.0, 0.016)
		_mesh[shape + "_b"] = c.bake()
	var t := Node3D.new()
	t.position = p
	v.add_child(t)
	var body := MeshInstance3D.new()
	body.mesh = _mesh[shape]
	t.add_child(body)
	var piv := Node3D.new()
	piv.position.y = 0.36 if shape == "tank_gun" else 0.03
	t.add_child(piv)
	var tube := MeshInstance3D.new()
	tube.mesh = _mesh[shape + "_b"]
	tube.position.z = -front
	piv.add_child(tube)
	var b := Node3D.new()
	b.position = Vector3(0, 0, -front - length - 0.2)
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
