class_name MapBuilder
## Convierte un MapLayout en nodos: un MultiMesh por material (pocas llamadas de dibujo).

static func material(key: String) -> Material:
	match key:
		"adobe": return Look.photo("adobe", 0.33, Color(1.0, 0.93, 0.84))
		"plaster": return Look.photo("plaster", 0.4, Color(1.0, 0.97, 0.91))
		"roof": return Look.photo("concrete", 0.35, Color(0.86, 0.78, 0.68))
		"sandbag": return Look.photo("burlap", 1.0, Color(0.90, 0.88, 0.80), 1.0, 0.0, 0.35)
		"wood": return Look.photo("planks", 0.6)
		"shutter": return Look.photo("planks", 1.0, Color(0.62, 0.95, 0.98))
		"metal": return Look.photo("sheet", 0.5, Color(0.80, 0.86, 0.90), 1.0, 0.35, 0.7)
		"brick": return Look.photo("brick", 0.7)
		"concrete": return Look.photo("concrete", 0.4)
		"crane": return Look.photo("plate", 0.35, Color(0.74, 0.50, 0.16), 1.0, 0.2, 0.7)
		"hull": return Look.photo("plate", 0.12, Color(0.40, 0.15, 0.13), 1.0, 0.2, 0.8)
		"cont_r": return Look.photo("paint", 0.28, Color(0.52, 0.17, 0.12), 0.5, 0.15, 0.6)
		"cont_b": return Look.photo("paint", 0.28, Color(0.17, 0.30, 0.46), 0.5, 0.15, 0.6)
		"cont_g": return Look.photo("paint", 0.28, Color(0.24, 0.40, 0.30), 0.5, 0.15, 0.6)
		"cont_y": return Look.photo("paint", 0.28, Color(0.62, 0.46, 0.20), 0.5, 0.15, 0.6)
		"steel": return Look.worn(Color(0.20, 0.21, 0.22), 0.55, 0.5)
		"ac": return Look.photo("plate", 0.8, Color(0.95, 0.94, 0.88), 0.6, 0.1, 0.8)
		"barrel": return Look.photo("paint", 0.8, Color(0.24, 0.36, 0.30), 0.4, 0.2, 0.7)
		"glass": return Look.mat(Color(0.03, 0.05, 0.06), 0.06, 0.4)
		"rock": return Look.photo("rock", 0.45, Color(1.0, 0.92, 0.82), 1.3)
	return Look.mat(Color.MAGENTA)

static func build(l: Dictionary) -> Node3D:
	var root := Node3D.new()
	_environment(root, l)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	root.add_child(body)
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = WorldBoundaryShape3D.new()
	body.add_child(floor_shape)
	_ground(root, l)
	var surf := ["ground"] # por índice de forma: qué material se golpea
	var by_mat := {}
	for b in l.boxes:
		by_mat.get_or_add(b.m, []).append(b)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = b.s
		cs.shape = sh
		cs.position = b.c
		body.add_child(cs)
		surf.append("metal" if b.m.begins_with("cont_") or b.m in ["metal", "crane", "hull"] else ("wood" if b.m == "wood" else "wall"))
	root.set_meta("surf", surf)
	for b in l.deco:
		by_mat.get_or_add("~" + b.m, []).append(b)
	for m in by_mat:
		var xf := []
		for b in by_mat[m]:
			if m == "sandbag":
				_bags(root, b)
				xf.append(Transform3D(Basis.from_scale(b.s - Vector3(0.3, 0.1, 0.3)), b.c)) # núcleo
			elif m.begins_with("cont_"):
				xf.append(Transform3D(Basis.IDENTITY, b.c))
			else:
				xf.append(Transform3D(Basis.from_scale(b.s), b.c))
		_multi(root, _container(false) if m.begins_with("cont_") else Look.box(Vector3.ONE), material(m.trim_prefix("~")), xf)
		if m.begins_with("cont_"):
			_multi(root, _container(true), material("steel"), xf)
	_props(root, body, l)
	return root

