class_name Fx
extends Node3D
## Efectos y sonido. Todo sale de grupos reutilizables: no se crean nodos en pleno combate.

const SND := "res://assets/sound/"
const SOUND_OF := {"bomb": "empty", "saw": "", "hole": "pod", "sun": "sun", "chicken": "chicken"}
static var _tex := {}
static var _streams := {}
var cam: Camera3D
var rich := true ## luces y extras: lo apaga la calidad baja
var _voices: Array[AudioStreamPlayer3D] = []
var _vi := 0
var _pools := {}
var _flashes := []
var _fi := 0
var _holes: Array[MeshInstance3D] = []
var _hi := 0
var _tracers := []
var _tracer_i := 0
var _arcs := []
var _later := [] ## sonidos en camino: [tiempo, nombre, posición, volumen]
var _t := 0.0
var _count := 0

func _ready() -> void:
	for i in 24:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 16.0
		p.max_distance = 420.0
		p.attenuation_filter_cutoff_hz = 3500.0 # de lejos se pierden los agudos
		p.attenuation_filter_db = -30.0
		p.max_db = 4.0
		add_child(p)
		_voices.append(p)
	var dust := Gradient.new()
	dust.set_color(0, Color(1, 1, 1, 0.42))
	dust.set_color(1, Color(1, 1, 1, 0.0))
	_pools.dust = _make(12, 10, 0.9, 2.2, Vector2(0.14, 0.38), 4.0, dust, tex("puff"), false)
	_pools.chip = _make(10, 8, 0.5, 5.0, Vector2(0.012, 0.035), 1.0, dust, null, false, -12.0)
	_pools.spark = _make(8, 12, 0.35, 8.0, Vector2(0.012, 0.03), 0.3, _grad([Color(3, 2.2, 1.0), Color(2, 0.7, 0.1), Color(0.5, 0.1, 0, 0)]), null, true, -9.0)
	_pools.smoke = _make(8, 3, 0.8, 0.7, Vector2(0.10, 0.20), 3.5, _grad([Color(0.8, 0.8, 0.8, 0.28), Color(0.7, 0.7, 0.7, 0)]), tex("puff"), false)
	_pools.fire = _make(5, 26, 0.75, 7.0, Vector2(0.9, 2.2), 2.0, _grad([Color(4, 3, 1.6, 1), Color(2.6, 1.0, 0.2, 0.95), Color(0.35, 0.10, 0.04, 0.7), Color(0.05, 0.05, 0.05, 0)]), tex("puff"), false, 2.0)
	_pools.plume = _make(5, 20, 3.6, 3.2, Vector2(1.2, 2.6), 3.2, _grad([Color(0.10, 0.09, 0.08, 0), Color(0.10, 0.09, 0.08, 0.8), Color(0.22, 0.20, 0.18, 0.4), Color(0.3, 0.3, 0.3, 0)]), tex("puff"), false, 1.6)
	_pools.debris = _make(5, 30, 1.5, 15.0, Vector2(0.04, 0.16), 1.0, _grad([Color(0.15, 0.13, 0.1), Color(0.1, 0.09, 0.08, 1), Color(0.1, 0.1, 0.1, 0)]), null, false, -14.0)
	_pools.glow = _make(6, 18, 0.5, 7.0, Vector2(0.3, 0.8), 0.6, _grad([Color(3, 3, 3, 1), Color(1, 1, 1, 0)]), tex("puff"), true)
	_pools.frost = _make(8, 8, 0.45, 20.0, Vector2(0.15, 0.3), 4.0, _grad([Color(0.8, 0.95, 1.0, 0.6), Color(0.8, 0.95, 1.0, 0)]), tex("puff"), false)
	for p in _pools.frost.slice(0, -1):
		p.spread = 9.0
	_pools.case = _make(8, 1, 1.1, 2.6, Vector2(1, 1), 1.0, null, null, false, -9.8)
	for p in _pools.case.slice(0, -1):
		p.mesh = Look.cyl(0.0042, 0.0048, 0.030, 8)
		p.material_override = Look.mat(Color(0.75, 0.53, 0.2), 0.3, 0.9)
		p.spread = 12.0
		p.angular_velocity_min = 300.0
		p.angular_velocity_max = 900.0
	for i in 8:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(1, 1)
		q.mesh = qm
		q.material_override = _sprite(tex("flash"), true)
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.visible = false
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.72, 0.38)
		l.omni_range = 9.0
		q.add_child(l)
		add_child(q)
		_flashes.append({"n": q, "l": l, "t": 0.0})
	var hm := StandardMaterial3D.new()
	hm.albedo_texture = tex("hole")
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hm.roughness = 1.0
	for i in 70:
		var h := MeshInstance3D.new()
		var m := QuadMesh.new()
		h.mesh = m
		h.material_override = hm
		h.visible = false
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		h.visibility_range_end = 45.0
		add_child(h)
		_holes.append(h)
	for i in 24:
		var n := Look.part(self, Look.box(Vector3.ONE), Look.mat(Color(1.0, 0.70, 0.35), 0.5, 0.0, 6.0))
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visible = false
		_tracers.append({"n": n, "p": Vector3.ZERO, "d": Vector3.FORWARD, "left": 0.0, "v": 0.0})
	for i in 10:
		var im := MeshInstance3D.new()
		im.mesh = ImmediateMesh.new()
		im.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(im)
		_arcs.append({"n": im, "t": 0.0})

