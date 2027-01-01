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

## Material fotográfico de assets/env. tiles = repeticiones por metro.
static func photo(name: String, tiles: float, tint := Color.WHITE, bump := 1.0, metal := 0.0, grime := 0.45, kind := "surface", puddles := 0.0) -> ShaderMaterial:
	var k := "p%s|%s|%s|%s" % [name, tiles, tint.to_html(), kind]
	if not _mats.has(k):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/%s.gdshader" % kind)
		m.set_shader_parameter("albedo_tex", load("res://assets/env/%s_d.jpg" % name))
		m.set_shader_parameter("normal_tex", load("res://assets/env/%s_n.jpg" % name))
		m.set_shader_parameter("orm_tex", load("res://assets/env/%s_o.jpg" % name))
		m.set_shader_parameter("macro_tex", _noise_raw())
		m.set_shader_parameter("tiles", tiles)
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("bump", bump)
		if kind == "ground":
			m.set_shader_parameter("puddles", puddles)
		else:
			m.set_shader_parameter("metal", metal)
			m.set_shader_parameter("grime", grime)
		_mats[k] = m
	return _mats[k]

## Camuflaje de tres tonos pegado a la pieza (no se corre al moverse).
static func camo(a: Color, b: Color, c: Color) -> StandardMaterial3D:
	var k := "camo" + a.to_html() + b.to_html()
	if not _mats.has(k):
		var t: NoiseTexture2D = _noise(false).duplicate()
		t.noise = t.noise.duplicate()
		t.noise.fractal_octaves = 3
		t.noise.frequency = 0.011
		var g := Gradient.new()
		g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
		g.offsets = PackedFloat32Array([0.0, 0.40, 0.62])
		g.colors = PackedColorArray([b, a, c])
		t.color_ramp = g
		var m := StandardMaterial3D.new()
		m.albedo_texture = t
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.28
		m.roughness = 0.72
		m.metallic_specular = 0.35
		m.normal_enabled = true
		m.normal_texture = _noise(true)
		m.normal_scale = 0.12
		_mats[k] = m
	return _mats[k]

static func _noise_raw() -> NoiseTexture2D:
	if not _mats.has("macro"):
		var t: NoiseTexture2D = _noise(false).duplicate()
		t.color_ramp = null
		t.noise = t.noise.duplicate()
		t.noise.seed = 9
		_mats["macro"] = t
	return _mats["macro"]

## Metal o polímero con desgaste: rugosidad irregular y rayas finas.
static func worn(c: Color, rough: float, metal: float) -> StandardMaterial3D:
	var k := "w%s|%s|%s" % [c.to_html(), rough, metal]
	if not _mats.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c * 1.25
		m.albedo_color.a = 1.0
		m.albedo_texture = _noise(false)
		m.roughness = rough * 1.1
		m.roughness_texture = _noise(false)
		m.metallic = metal
		m.normal_enabled = true
		m.normal_texture = _noise(true)
		m.normal_scale = 0.18
		_mats[k] = m
	return _mats[k]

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

static func loop(k: String) -> AudioStream:
	var w: AudioStreamWAV = Fx.stream(k)
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = int(w.get_length() * w.mix_rate)
	return w