## detail = solo adorno: no proyecta sombra y desaparece en la calidad más baja.
static func _multi(root: Node3D, mesh: Mesh, mat: Material, xf: Array, detail := false) -> void:
	if xf.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = mat
	if detail:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_to_group("detalle")
	root.add_child(n)

static func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.dot(out) < 0.0:
		n = -n
	for t in [[a, b, c], [a, c, d]]:
		if (t[1] - t[0]).cross(t[2] - t[0]).dot(n) > 0.0:
			t = [t[0], t[2], t[1]]
		for v in t:
			st.set_normal(n)
			st.add_vertex(v)

static func _cube(st: SurfaceTool, c: Vector3, s: Vector3) -> void:
	for ax in 3:
		for sg in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = sg
			var u := Vector3.ZERO
			u[(ax + 1) % 3] = s[(ax + 1) % 3] / 2.0
			var v := Vector3.ZERO
			v[(ax + 2) % 3] = s[(ax + 2) % 3] / 2.0
			var o := c + n * s[ax] / 2.0
			_face(st, o - u - v, o + u - v, o + u + v, o - u + v, n)

## Contenedor de 12 m: chapa corrugada, marco, esquineros y puertas. hardware = herrajes sin pintar.
static func _container(hardware: bool) -> Mesh:
	var key := "container%s" % hardware
	if Look._meshes.has(key):
		return Look._meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hx := 6.0
	var hy := 1.3
	var hz := 1.25
	if hardware:
		for x in [-1.0, 1.0]:
			for y in [-1.0, 1.0]:
				for z in [-1.0, 1.0]:
					_cube(st, Vector3(x * (hx - 0.08), y * (hy - 0.06), z * (hz - 0.08)), Vector3(0.2, 0.14, 0.2))
		for z in [-0.85, -0.3, 0.3, 0.85]: # barras de cierre
			_cube(st, Vector3(hx + 0.02, 0, z), Vector3(0.05, 2.35, 0.05))
			_cube(st, Vector3(hx + 0.04, -0.25, z + 0.1), Vector3(0.04, 0.05, 0.3))
	else:
		for z in [-1.0, 1.0]:
			var w := (hx * 2.0 - 0.3) / 36.0
			for i in 36: # onda trapezoidal de 5 cm
				var x0 := -hx + 0.15 + i * w
				var prof := [[0.0, 0.0], [0.34, 0.0], [0.5, 0.055], [0.84, 0.055], [1.0, 0.0]]
				for k in 4:
					var a := Vector3(x0 + prof[k][0] * w, 0, z * (hz - 0.02 - prof[k][1]))
					var b := Vector3(x0 + prof[k + 1][0] * w, 0, z * (hz - 0.02 - prof[k + 1][1]))
					var up := Vector3(0, hy - 0.1, 0)
					_face(st, a - up, b - up, b + up, a + up, Vector3(0, 0, z))
			for y in [-1.0, 1.0]:
				_cube(st, Vector3(0, y * (hy - 0.06), z * (hz - 0.05)), Vector3(hx * 2, 0.12, 0.1))
			for x in [-1.0, 1.0]:
				_cube(st, Vector3(x * (hx - 0.07), 0, z * (hz - 0.06)), Vector3(0.14, hy * 2, 0.12))
		_cube(st, Vector3(0, hy - 0.05, 0), Vector3(hx * 2 - 0.05, 0.06, hz * 2 - 0.1))
		for z in [-1.0, 1.0]:
			_cube(st, Vector3(hx - 0.05, 0, z * 0.59), Vector3(0.06, hy * 2 - 0.25, 1.14))
		_cube(st, Vector3(-hx + 0.05, 0, 0), Vector3(0.06, hy * 2 - 0.2, hz * 2 - 0.2))
	Look._meshes[key] = st.commit()
	return Look._meshes[key]