static func _grad(cs: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(range(cs.size()).map(func(i): return float(i) / (cs.size() - 1)))
	g.colors = PackedColorArray(cs)
	return g

static func _sprite(t: Texture2D, add: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if t:
		m.albedo_texture = t
	return m

func _make(n: int, amount: int, life: float, vel: float, size: Vector2, grow: float, g: Gradient, t: Texture2D, add: bool, grav := 0.4) -> Array:
	var out := []
	for i in n:
		var p := CPUParticles3D.new()
		p.emitting = false
		p.one_shot = true
		p.explosiveness = 0.95
		p.amount = amount
		p.lifetime = life
		p.local_coords = false
		p.initial_velocity_min = vel * 0.25
		p.initial_velocity_max = vel
		p.gravity = Vector3(0, grav, 0)
		p.spread = 60.0
		p.set_meta("size", size)
		p.scale_amount_min = size.x
		p.scale_amount_max = size.y
		p.damping_min = vel * 0.4 if grav > 0 else 0.0
		p.damping_max = vel * 0.9 if grav > 0 else 0.0
		if grow != 1.0:
			var c := Curve.new()
			c.max_value = maxf(1.0, grow)
			c.add_point(Vector2(0, 1.0 / 1.0 if grow < 1 else 1.0))
			c.add_point(Vector2(1, grow))
			p.scale_amount_curve = c
		if g:
			p.color_ramp = g
		p.angle_min = 0.0
		p.angle_max = 360.0
		p.mesh = QuadMesh.new()
		var m := _sprite(t, add)
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		p.material_override = m
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		out.append(p)
	out.append(0) # próximo a usar
	return out

func emit(pool: String, at: Vector3, dir := Vector3.UP, tint := Color.WHITE, size := 1.0) -> void:
	var a: Array = _pools[pool]
	var i: int = a[-1]
	a[-1] = (i + 1) % (a.size() - 1)
	var p: CPUParticles3D = a[i]
	p.position = at
	p.direction = dir
	p.color = tint
	var base: Vector2 = p.get_meta("size")
	p.scale_amount_min = base.x * size
	p.scale_amount_max = base.y * size
	p.restart()

## Texturas generadas: humo, fogonazo e impacto.
static func tex(k: String) -> Texture2D:
	if _tex.has(k):
		return _tex[k]
	var n := 128
	var img := Image.create(n, n, true, Image.FORMAT_RGBA8)
	var ns := FastNoiseLite.new()
	ns.seed = 11
	ns.frequency = 0.03
	ns.fractal_octaves = 4
	for y in n:
		for x in n:
			var d := Vector2(x - n / 2.0 + 0.5, y - n / 2.0 + 0.5) / (n / 2.0)
			var r := d.length()
			var f := ns.get_noise_2d(x, y)
			var c := Color.WHITE
			match k:
				"puff":
					var a := clampf((1.0 - r) * 1.7 + f * 0.9 * (0.3 + r), 0, 1) * smoothstep(1.0, 0.72, r)
					var lum := clampf(0.86 - d.y * 0.16 + f * 0.35, 0, 1)
					c = Color(lum, lum, lum, a)
				"flash":
					var ang := d.angle()
					var rays := pow(absf(cos(ang * 2.5 + 0.4)), 7.0) * 0.75 + pow(absf(cos(ang * 4.0 + 1.0)), 14.0) * 0.35
					var v := clampf(1.25 - r * 4.2, 0, 1) + clampf((rays - r) * 1.6, 0, 1) * clampf(1.0 - r, 0, 1)
					v *= 0.85 + f * 0.5
					c = Color(1.0, 0.55 + 0.45 * v, 0.2 + 0.8 * v * v, clampf(v, 0, 1))
				"hole":
					var rr := r + f * 0.28
					var core := smoothstep(0.24, 0.13, rr)
					var ring := smoothstep(0.85, 0.28, rr) * 0.55
					c = Color(0.02, 0.02, 0.02).lerp(Color(0.55, 0.52, 0.48), smoothstep(0.17, 0.42, rr) * 0.8)
					c.a = maxf(core, ring)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	_tex[k] = ImageTexture.create_from_image(img)
	return _tex[k]

static func stream(k: String) -> AudioStream:
	if not _streams.has(k):
		_streams[k] = load(SND + k + ".wav")
	return _streams[k]

# --- Sonido ------------------------------------------------------------------

## El sonido viaja a 343 m/s: lo lejano se ve antes de oírse.
func sound(k: String, p: Vector3, db := 0.0, now := false) -> void:
	if k == "" or cam == null:
		return
	var d := cam.global_position.distance_to(p)
	if d > 420.0:
		return
	if now or d < 8.0:
		_play(k, p, db)
	elif _later.size() < 60:
		_later.append([_t + Ballistics.sound_delay(d), k, p, db])

func _play(k: String, p: Vector3, db: float) -> void:
	var a := _voices[_vi]
	_vi = (_vi + 1) % _voices.size()
	a.stream = stream(k)
	a.position = p
	a.volume_db = db
	a.pitch_scale = randf_range(0.96, 1.04)
	a.play()

# --- Disparos ------------------------------------------------------------------

func shot(k: String, from: Vector3, to: Vector3, own: bool) -> void:
	var w: Dictionary = Catalog.WEAPONS[k]
	_count += 1
	sound(SOUND_OF.get(k, k), from, -3.0 if own else 1.0)
	var near := cam != null and cam.global_position.distance_to(from) < 60.0
	var dir := (to - from).normalized() if to != from else Vector3.UP
	match w.kind:
		"melee":
			return
		"arc":
			arc(from, to, w.color, 0.09)
			return
		"spray":
			emit("frost", from, dir)
			return
	if not w.has("color"):
		_flash(from, Color(1, 0.75, 0.42), {"pistol": 0.22, "smg": 0.26, "sniper": 0.6, "shotgun": 0.55, "thunder": 0.9, "cannon": 2.6, "mg": 0.6, "lmg": 0.42}.get(k, 0.36))
		if near:
			emit("smoke", from + dir * 0.1, dir, Color(0.75, 0.75, 0.75, 1), 3.0 if k == "cannon" else 1.0)
	else:
		_flash(from, w.color, 0.35)
	if w.kind != "ray" or to == from:
		return
	if k == "rail":
		arc(from, to, w.color, 0.35, 0.0)
	elif k in ["mg"] or _count % 3 == 0 or own and _count % 2 == 0: # una trazadora cada tanto, como en la realidad
		tracer(from, to, w.v0)
	# bala supersónica que pasa cerca: se oye el chasquido antes que el disparo
	if not own and cam and w.v0 > Ballistics.SOUND:
		var q := Ballistics.passes_near(from, to, cam.global_position)
		if q.distance_to(cam.global_position) < 5.0 and q.distance_to(from) > 12.0:
			sound("crack", q, 0.0, true)

func _flash(p: Vector3, c: Color, size: float) -> void:
	var f: Dictionary = _flashes[_fi]
	_fi = (_fi + 1) % _flashes.size()
	f.t = 0.045
	f.n.visible = true
	f.n.position = p
	f.n.scale = Vector3.ONE * size * randf_range(0.8, 1.25)
	f.l.visible = rich
	f.l.light_color = c
	f.l.light_energy = 1.5 + size * 3.0

func casing(p: Vector3, right: Vector3) -> void:
	emit("case", p, (right + Vector3.UP * 0.9).normalized())

func tracer(from: Vector3, to: Vector3, v: float) -> void:
	var t: Dictionary = _tracers[_tracer_i]
	_tracer_i = (_tracer_i + 1) % _tracers.size()
	t.left = from.distance_to(to)
	if t.left < 6.0:
		t.left = 0.0
		return
	t.p = from
	t.d = (to - from).normalized()
	t.v = v * 0.55 # algo más lenta que la bala: si no, no se llega a ver

func arc(from: Vector3, to: Vector3, c: Color, life := 0.1, jag := 1.0) -> void:
	var a: Dictionary = _arcs[0]
	for x in _arcs:
		if x.t < a.t:
			a = x
	a.t = life
	a.n.visible = true
	a.n.material_override = Look.mat(c, 0.5, 0.0, 2.6)
	var im: ImmediateMesh = a.n.mesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 1 if jag == 0.0 else clampi(int(from.distance_to(to) * 1.2), 3, 18)
	if jag == 0.0: # riel: espiral alrededor del haz
		var ax := (to - from).normalized()
		var u := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
		var w := ax.cross(u)
		var len := minf(from.distance_to(to), 60.0)
		var turns := int(len * 5.0)
		for i in turns:
			var p0 := from + ax * (i / 5.0) + (u * cos(i * 0.9) + w * sin(i * 0.9)) * 0.16
			var p1 := from + ax * ((i + 1) / 5.0) + (u * cos((i + 1) * 0.9) + w * sin((i + 1) * 0.9)) * 0.16
			var e := ax * 0.022
			for v in [p0 - e, p0 + e, p1 + e, p0 - e, p1 + e, p1 - e, p0 - e, p1 + e, p0 + e, p0 - e, p1 - e, p1 + e]:
				im.surface_set_normal(Vector3.UP)
				im.surface_add_vertex(v)
	var prev := from
	for i in n:
		var q := from.lerp(to, (i + 1.0) / n)
		if i < n - 1:
			q += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.28 * jag
		var d := (q - prev).normalized()
		var s1 := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized() * (0.022 if jag > 0.0 else 0.04)
		var s2 := d.cross(s1)
		for s in [s1, s2]:
			for v in [prev - s, prev + s, q + s, prev - s, q + s, q - s, prev - s, q + s, prev + s, prev - s, q - s, q + s]:
				im.surface_set_normal(Vector3.UP)
				im.surface_add_vertex(v)
		prev = q
	im.surface_end()

## surf: ground | wall | metal | wood | body
func impact(p: Vector3, n: Vector3, surf: String, tint := Color(0.72, 0.62, 0.48)) -> void:
	if cam and cam.global_position.distance_to(p) > 130.0:
		return
	match surf:
		"body":
			if cam == null or cam.global_position.distance_to(p) > 1.5: # no taparle la vista a quien recibe
				emit("dust", p, n, Color(0.16, 0.025, 0.02, 1.0), 0.4)
			sound("hit_body", p, -4.0)
			return
		"metal":
			emit("spark", p, n)
			sound("hit_metal", p, -6.0)
		_:
			emit("dust", p, n, tint, 1.3 if surf == "ground" else 0.9)
			emit("chip", p, n, tint.darkened(0.35))
			sound("hit_dirt", p, -6.0)
	var h := _holes[_hi]
	_hi = (_hi + 1) % _holes.size()
	h.visible = true
	h.position = p + n * 0.012
	h.basis = Basis.looking_at(-n, Vector3.UP if absf(n.y) < 0.95 else Vector3.RIGHT) * Basis(Vector3.BACK, randf() * TAU)
	h.scale = Vector3.ONE * (randf_range(0.10, 0.16) if surf != "ground" else 0.2)

func boom(p: Vector3, r: float, k := "") -> void:
	var w: Dictionary = Catalog.WEAPONS.get(k, {})
	var s := r / 6.0
	if w.has("color"):
		sound("boom" if r > 5.0 else "plasma", p, 3.0 if r > 5.0 else -6.0)
		emit("glow", p, Vector3.UP, w.color, maxf(0.35, s * 1.6))
		_flash(p, w.color, r * 0.8)
		return
	sound("boom", p, 8.0)
	_flash(p + Vector3.UP * 0.5, Color(1, 0.6, 0.25), r * 1.3)
	emit("fire", p + Vector3.UP * 0.4, Vector3.UP, Color.WHITE, s)
	emit("plume", p + Vector3.UP * 0.8, Vector3.UP, Color.WHITE, s)
	emit("debris", p, Vector3.UP, Color.WHITE, s)
	if rich:
		emit("spark", p, Vector3.UP, Color.WHITE, 2.5)
	if k == "chicken": # plumas
		emit("dust", p + Vector3.UP, Vector3.UP, Color(1, 1, 1), 3.0)

func _process(dt: float) -> void:
	_t += dt
	for i in range(_later.size() - 1, -1, -1):
		if _later[i][0] <= _t:
			_play(_later[i][1], _later[i][2], _later[i][3])
			_later.remove_at(i)
	var fade := minf(dt, 0.022) # un tirón no debe tragarse el fogonazo: al menos dos cuadros
	for f in _flashes:
		if f.t > 0.0:
			f.t -= fade
			if f.t <= 0.0:
				f.n.visible = false
	for a in _arcs:
		if a.t > 0.0:
			a.t -= fade
			if a.t <= 0.0:
				a.n.visible = false
	for t in _tracers:
		if t.left > 0.0:
			var step: float = minf(t.left, t.v * dt)
			t.p += t.d * step
			t.left -= step
			var n: MeshInstance3D = t.n
			n.visible = t.left > 0.0
			if n.visible:
				var l: float = minf(t.v * 0.014, 5.0)
				# grosor mínimo en pantalla para que se distinga de lejos
				var thick: float = clampf(cam.global_position.distance_to(t.p) * 0.0011, 0.010, 0.12)
				n.basis = Basis.looking_at(t.d, Vector3.UP if absf(t.d.y) < 0.98 else Vector3.RIGHT) * Basis.from_scale(Vector3(thick, thick, l))
				n.position = t.p
		elif t.n.visible:
			t.n.visible = false
