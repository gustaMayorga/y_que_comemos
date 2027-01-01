class_name ShotModel
## Aspecto de lo que vuela: cohetes, plasma, esferas y gallinas. Mira a -Z.

static func build(k: String, w: Dictionary) -> Node3D:
	var n := Node3D.new()
	if k == "chicken":
		var c := _chicken()
		n.add_child(c)
		return n
	if w.has("color"):
		var r: float = {"plasma": 0.13, "sun": 0.75, "hole": 0.22}[k]
		Look.part(n, Look.ball(r, 20), Look.mat(Color(w.color).lightened(0.45), 0.3, 0.0, 5.0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		Look.part(n, Look.ball(r * 1.5, 20), Look.mat(Color(w.color, 0.28), 0.3, 0.0, 2.0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if k != "plasma": # una ráfaga de plasma serían demasiadas luces
			var l := OmniLight3D.new()
			l.light_color = w.color
			l.omni_range = 16.0 if k == "sun" else 6.0
			l.light_energy = 4.0 if k == "sun" else 1.5
			n.add_child(l)
		return n
	var s: float = {"cannon": 0.8, "pod": 0.9, "bomb": 2.2}.get(k, 1.0)
	var metal := Look.mat(Color(0.22, 0.25, 0.17), 0.5, 0.5)
	Look.part(n, Look.cyl(0.045 * s, 0.045 * s, 0.5 * s), metal, Vector3.ZERO, Vector3(-90, 0, 0))
	Look.part(n, Look.cyl(0.004, 0.045 * s, 0.18 * s), metal, Vector3(0, 0, -0.34 * s), Vector3(-90, 0, 0))
	if k == "bomb":
		return n
	Look.part(n, Look.ball(0.07 * s, 8), Look.mat(Color(1.0, 0.65, 0.25), 0.5, 0.0, 8.0), Vector3(0, 0, 0.3 * s))
	if k != "cannon":
		var p := CPUParticles3D.new() # estela
		p.amount = 36
		p.lifetime = 1.1
		p.local_coords = false
		p.gravity = Vector3(0, 0.4, 0)
		p.initial_velocity_max = 0.8
		p.scale_amount_min = 0.25
		p.scale_amount_max = 0.5
		p.color_ramp = Fx._grad([Color(2.0, 1.4, 0.8, 0.9), Color(0.7, 0.7, 0.7, 0.45), Color(0.8, 0.8, 0.8, 0)])
		p.mesh = QuadMesh.new()
		var m := Fx._sprite(Fx.tex("puff"), false)
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		p.material_override = m
		n.add_child(p)
	return n

static func singularity() -> Node3D:
	var n := Node3D.new()
	Look.part(n, Look.ball(0.8, 24), Look.mat(Color(0.0, 0.0, 0.0), 1.0))
	Look.part(n, Look.ball(1.05, 24), Look.mat(Color(0.5, 0.1, 1.0, 0.25), 0.3, 0.0, 3.0))
	for i in 3: # disco de acreción
		var t := TorusMesh.new()
		t.inner_radius = 1.2 + i * 0.45
		t.outer_radius = 1.32 + i * 0.5
		t.ring_segments = 6
		Look.part(n, t, Look.mat(Color(0.75, 0.35, 1.0, 0.6), 0.3, 0.0, 4.0 - i), Vector3.ZERO, Vector3(14 + i * 5, 0, 8))
	var l := OmniLight3D.new()
	l.light_color = Color(0.65, 0.3, 1.0)
	l.omni_range = 14.0
	l.light_energy = 4.0
	n.add_child(l)
	return n

static func _chicken() -> Node3D:
	var n := Node3D.new()
	var white := Look.mat(Color(0.92, 0.90, 0.85), 0.9)
	var red := Look.mat(Color(0.75, 0.06, 0.04), 0.6)
	var yellow := Look.mat(Color(0.95, 0.65, 0.1), 0.6)
	Look.part(n, Look.ball(0.17, 14), white).scale = Vector3(0.9, 0.95, 1.25)
	Look.part(n, Look.cyl(0.055, 0.09, 0.18), white, Vector3(0, 0.16, -0.15), Vector3(-20, 0, 0))
	Look.part(n, Look.ball(0.075, 12), white, Vector3(0, 0.27, -0.19))
	Look.part(n, Look.cyl(0.0, 0.026, 0.07), yellow, Vector3(0, 0.26, -0.28), Vector3(-90, 0, 0))
	Look.part(n, Look.box(Vector3(0.018, 0.06, 0.09)), red, Vector3(0, 0.345, -0.19))
	Look.part(n, Look.box(Vector3(0.02, 0.05, 0.02)), red, Vector3(0, 0.21, -0.255))
	Look.part(n, Look.box(Vector3(0.05, 0.16, 0.14)), white, Vector3(0, 0.12, 0.23), Vector3(-30, 0, 0))
	for x in [-1.0, 1.0]:
		Look.part(n, Look.ball(0.013, 6), Look.mat(Color(0.02, 0.02, 0.02), 0.2), Vector3(x * 0.062, 0.29, -0.215))
		Look.part(n, Look.ball(0.11, 10), white, Vector3(x * 0.15, 0.02, 0.04)).scale = Vector3(0.35, 0.8, 1.3)
		Look.part(n, Look.cyl(0.009, 0.009, 0.16), yellow, Vector3(x * 0.06, -0.21, 0))
	Look.part(n, Look.cyl(0.012, 0.012, 0.12), Look.mat(Color(1, 0.5, 0.1), 0.5, 0.0, 5.0), Vector3(0, 0.2, 0.1)) # mecha
	return n