## Bolsas apiladas a soga, solo en el contorno; de lejos queda el núcleo con la misma tela.
static func _bags(root: Node3D, b: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(b.c.x * 100.0 + b.c.z * 7.0)
	var xf := []
	var rows := maxi(2, roundi(b.s.y / 0.23))
	var rh: float = b.s.y / rows
	for r in rows:
		var y: float = b.c.y - b.s.y / 2.0 + (r + 0.5) * rh
		for side in 4:
			var along_x := side < 2
			var run: float = (b.s.x if along_x else b.s.z - 0.5)
			var n := maxi(1, roundi(run / 0.62))
			var depth: float = ((b.s.z if along_x else b.s.x) / 2.0 - 0.17) * (1.0 if side % 2 == 0 else -1.0)
			for i in n:
				var t := (i + 0.5 + (0.22 if r % 2 == 0 else -0.22)) / n - 0.5
				var off := Vector3(t * run, 0, depth) if along_x else Vector3(depth, 0, t * run)
				var bs := Basis(Vector3.UP, rng.randf_range(-0.09, 0.09) + (0.0 if along_x else PI / 2)) * Basis(Vector3.RIGHT, rng.randf_range(-0.08, 0.08)) * Basis(Vector3.BACK, rng.randf_range(-0.04, 0.04))
				xf.append(Transform3D(bs * Basis.from_scale(Vector3(run / n * 0.54, rh * 0.60, 0.21)), Vector3(b.c.x, y, b.c.z) + off))
	_multi(root, _bag(), material("sandbag"), xf, true)
	(root.get_child(-1) as GeometryInstance3D).visibility_range_end = 60.0

static func _plane(root: Node3D, size: Vector2, p: Vector3, m: Material) -> void:
	var pm := PlaneMesh.new()
	pm.size = size
	Look.part(root, pm, m, p).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _ground(root: Node3D, l: Dictionary) -> void:
	_plane(root, Vector2(1800, 1800), Vector3.ZERO, Look.photo("dock", 0.22, Color(0.92, 0.95, 1.0), 1.0, 0.0, 0.0, "ground", 0.42) if l.water else Look.photo("sand", 0.3, Color(0.86, 0.84, 0.80), 1.0, 0.0, 0.0, "ground"))
	var s: Rect2 = l.strip
	var asphalt := Look.photo("asphalt", 0.25, Color(0.9, 0.9, 0.92), 1.0, 0.0, 0.0, "ground", 0.3 if l.water else 0.0)
	_plane(root, s.size, Vector3(s.get_center().x, 0.02, s.get_center().y), asphalt)
	var dashes := []
	for i in 20:
		dashes.append(Transform3D(Basis.from_scale(Vector3(0.5, 0.02, 6)), Vector3(s.get_center().x, 0.03, -118 + i * 12.4)))
	_multi(root, Look.box(Vector3.ONE), Look.mat(Color(0.9, 0.9, 0.85)), dashes)
	for z in [-112.0, 112.0]: # helipuertos
		Look.part(root, Look.cyl(5, 5, 0.04, 28), asphalt, Vector3(50, 0.02, z))
		Look.part(root, Look.box(Vector3(0.5, 0.05, 3)), Look.mat(Color.WHITE), Vector3(49, 0.03, z))
		Look.part(root, Look.box(Vector3(0.5, 0.05, 3)), Look.mat(Color.WHITE), Vector3(51, 0.03, z))
		Look.part(root, Look.box(Vector3(2, 0.05, 0.5)), Look.mat(Color.WHITE), Vector3(50, 0.03, z))
	if l.water:
		_plane(root, Vector2(700, 1800), Vector3(-96 - 350, 0.06, 0), _water())
		_multi(root, Look.box(Vector3.ONE), material("concrete"), [Transform3D(Basis.from_scale(Vector3(1.6, 0.5, 900)), Vector3(-95.5, 0.1, 0))])
	# cerros lejanos: cierran el horizonte
	var rng := RandomNumberGenerator.new()
	rng.seed = 55 + l.id
	var hills := []
	for i in 46:
		var a := TAU * i / 46.0
		if l.water and cos(a) < -0.35:
			continue
		var d := rng.randf_range(500, 620)
		var w := rng.randf_range(70, 130)
		hills.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(w * 1.25, rng.randf_range(35, 95), w)), Vector3(cos(a) * d, -2, sin(a) * d)))
	_multi(root, _mountain(), Look.photo("rock", 0.03, Color(0.50, 0.50, 0.52) if l.water else Color(0.95, 0.80, 0.62), 1.5, 0.0, 0.0), hills)

