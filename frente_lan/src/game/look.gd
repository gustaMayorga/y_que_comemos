class_name Look
## Materiales y piezas procedurales compartidas (sin archivos externos ni licencias).

static var _mats := {}
static var _meshes := {}

static func mat(c: Color, rough := 0.85, metal := 0.0, emit := 0.0) -> StandardMaterial3D:
	var k := "%s|%s|%s|%s" % [c.to_html(), rough, metal, emit]
	if not _mats.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		m.metallic = metal
		if c.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if emit > 0.0:
			m.emission_enabled = true
			m.emission = c
			m.emission_energy_multiplier = emit
		_mats[k] = m
	return _mats[k]

## Superficie con relieve y manchas, proyectada en coordenadas de mundo.
static func surface(c: Color, scale: float, rough: float, metal := 0.0, bump := 0.6) -> StandardMaterial3D:
	var k := "s%s|%s|%s" % [c.to_html(), scale, rough]
	if _mats.has(k):
		return _mats[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.albedo_texture = _noise(false)
	m.normal_enabled = true
	m.normal_texture = _noise(true)
	m.normal_scale = bump
	_mats[k] = m
	return m

static func _noise(normal: bool) -> NoiseTexture2D:
	var k := "noise%s" % normal
	if not _mats.has(k):
		var n := FastNoiseLite.new()
		n.seed = 4
		n.frequency = 0.018
		n.fractal_octaves = 5
		var t := NoiseTexture2D.new()
		t.width = 256
		t.height = 256
		t.seamless = true
		t.generate_mipmaps = true
		t.as_normal_map = normal
		t.bump_strength = 4.0
		t.noise = n
		if not normal:
			var g := Gradient.new()
			g.set_color(0, Color(0.80, 0.80, 0.80))
			g.set_color(1, Color(1.06, 1.05, 1.03))
			t.color_ramp = g
		_mats[k] = t
	return _mats[k]

static func box(s: Vector3) -> BoxMesh:
	if not _meshes.has(s):
		var b := BoxMesh.new()
		b.size = s
		_meshes[s] = b
	return _meshes[s]

static func cyl(top: float, bottom: float, h: float, sides := 12) -> CylinderMesh:
	var k := "c%s|%s|%s|%s" % [top, bottom, h, sides]
	if not _meshes.has(k):
		var c := CylinderMesh.new()
		c.top_radius = top
		c.bottom_radius = bottom
		c.height = h
		c.radial_segments = sides
		c.rings = 1
		_meshes[k] = c
	return _meshes[k]

static func ball(r: float, sides := 12) -> SphereMesh:
	var k := "b%s|%s" % [r, sides]
	if not _meshes.has(k):
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2
		s.radial_segments = sides
		s.rings = int(sides / 2.0)
		_meshes[k] = s
	return _meshes[k]

static func part(parent: Node3D, mesh: Mesh, m: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi

static func team_color(t: int) -> Color:
	return Color(0.20, 0.48, 0.85) if t == 0 else Color(0.90, 0.45, 0.12)

## Arma con silueta propia según tipo.
static func weapon(key: String) -> Node3D:
	var n := Node3D.new()
	var dark := mat(Color(0.09, 0.10, 0.11), 0.4, 0.7)
	var grip := mat(Color(0.24, 0.20, 0.14), 0.8)
	var spec: Array = {"rifle": [0.62, 0.30, true], "smg": [0.40, 0.18, true], "shotgun": [0.66, 0.36, false],
		"sniper": [0.80, 0.50, true], "pistol": [0.20, 0.06, false], "rocket": [0.0, 0.0, false]}.get(key, [0.5, 0.3, false])
	if key == "rocket":
		part(n, cyl(0.06, 0.06, 1.1), mat(Color(0.25, 0.30, 0.18)), Vector3(0, 0.03, -0.2), Vector3(90, 0, 0))
		part(n, cyl(0.0, 0.085, 0.25), mat(Color(0.35, 0.15, 0.1)), Vector3(0, 0.03, -0.85), Vector3(-90, 0, 0))
		part(n, box(Vector3(0.04, 0.14, 0.05)), dark, Vector3(0, -0.08, -0.1))
		return n
	part(n, box(Vector3(0.055, 0.085, spec[0])), dark, Vector3(0, 0, -spec[0] * 0.3))
	part(n, cyl(0.014, 0.014, spec[1]), dark, Vector3(0, 0.015, -spec[0] * 0.8 - spec[1] * 0.5), Vector3(90, 0, 0))
	part(n, box(Vector3(0.045, 0.13, 0.05)), grip, Vector3(0, -0.09, 0.02), Vector3(-15, 0, 0))
	if key != "pistol":
		part(n, box(Vector3(0.045, 0.10, 0.22)), grip, Vector3(0, -0.02, 0.19))
		part(n, box(Vector3(0.06, 0.06, 0.24)), grip, Vector3(0, -0.01, -spec[0] * 0.62))
	if spec[2]:
		part(n, box(Vector3(0.035, 0.19, 0.07)), dark, Vector3(0, -0.13, -0.14), Vector3(12, 0, 0))
	if key == "sniper":
		part(n, cyl(0.03, 0.03, 0.28), dark, Vector3(0, 0.085, -0.15), Vector3(90, 0, 0))
	else:
		part(n, box(Vector3(0.02, 0.03, 0.03)), dark, Vector3(0, 0.06, -spec[0] * 0.5))
	return n
