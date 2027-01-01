class_name MapBuilder
## Convierte un MapLayout en nodos: un MultiMesh por material (pocas llamadas de dibujo).

static func material(key: String) -> Material:
	match key:
		"adobe": return Look.surface(Color(0.80, 0.64, 0.46), 0.22, 0.95)
		"plaster": return Look.surface(Color(0.88, 0.84, 0.76), 0.18, 0.9)
		"roof": return Look.surface(Color(0.52, 0.42, 0.33), 0.3, 0.95)
		"sandbag": return Look.surface(Color(0.66, 0.57, 0.40), 0.9, 1.0, 0.0, 1.4)
		"wood": return Look.surface(Color(0.45, 0.32, 0.20), 0.5, 0.9)
		"metal": return Look.surface(Color(0.50, 0.55, 0.58), 0.25, 0.5, 0.5)
		"brick": return Look.surface(Color(0.55, 0.30, 0.23), 0.5, 0.92)
		"concrete": return Look.surface(Color(0.62, 0.62, 0.60), 0.3, 0.95)
		"crane": return Look.surface(Color(0.85, 0.55, 0.12), 0.3, 0.55, 0.3)
		"hull": return Look.surface(Color(0.42, 0.13, 0.11), 0.15, 0.6, 0.3)
		"cont_r": return Look.surface(Color(0.68, 0.22, 0.16), 0.25, 0.6, 0.3)
		"cont_b": return Look.surface(Color(0.16, 0.34, 0.56), 0.25, 0.6, 0.3)
		"cont_g": return Look.surface(Color(0.20, 0.45, 0.33), 0.25, 0.6, 0.3)
		"cont_y": return Look.surface(Color(0.82, 0.62, 0.18), 0.25, 0.6, 0.3)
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
	var by_mat := {}
	for b in l.boxes:
		by_mat.get_or_add(b.m, []).append(b)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = b.s
		cs.shape = sh
		cs.position = b.c
		body.add_child(cs)
	for m in by_mat:
		var xf := []
		for b in by_mat[m]:
			xf.append(Transform3D(Basis.from_scale(b.s), b.c))
		_multi(root, Look.box(Vector3.ONE), material(m), xf)
		if m.begins_with("cont_"):
			_ribs(root, by_mat[m], material(m))
	_props(root, body, l)
	return root

static func _multi(root: Node3D, mesh: Mesh, mat: Material, xf: Array) -> void:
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
	root.add_child(n)

static func _ribs(root: Node3D, boxes: Array, mat: Material) -> void:
	var xf := []
	for b in boxes:
		for i in 14:
			xf.append(Transform3D(Basis.from_scale(Vector3(0.22, b.s.y * 0.9, b.s.z + 0.07)), b.c + Vector3(-b.s.x / 2 + 0.55 + i * 0.84, 0, 0)))
	_multi(root, Look.box(Vector3.ONE), mat, xf)

static func _plane(root: Node3D, size: Vector2, p: Vector3, m: Material) -> void:
	var pm := PlaneMesh.new()
	pm.size = size
	Look.part(root, pm, m, p).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _ground(root: Node3D, l: Dictionary) -> void:
	_plane(root, Vector2(1800, 1800), Vector3.ZERO, Look.surface(l.ground, 0.06, 1.0, 0.0, 0.9))
	var s: Rect2 = l.strip
	var asphalt := Look.surface(Color(0.24, 0.24, 0.25), 0.2, 0.95, 0.0, 0.3)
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
		_plane(root, Vector2(700, 1800), Vector3(-96 - 350, 0.06, 0), Look.surface(Color(0.07, 0.17, 0.22), 0.05, 0.12, 0.3, 0.8))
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
		hills.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(w, rng.randf_range(35, 95), w)), Vector3(cos(a) * d, -2, sin(a) * d)))
	var cone := CylinderMesh.new()
	cone.top_radius = 0.12
	cone.bottom_radius = 1.0
	cone.height = 1.0
	cone.radial_segments = 9
	_multi(root, cone, Look.surface(Color(l.ground).darkened(0.3), 0.02, 1.0), hills)

static func _props(root: Node3D, body: StaticBody3D, l: Dictionary) -> void:
	var trunks := []
	var leaves := []
	var rocks := []
	var poles := []
	var lamps := []
	for p in l.props:
		var at: Vector3 = p.p
		match p.t:
			"palm":
				var h: float = 6.0 * p.s
				trunks.append(Transform3D(Basis.from_scale(Vector3(1, h, 1)), at + Vector3(0, h / 2, 0)))
				for i in 8:
					var b := Basis(Vector3.UP, TAU * i / 8.0) * Basis(Vector3.RIGHT, -0.45 - 0.25 * (i % 2)) * Basis.from_scale(Vector3(0.55, 0.05, 2.8 * p.s))
					leaves.append(Transform3D(b, at + Vector3(0, h, 0) + b.z.normalized() * 1.3 * p.s + Vector3(0, 0, 0)))
				_col(body, at + Vector3(0, h / 2, 0), Vector3(0.4, h, 0.4))
			"rock":
				rocks.append(Transform3D(Basis(Vector3.UP, at.x) * Basis.from_scale(Vector3(1.3, 0.9, 1.1) * p.s), at + Vector3(0, 0.3 * p.s, 0)))
				_col(body, at + Vector3(0, 0.5 * p.s, 0), Vector3(2.1, 1.3, 1.9) * p.s)
			"lamp":
				poles.append(Transform3D(Basis.from_scale(Vector3(0.14, 7, 0.14)), at + Vector3(0, 3.5, 0)))
				lamps.append(Transform3D(Basis.from_scale(Vector3(1.1, 0.14, 0.4)), at + Vector3(0.4, 7, 0)))
				_col(body, at + Vector3(0, 3.5, 0), Vector3(0.3, 7, 0.3))
	_multi(root, Look.cyl(0.14, 0.24, 1.0, 7), material("wood"), trunks)
	_multi(root, Look.box(Vector3.ONE), Look.mat(Color(0.25, 0.42, 0.18), 0.8), leaves)
	_multi(root, Look.ball(1.0, 8), Look.surface(Color(0.60, 0.50, 0.38), 0.25, 1.0, 0.0, 1.5), rocks)
	_multi(root, Look.box(Vector3.ONE), Look.mat(Color(0.2, 0.21, 0.23), 0.5, 0.5), poles)
	_multi(root, Look.box(Vector3.ONE), Look.mat(Color(1.0, 0.82, 0.5), 0.4, 0.0, 4.0), lamps)

static func _col(body: StaticBody3D, p: Vector3, s: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = s
	cs.shape = sh
	cs.position = p
	body.add_child(cs)

static func _environment(root: Node3D, l: Dictionary) -> void:
	var sky_m := ProceduralSkyMaterial.new()
	sky_m.sky_top_color = l.sky_top
	sky_m.sky_horizon_color = l.sky_hor
	sky_m.ground_horizon_color = l.sky_hor
	sky_m.ground_bottom_color = Color(l.ground).darkened(0.3)
	sky_m.sun_angle_max = 12.0
	var sky := Sky.new()
	sky.sky_material = sky_m
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.05
	e.fog_enabled = true
	e.fog_light_color = l.sky_hor
	e.fog_density = l.fog
	e.fog_sky_affect = 0.15
	e.glow_intensity = 0.5
	e.glow_bloom = 0.05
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