static func _water() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/water.gdshader")
	m.set_shader_parameter("normal_tex", Look._noise(true))
	return m

## Hoja de palmera: nervadura que cae y folíolos a los lados.
static func _frond() -> Mesh:
	if Look._meshes.has("frond"):
		return Look._meshes["frond"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 16
	for i in n:
		var t := (i + 0.6) / n
		var at := Vector3(0, 0.55 * t - 1.5 * t * t, t * 2.9)
		var l := 0.75 * sin(PI * pow(t, 0.65)) + 0.12
		for s in [-1.0, 1.0]:
			var tip := at + Vector3(s * l * 0.85, -0.28 * l, l * 0.55)
			for f in [1.0, -1.0]:
				var v := [at - Vector3(0, 0, 0.08), at + Vector3(0, 0, 0.09), tip]
				if f < 0.0:
					v.reverse()
				for q in v:
					st.set_normal(Vector3(s * 0.35, 0.9 * f, 0.1).normalized())
					st.add_vertex(q)
	Look._meshes["frond"] = st.commit()
	return Look._meshes["frond"]

## Piedra: esfera deformada con caras marcadas.
static func _stone() -> Mesh:
	if Look._meshes.has("stone"):
		return Look._meshes["stone"]
	var ns := FastNoiseLite.new()
	ns.seed = 3
	ns.frequency = 0.9
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var pt := func(i: int, j: int) -> Vector3:
		var v := Vector3.UP.rotated(Vector3.RIGHT, PI * i / 7.0).rotated(Vector3.UP, TAU * (j % 11) / 11.0)
		return v * (0.85 + 0.45 * ns.get_noise_3dv(v))
	for i in 7:
		for j in 11:
			for t in [[pt.call(i, j), pt.call(i + 1, j), pt.call(i + 1, j + 1)], [pt.call(i, j), pt.call(i + 1, j + 1), pt.call(i, j + 1)]]:
				var nn: Vector3 = (t[2] - t[0]).cross(t[1] - t[0])
				if nn.length() < 1e-6:
					continue
				if nn.dot(t[0]) < 0.0:
					t.reverse()
				for q in t:
					st.add_vertex(q)
	st.generate_normals()
	Look._meshes["stone"] = st.commit()
	return Look._meshes["stone"]

static func _smooth(key: String, rows: int, cols: int, f: Callable) -> Mesh:
	if not Look._meshes.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in rows + 1:
			for j in cols + 1:
				st.set_smooth_group(0)
				st.add_vertex(f.call(float(i) / rows, TAU * j / cols))
		for i in rows:
			for j in cols:
				var a := i * (cols + 1) + j
				var b := a + cols + 1
				for k in [a, a + 1, b, a + 1, b + 1, b]:
					st.add_index(k)
		st.generate_normals()
		Look._meshes[key] = st.commit()
	return Look._meshes[key]

## Bolsa llena: superelipse aplastada, con esquinas.
static func _bag() -> Mesh:
	return _smooth("bag", 4, 8, func(u: float, a: float) -> Vector3:
		var y := cos(PI * u)
		var r := pow(maxf(sin(PI * u), 0.0), 0.55)
		var c := Vector2(signf(cos(a)) * pow(absf(cos(a)), 0.45), signf(sin(a)) * pow(absf(sin(a)), 0.6))
		return Vector3(c.x * r, signf(y) * pow(absf(y), 0.7) * (1.0 - 0.25 * absf(c.x) * r), c.y * r))

## Cerro con quebradas.
static func _mountain() -> Mesh:
	var ns := FastNoiseLite.new()
	ns.seed = 21
	ns.frequency = 1.1
	ns.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	return _smooth("mountain", 14, 48, func(u: float, a: float) -> Vector3:
		var d := Vector3(cos(a), 0, sin(a)) * u
		var n := ns.get_noise_3dv(d + Vector3(5, 0, 2))
		var h := pow(1.0 - u, 1.25) * (0.85 + 0.55 * n) + 0.12 * n * (1.0 - u)
		return Vector3(d.x, h, d.z) * Vector3(1.15, 1.0, 1.0))

static func _props(root: Node3D, body: StaticBody3D, l: Dictionary) -> void:
	var x := {"trunk": [], "leaf": [], "rock": [], "pole": [], "lamp": [], "barrel": [], "rim": [], "crate": [], "slat": [], "pebble": [], "scrub": []}
	for p in l.props:
		var at: Vector3 = p.p
		match p.t:
			"palm":
				var h: float = 6.0 * p.s
				var lean := Vector3(sin(at.x * 3.0), 0, cos(at.z * 2.0)) * 0.10
				var top := at
				for i in 6: # tronco en tramos: curva suave
					var d := (Vector3.UP + lean * (i * 0.9)).normalized()
					var q := Basis(Quaternion(Vector3.UP, d)) * Basis.from_scale(Vector3(1.25 - i * 0.07, h / 6.0 * 1.04, 1.25 - i * 0.07))
					x.trunk.append(Transform3D(q, top + d * h / 12.0))
					top += d * h / 6.0
				for i in 15:
					var tier := i % 3
					x.leaf.append(Transform3D(Basis(Vector3.UP, TAU * i / 15.0 + at.x) * Basis(Vector3.RIGHT, -0.55 + tier * 0.42) * Basis.from_scale(Vector3.ONE * p.s * (1.0 - tier * 0.08)), top))
				_col(body, at + Vector3(0, h / 2, 0), Vector3(0.4, h, 0.4))
			"rock":
				x.rock.append(Transform3D(Basis(Vector3.UP, at.x) * Basis.from_scale(Vector3(1.35, 0.95, 1.2) * p.s), at + Vector3(0, 0.25 * p.s, 0)))
				_col(body, at + Vector3(0, 0.5 * p.s, 0), Vector3(2.1, 1.3, 1.9) * p.s)
			"lamp":
				x.pole.append(Transform3D(Basis.from_scale(Vector3(1, 7, 1)), at + Vector3(0, 3.5, 0)))
				x.pole.append(Transform3D(Basis(Vector3.BACK, PI / 2) * Basis.from_scale(Vector3(0.7, 1.2, 0.7)), at + Vector3(0.5, 7, 0)))
				x.lamp.append(Transform3D(Basis.from_scale(Vector3(0.7, 0.06, 0.25)), at + Vector3(0.9, 6.93, 0)))
				_col(body, at + Vector3(0, 3.5, 0), Vector3(0.3, 7, 0.3))
			"barrel":
				x.barrel.append(Transform3D(Basis(Vector3.UP, at.z), at + Vector3(0, 0.45, 0)))
				for y in [0.02, 0.3, 0.6, 0.88]:
					x.rim.append(Transform3D(Basis.IDENTITY, at + Vector3(0, y, 0)))
				_col(body, at + Vector3(0, 0.45, 0), Vector3(0.56, 0.9, 0.56))
			"crate":
				x.crate.append(Transform3D(Basis.from_scale(Vector3(0.94, 0.94, 0.94)), at + Vector3(0, 0.5, 0)))
				for a in [-0.45, 0.45]:
					for b in [-0.45, 0.45]:
						x.slat.append(Transform3D(Basis.from_scale(Vector3(0.1, 1.0, 0.1)), at + Vector3(a, 0.5, b)))
						x.slat.append(Transform3D(Basis.from_scale(Vector3(1.0, 0.1, 0.1)), at + Vector3(0, 0.5 + a, b)))
						x.slat.append(Transform3D(Basis.from_scale(Vector3(0.1, 0.1, 1.0)), at + Vector3(a, 0.5 + b, 0)))
				_col(body, at + Vector3(0, 0.5, 0), Vector3.ONE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 808
	var free: Rect2 = l.bounds
	for i in 420: # piedritas y matas secas: dan escala al suelo
		var p := Vector3(rng.randf_range(free.position.x, 85), 0, rng.randf_range(-128, 128))
		x.pebble.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(1.2, 0.7, 1.0) * rng.randf_range(0.03, 0.14)), p))
		if not l.water and i % 2 == 0:
			p = Vector3(rng.randf_range(-128, 85), 0, rng.randf_range(-128, 128))
			for k in 5:
				x.scrub.append(Transform3D(Basis(Vector3.UP, TAU * k / 5.0 + rng.randf()) * Basis(Vector3.RIGHT, -0.9 - rng.randf() * 0.4) * Basis.from_scale(Vector3(0.35, 0.3, 0.2) * rng.randf_range(0.7, 1.3)), p))
	_multi(root, Look.cyl(0.14, 0.16, 1.0, 9), Look.photo("bark", 1.0), x.trunk)
	_multi(root, _frond(), Look.mat(Color(0.20, 0.29, 0.09), 0.75), x.leaf)
	_multi(root, _stone(), material("rock"), x.rock)
	_multi(root, Look.cyl(0.05, 0.09, 1.0, 8), material("steel"), x.pole)
	_multi(root, Look.box(Vector3.ONE), Look.mat(Color(1.0, 0.82, 0.5), 0.4, 0.0, 5.0), x.lamp)
	_multi(root, Look.cyl(0.28, 0.28, 0.9, 16), material("barrel"), x.barrel)
	_multi(root, Look.cyl(0.295, 0.295, 0.035, 16), material("steel"), x.rim)
	_multi(root, Look.box(Vector3.ONE), Look.photo("planks", 1.3, Color(1.25, 1.1, 0.9)), x.crate)
	_multi(root, Look.box(Vector3.ONE), Look.photo("planks", 2.0, Color(1.5, 1.3, 1.05)), x.slat)
	_multi(root, _smooth("pebble", 3, 5, func(u: float, a: float) -> Vector3: return Vector3(cos(a) * sin(PI * u), cos(PI * u), sin(a) * sin(PI * u))), material("rock"), x.pebble, true)
	_multi(root, _frond(), Look.mat(Color(0.42, 0.34, 0.17), 0.95), x.scrub, true)

static func _col(body: StaticBody3D, p: Vector3, s: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = s
	cs.shape = sh
	cs.position = p
	body.add_child(cs)

static func _environment(root: Node3D, l: Dictionary) -> void:
	var sky_m := PanoramaSkyMaterial.new()
	sky_m.panorama = load("res://assets/env/%s.hdr" % l.sky)
	sky_m.energy_multiplier = l.sky_gain
	var sky := Sky.new()
	sky.sky_material = sky_m
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 1.25
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.05
	e.fog_enabled = true
	e.fog_light_color = l.fog_col
	e.fog_density = l.fog
	e.fog_sky_affect = 0.0
	e.glow_intensity = 0.5
	e.glow_bloom = 0.02
	e.adjustment_enabled = true
	e.adjustment_saturation = 0.86
	e.adjustment_contrast = 1.04
	var we := WorldEnvironment.new()
	we.environment = e
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = l.sun_rot
	sun.light_color = l.sun
	sun.light_energy = l.sun_energy
	sun.shadow_blur = 1.2
	root.add_child(sun)
	root.set_meta("env", e)
	root.set_meta("sun", sun)
