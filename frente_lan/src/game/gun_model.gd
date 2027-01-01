class_name GunModel
## Armas modeladas por código: siluetas extruidas con bisel, tubos y rieles.
## Coordenadas: f = adelante, y = arriba, origen en la empuñadura. Una malla por arma, en caché.

static var _cache := {}
var st := {}
var info := {"muzzle": Vector2(0.6, 0.055), "left": Vector2(0.32, 0.03), "sight": 0.12, "mag": Vector2(0.12, -0.1), "two": true}

const PAINT := {
	"steel": [Color(0.30, 0.31, 0.32), 0.38, 0.75], "dark": [Color(0.085, 0.088, 0.093), 0.46, 0.4], "poly": [Color(0.085, 0.087, 0.088), 0.68, 0.0],
	"tan": [Color(0.42, 0.34, 0.23), 0.75, 0.0], "green": [Color(0.17, 0.20, 0.12), 0.7, 0.1], "wood": [Color(0.20, 0.115, 0.06), 0.5, 0.0],
	"brass": [Color(0.72, 0.50, 0.20), 0.3, 0.95], "chrome": [Color(0.62, 0.64, 0.66), 0.18, 1.0], "red": [Color(0.36, 0.05, 0.035), 0.4, 0.2], "yellow": [Color(0.85, 0.6, 0.05), 0.45, 0.1],
	"blue_glow": [Color(0.10, 0.42, 1.0), 0.4, 0.0, 2.4], "green_glow": [Color(0.14, 0.9, 0.10), 0.4, 0.0, 2.0], "violet_glow": [Color(0.42, 0.10, 1.0), 0.4, 0.0, 2.2],
	"cyan_glow": [Color(0.12, 0.8, 1.0), 0.4, 0.0, 2.2], "red_glow": [Color(1.0, 0.08, 0.04), 0.4, 0.0, 6.0], "white": [Color(0.85, 0.84, 0.8), 0.8, 0.0], "ice": [Color(0.7, 0.9, 1.0), 0.15, 0.2, 0.6],
}

## Devuelve {mesh, info}
static func get_gun(key: String) -> Dictionary:
	if not _cache.has(key):
		var g := GunModel.new()
		if g.has_method("_" + key):
			g.call("_" + key)
		else:
			g._rifle()
		var mesh := g.bake()
		_cache[key] = {"mesh": mesh, "info": g.info}
	return _cache[key]

## Cierra lo construido en una sola malla con una superficie por material.
func bake() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for m in st:
		st[m].generate_tangents()
		st[m].commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, paint(m))
	return mesh

static func node(key: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = get_gun(key).mesh
	return mi

static func paint(m: String) -> Material:
	match m:
		"camo_sand": return Look.camo(Color(0.50, 0.41, 0.27), Color(0.36, 0.28, 0.18), Color(0.60, 0.52, 0.37))
		"camo_green": return Look.camo(Color(0.20, 0.23, 0.13), Color(0.10, 0.12, 0.08), Color(0.30, 0.27, 0.16))
		"camo_grey": return Look.camo(Color(0.36, 0.40, 0.44), Color(0.26, 0.30, 0.34), Color(0.42, 0.46, 0.50))
		"glass": return Look.mat(Color(0.03, 0.05, 0.06), 0.05, 0.5)
		"rubber": return Look.mat(Color(0.035, 0.035, 0.035), 0.95)
		"lamp": return Look.mat(Color(1, 0.95, 0.8), 0.2, 0.0, 2.0)
	var p: Array = PAINT[m]
	if p.size() > 3:
		return Look.mat(p[0], p[1], p[2], p[3])
	return Look.worn(p[0], p[1], p[2])

func _s(m: String) -> SurfaceTool:
	if not st.has(m):
		st[m] = SurfaceTool.new()
		st[m].begin(Mesh.PRIMITIVE_TRIANGLES)
	return st[m]

func _tri(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0: # Godot: frente en sentido horario
		var t := b
		b = c
		c = t
	for v in [a, b, c]:
		s.set_normal(n)
		s.set_uv(Vector2(v.z + v.x * 0.5, v.y + v.x * 0.5) * 4.0)
		s.add_vertex(v)

func _quad(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-14:
		n = (c - a).cross(d - a)
	n = n.normalized()
	if n.dot(out) < 0.0:
		n = -n
	_tri(s, a, b, c, n)
	_tri(s, a, c, d, n)

## Silueta (lista plana f,y) extruida a lo ancho. hw = medio ancho, bv = bisel, x = desplazamiento lateral.
func poly(m: String, flat: Array, hw: float, bv := 0.003, x := 0.0) -> void:
	var p := PackedVector2Array()
	for i in range(0, flat.size(), 2):
		p.append(Vector2(flat[i], flat[i + 1]))
	if not Geometry2D.is_polygon_clockwise(p):
		p.reverse()
	var n := p.size()
	var inner := PackedVector2Array()
	for i in n:
		var e0 := (p[i] - p[(i + n - 1) % n]).normalized()
		var e1 := (p[(i + 1) % n] - p[i]).normalized()
		var n0 := Vector2(-e0.y, e0.x)
		var n1 := Vector2(-e1.y, e1.x)
		var mi := (n0 + n1).normalized()
		inner.append(p[i] + mi * bv / maxf(0.5, mi.dot(n0)))
	var area := func(q: PackedVector2Array) -> float:
		var a := 0.0
		for i in q.size():
			a += q[i].cross(q[(i + 1) % q.size()])
		return absf(a)
	if area.call(inner) > area.call(p): # el bisel va hacia adentro
		for i in n:
			inner[i] = p[i] * 2.0 - inner[i]
	var s := _s(m)
	var c := Vector2.ZERO
	for q in p:
		c += q / n
	var tris := Geometry2D.triangulate_polygon(inner)
	for sd in [-1.0, 1.0]:
		for t in range(0, tris.size(), 3):
			_tri(s, _v(inner[tris[t]], x + sd * hw), _v(inner[tris[t + 1]], x + sd * hw), _v(inner[tris[t + 2]], x + sd * hw), Vector3(sd, 0, 0))
	for i in n:
		var j := (i + 1) % n
		var e := (p[j] - p[i]).normalized()
		var o2 := Vector2(e.y, -e.x)
		if (p[i] + p[j]) * 0.5 + o2 * 0.0005 != Vector2.ZERO and Geometry2D.is_point_in_polygon((p[i] + p[j]) * 0.5 + o2 * 0.0008, p):
			o2 = -o2
		var o := Vector3(0, o2.y, -o2.x)
		_quad(s, _v(p[i], x - hw + bv), _v(p[j], x - hw + bv), _v(p[j], x + hw - bv), _v(p[i], x + hw - bv), o)
		for sd in [-1.0, 1.0]:
			_quad(s, _v(p[i], x + sd * (hw - bv)), _v(p[j], x + sd * (hw - bv)), _v(inner[j], x + sd * hw), _v(inner[i], x + sd * hw), o + Vector3(sd, 0, 0))

func _v(q: Vector2, x: float) -> Vector3:
	return Vector3(x, q.y, -q.x)

func bar(m: String, f0: float, f1: float, y0: float, y1: float, hw: float, bv := 0.003, x := 0.0) -> void:
	poly(m, [f0, y0, f1, y0, f1, y1, f0, y1], hw, bv, x)

func tube(m: String, f0: float, f1: float, y: float, r0: float, r1 := -1.0, x := 0.0, hollow := 0.0, sides := 14) -> void:
	if r1 < 0.0:
		r1 = r0
	var s := _s(m)
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var da := Vector3(cos(a), sin(a), 0)
		var db := Vector3(cos(b), sin(b), 0)
		var c0 := Vector3(x, y, -f0)
		var c1 := Vector3(x, y, -f1)
		for q in [[c0 + da * r0, da], [c0 + db * r0, db], [c1 + db * r1, db], [c0 + da * r0, da], [c1 + db * r1, db], [c1 + da * r1, da]]:
			s.set_normal(q[1])
			s.set_uv(Vector2(q[0].z * 4.0, atan2(q[1].y, q[1].x)))
			s.add_vertex(q[0])
		if hollow > 0.0:
			_quad(s, c0 + da * hollow, c0 + db * hollow, c1 + db * hollow, c1 + da * hollow, -(da + db))
			_quad(s, c0 + da * r0, c0 + db * r0, c0 + db * hollow, c0 + da * hollow, Vector3(0, 0, 1))
			_quad(s, c1 + da * r1, c1 + db * r1, c1 + db * hollow, c1 + da * hollow, Vector3(0, 0, -1))
		else:
			_tri(s, c0, c0 + da * r0, c0 + db * r0, Vector3(0, 0, 1))
			_tri(s, c1, c1 + da * r1, c1 + db * r1, Vector3(0, 0, -1))

func rail(f0: float, f1: float, y: float, hw := 0.010) -> void:
	bar("dark", f0, f1, y, y + 0.003, hw * 0.7, 0.0005)
	var f := f0
	while f < f1 - 0.005:
		bar("dark", f, f + 0.005, y + 0.003, y + 0.008, hw, 0.001)
		f += 0.010

func grip(m := "poly") -> void:
	poly(m, [-0.022, 0.015, 0.028, 0.015, 0.022, -0.02, 0.006, -0.095, -0.036, -0.088, -0.030, -0.03], 0.0145, 0.005)
	# guardamonte y gatillo
	poly("dark", [0.022, 0.012, 0.075, 0.012, 0.072, -0.022, 0.060, -0.028, 0.024, -0.024, 0.025, -0.020, 0.058, -0.023, 0.067, -0.019, 0.069, 0.008, 0.022, 0.008], 0.005, 0.001)
	poly("steel", [0.040, 0.010, 0.048, 0.010, 0.046, -0.012, 0.040, -0.016], 0.003, 0.001)

func dot_sight(f: float, y: float) -> void:
	bar("dark", f - 0.01, f + 0.05, y, y + 0.012, 0.012)
	tube("dark", f - 0.015, f + 0.055, y + 0.034, 0.024, 0.024, 0.0, 0.0205, 20)
	tube("red_glow", f + 0.050, f + 0.0505, y + 0.034, 0.0007, 0.0007, 0.0, 0.0, 6)
	info.sight = y + 0.034

func iron(f0: float, f1: float, y: float, h := 0.03) -> void:
	for x in [-0.009, 0.009]:
		bar("dark", f0, f0 + 0.008, y, y + h + 0.004, 0.004, 0.001, x)
	bar("dark", f1, f1 + 0.008, y, y + h, 0.0018, 0.0005)
	info.sight = y + h

# --- Armas reales -----------------------------------------------------------

func _rifle() -> void:
	poly("dark", [-0.065, 0.045, 0.175, 0.045, 0.172, 0.004, 0.145, -0.022, 0.078, -0.016, 0.070, 0.008, -0.055, 0.012], 0.0150)
	poly("steel", [-0.065, 0.045, -0.060, 0.078, 0.175, 0.080, 0.175, 0.045], 0.0165, 0.004)
	bar("steel", 0.060, 0.125, 0.052, 0.068, 0.0172, 0.001) # ventana de expulsión
	bar("dark", -0.075, -0.045, 0.072, 0.080, 0.013)
	poly("poly", [0.175, 0.036, 0.440, 0.042, 0.440, 0.078, 0.175, 0.082], 0.022, 0.007)
	for i in 6:
		bar("dark", 0.200 + i * 0.038, 0.222 + i * 0.038, 0.052, 0.064, 0.0225, 0.0008)
	rail(-0.05, 0.43, 0.081)
	tube("steel", 0.44, 0.60, 0.060, 0.0085)
	tube("dark", 0.585, 0.640, 0.060, 0.0115, 0.0115, 0.0, 0.006)
	poly("dark", [0.425, 0.075, 0.460, 0.075, 0.452, 0.118, 0.440, 0.118], 0.004, 0.001)
	tube("dark", -0.215, -0.065, 0.058, 0.0145)
	poly("poly", [-0.120, 0.078, -0.290, 0.080, -0.300, -0.048, -0.278, -0.052, -0.215, 0.022, -0.120, 0.034], 0.0175, 0.006)
	poly("poly", [0.082, -0.005, 0.140, -0.005, 0.148, -0.070, 0.166, -0.150, 0.110, -0.166, 0.092, -0.085], 0.0115, 0.003)
	grip()
	dot_sight(0.055, 0.088)
	poly("poly", [0.265, 0.040, 0.295, 0.040, 0.288, -0.045, 0.262, -0.045], 0.012, 0.004)
	info.merge({"muzzle": Vector2(0.64, 0.060), "left": Vector2(0.278, 0.0), "mag": Vector2(0.125, -0.10)}, true)

func _smg() -> void:
	poly("dark", [-0.110, 0.030, 0.150, 0.030, 0.150, 0.010, 0.060, 0.006, -0.110, 0.010], 0.0165)
	tube("steel", -0.110, 0.200, 0.055, 0.021, 0.021, 0.0, 0.0, 18)
	poly("poly", [0.110, 0.022, 0.290, 0.026, 0.290, 0.078, 0.110, 0.082], 0.022, 0.008)
	for i in 4:
		bar("dark", 0.135 + i * 0.036, 0.155 + i * 0.036, 0.046, 0.060, 0.0225, 0.0008)
	tube("steel", 0.29, 0.345, 0.055, 0.0095, 0.0095, 0.0, 0.005)
	tube("dark", 0.27, 0.30, 0.100, 0.014, 0.014, 0.0, 0.0105)
	poly("steel", [0.060, 0.010, 0.098, 0.010, 0.108, -0.080, 0.128, -0.165, 0.092, -0.172, 0.072, -0.085], 0.0095, 0.002)
	for x in [-0.014, 0.014]:
		bar("steel", -0.300, -0.10, 0.045, 0.053, 0.003, 0.001, x)
	poly("poly", [-0.300, 0.078, -0.318, 0.078, -0.322, -0.040, -0.304, -0.040], 0.016, 0.004)
	grip()
	rail(-0.08, 0.10, 0.076)
	dot_sight(-0.01, 0.083)
	info.merge({"muzzle": Vector2(0.345, 0.055), "left": Vector2(0.215, 0.022), "mag": Vector2(0.095, -0.10)}, true)

func _lmg() -> void:
	poly("dark", [-0.090, 0.085, 0.260, 0.085, 0.260, 0.012, 0.060, 0.004, -0.090, 0.012], 0.024, 0.005)
	poly("steel", [-0.060, 0.085, 0.170, 0.085, 0.160, 0.108, -0.050, 0.104], 0.022, 0.004)
	poly("poly", [0.260, 0.018, 0.470, 0.028, 0.470, 0.076, 0.260, 0.082], 0.025, 0.007)
	tube("steel", 0.47, 0.76, 0.060, 0.0125)
	for i in 7:
		tube("dark", 0.50 + i * 0.022, 0.508 + i * 0.022, 0.060, 0.018)
	tube("dark", 0.74, 0.80, 0.060, 0.015, 0.018, 0.0, 0.007)
	tube("steel", 0.47, 0.64, 0.028, 0.009)
	poly("green", [0.050, 0.004, 0.185, 0.004, 0.190, -0.125, 0.045, -0.125], 0.052, 0.008, -0.022) # caja de cinta
	for i in 7: # cinta
		tube("brass", 0.085, 0.138, 0.036 + i * 0.007, 0.0045, 0.0030, -0.030 - sin(i * 0.5) * 0.016, 0.0, 8)
	for sx in [-1.0, 1.0]: # bípode plegado
		tube("steel", 0.32, 0.62, 0.005, 0.005, 0.005, sx * 0.018, 0.0, 8)
	poly("poly", [-0.090, 0.080, -0.300, 0.085, -0.318, -0.050, -0.285, -0.055, -0.200, 0.018, -0.090, 0.022], 0.021, 0.007)
	tube("steel", 0.25, 0.37, 0.115, 0.007, 0.007, 0.012)
	grip()
	iron(0.02, 0.66, 0.100, 0.028)
	info.merge({"muzzle": Vector2(0.80, 0.060), "left": Vector2(0.36, 0.018), "mag": Vector2(0.12, -0.08)}, true)

func _shotgun() -> void:
	poly("steel", [-0.060, 0.080, 0.170, 0.080, 0.175, 0.060, 0.170, 0.008, 0.020, 0.004, -0.050, 0.020], 0.0185, 0.006)
	bar("dark", 0.045, 0.125, 0.040, 0.066, 0.0190, 0.001)
	tube("steel", 0.17, 0.66, 0.062, 0.0125, 0.0125, 0.0, 0.0092)
	tube("steel", 0.17, 0.60, 0.030, 0.0125)
	tube("dark", 0.595, 0.612, 0.030, 0.0145)
	poly("wood", [0.255, 0.010, 0.420, 0.010, 0.428, 0.030, 0.420, 0.048, 0.255, 0.048, 0.247, 0.030], 0.023, 0.009)
	for i in 8:
		bar("dark", 0.270 + i * 0.018, 0.274 + i * 0.018, 0.012, 0.046, 0.0236, 0.0005)
	poly("wood", [-0.050, 0.070, -0.050, 0.014, -0.030, -0.020, -0.060, -0.060, -0.120, -0.010, -0.320, -0.055, -0.330, 0.058, -0.160, 0.052], 0.019, 0.008)
	bar("dark", -0.342, -0.328, -0.055, 0.058, 0.019, 0.004)
	poly("dark", [0.000, 0.008, 0.075, 0.008, 0.070, -0.024, 0.010, -0.026, 0.014, -0.021, 0.064, -0.019, 0.068, 0.004, 0.0, 0.004], 0.005, 0.001)
	for i in 4: # cartuchos en la porta lateral
		tube("red", 0.030 + i * 0.026, 0.050 + i * 0.026, 0.074 - 0.03, 0.0, 0.0, -0.03)
		bar("red", 0.030 + i * 0.026, 0.050 + i * 0.026, 0.026, 0.066, 0.009, 0.004, -0.028)
		bar("brass", 0.030 + i * 0.026, 0.050 + i * 0.026, 0.014, 0.026, 0.0092, 0.003, -0.028)
	iron(0.05, 0.64, 0.076, 0.016)
	info.merge({"muzzle": Vector2(0.66, 0.062), "left": Vector2(0.335, 0.006), "mag": Vector2(0.10, 0.0)}, true)

func _sniper() -> void:
	poly("tan", [-0.070, 0.045, 0.400, 0.040, 0.400, 0.010, 0.200, -0.004, 0.070, -0.004, 0.020, 0.010, -0.050, 0.008, -0.130, 0.010, -0.160, -0.020, -0.290, -0.050, -0.330, -0.050, -0.330, 0.072, -0.130, 0.070, -0.100, 0.045], 0.0205, 0.007)
	bar("dark", -0.345, -0.330, -0.05, 0.074, 0.02, 0.004)
	bar("tan", -0.26, -0.16, 0.070, 0.092, 0.015, 0.006)
	tube("steel", -0.070, 0.220, 0.060, 0.0185, 0.0185, 0.0, 0.0, 18)
	tube("steel", 0.22, 0.80, 0.060, 0.0135, 0.0105)
	tube("dark", 0.80, 0.865, 0.060, 0.0165, 0.0165, 0.0, 0.007)
	tube("steel", -0.03, 0.01, 0.040, 0.005, 0.005, 0.036, 0.0, 8) # cerrojo
	tube("dark", -0.045, -0.025, 0.030, 0.010, 0.010, 0.046)
	poly("dark", [0.085, 0.0, 0.160, 0.0, 0.158, -0.070, 0.090, -0.075], 0.0115, 0.003)
	rail(-0.05, 0.20, 0.077)
	tube("dark", -0.02, 0.20, 0.122, 0.0155, 0.0155, 0.0, 0.0135, 20) # mira telescópica
	tube("dark", 0.20, 0.285, 0.122, 0.0165, 0.0285, 0.0, 0.0, 20)
	tube("dark", -0.085, -0.02, 0.122, 0.0235, 0.0165, 0.0, 0.0, 20)
	tube("blue_glow", 0.2849, 0.2855, 0.122, 0.0005)
	for f in [0.02, 0.15]:
		bar("steel", f, f + 0.022, 0.085, 0.120, 0.013)
	tube("dark", 0.075, 0.105, 0.145, 0.0, 0.0)
	bar("dark", 0.078, 0.102, 0.130, 0.152, 0.011, 0.005)
	for sx in [-1.0, 1.0]:
		tube("dark", 0.36, 0.60, 0.018, 0.006, 0.005, sx * 0.022, 0.0, 8)
	poly("dark", [0.015, 0.008, 0.080, 0.006, 0.074, -0.022, 0.022, -0.024, 0.026, -0.019, 0.068, -0.018, 0.072, 0.002, 0.015, 0.004], 0.005, 0.001)
	poly("tan", [-0.040, 0.014, 0.014, 0.014, 0.004, -0.085, -0.046, -0.080], 0.0165, 0.007)
	info.merge({"muzzle": Vector2(0.865, 0.060), "left": Vector2(0.30, 0.0), "sight": 0.122, "mag": Vector2(0.12, -0.06)}, true)

func _pistol() -> void:
	poly("steel", [-0.050, 0.026, 0.135, 0.026, 0.138, 0.034, 0.135, 0.056, -0.045, 0.056, -0.052, 0.048], 0.0125, 0.0035)
	for i in 6:
		bar("dark", -0.042 + i * 0.006, -0.0395 + i * 0.006, 0.030, 0.053, 0.0129, 0.0004)
	bar("dark", 0.030, 0.062, 0.042, 0.0565, 0.0108, 0.001)
	poly("poly", [-0.048, 0.026, 0.130, 0.026, 0.128, 0.010, 0.060, 0.006, 0.020, 0.004, 0.012, -0.020, -0.002, -0.098, -0.046, -0.094, -0.034, -0.025, -0.048, 0.008], 0.0135, 0.004)
	poly("poly", [0.014, 0.008, 0.066, 0.008, 0.062, -0.024, 0.016, -0.026, 0.018, -0.021, 0.056, -0.019, 0.059, 0.004, 0.014, 0.004], 0.005, 0.001)
	poly("steel", [0.032, 0.006, 0.040, 0.006, 0.036, -0.013, 0.030, -0.015], 0.003, 0.001)
	tube("steel", 0.130, 0.140, 0.043, 0.0068, 0.0068, 0.0, 0.0045)
	bar("dark", -0.050, 0.0, -0.104, -0.094, 0.0145, 0.003)
	iron(-0.042, 0.122, 0.055, 0.006)
	info.merge({"muzzle": Vector2(0.14, 0.043), "left": Vector2(0.0, -0.045), "mag": Vector2(-0.02, -0.08)}, true)

func _rocket() -> void:
	tube("green", -0.38, 0.30, 0.085, 0.036, 0.036, 0.0, 0.030, 22)
	tube("wood", -0.10, 0.18, 0.085, 0.040, 0.040, 0.0, 0.0, 22)
	tube("green", -0.50, -0.38, 0.085, 0.060, 0.037, 0.0, 0.030, 22)
	for f in [-0.10, 0.17, 0.28]:
		tube("steel", f, f + 0.012, 0.085, 0.042, 0.042, 0.0, 0.0, 22)
	tube("green", 0.30, 0.42, 0.085, 0.022, 0.044, 0.0, 0.0, 20)
	tube("green", 0.42, 0.58, 0.085, 0.044, 0.006, 0.0, 0.0, 20)
	tube("brass", 0.575, 0.60, 0.085, 0.006, 0.004)
	grip("wood")
	bar("dark", -0.03, 0.05, 0.010, 0.052, 0.010)
	poly("wood", [0.175, 0.050, 0.215, 0.050, 0.208, -0.045, 0.175, -0.045], 0.014, 0.005)
	bar("dark", 0.02, 0.10, 0.118, 0.165, 0.018, 0.005, -0.045)
	tube("dark", -0.01, 0.13, 0.155, 0.018, 0.022, -0.045)
	iron(0.0, 0.27, 0.120, 0.03)
	info.merge({"muzzle": Vector2(0.60, 0.085), "left": Vector2(0.19, 0.0), "mag": Vector2(0.45, 0.06)}, true)

# --- Armas locas -------------------------------------------------------------

func _thunder() -> void:
	for x in [-0.018, 0.018]:
		tube("steel", 0.10, 0.50, 0.062, 0.0185, 0.0175, x, 0.0145, 18)
		tube("dark", 0.485, 0.505, 0.062, 0.0205, 0.0205, x, 0.0145, 18)
	bar("dark", 0.10, 0.49, 0.074, 0.082, 0.005, 0.001)
	poly("brass", [-0.070, 0.078, 0.110, 0.084, 0.110, 0.022, 0.020, 0.010, -0.060, 0.022], 0.034, 0.007)
	poly("wood", [0.110, 0.045, 0.320, 0.048, 0.320, 0.028, 0.240, 0.012, 0.110, 0.016], 0.034, 0.010)
	poly("wood", [-0.060, 0.070, -0.060, 0.020, -0.020, 0.004, -0.030, -0.085, -0.075, -0.100, -0.110, -0.030, -0.130, 0.040], 0.020, 0.009)
	for x in [-0.014, 0.014]:
		poly("steel", [-0.080, 0.075, -0.060, 0.080, -0.066, 0.110, -0.088, 0.112, -0.076, 0.098], 0.006, 0.002, x)
	poly("dark", [0.0, 0.014, 0.085, 0.014, 0.078, -0.026, 0.008, -0.026, 0.012, -0.020, 0.070, -0.020, 0.076, 0.009, 0.0, 0.009], 0.006, 0.001)
	info.merge({"muzzle": Vector2(0.505, 0.062), "left": Vector2(0.24, 0.016), "sight": 0.098, "mag": Vector2(0.1, 0.06)}, true)

func _saw() -> void:
	poly("red", [-0.120, 0.070, 0.090, 0.085, 0.130, 0.060, 0.130, -0.030, 0.060, -0.060, -0.120, -0.050], 0.055, 0.014)
	tube("dark", -0.02, 0.06, 0.020, 0.040, 0.034, 0.055)
	for i in 5:
		bar("dark", -0.08 + i * 0.012, -0.074 + i * 0.012, 0.01, 0.06, 0.0562, 0.001)
	poly("chrome", [0.120, 0.040, 0.560, 0.036, 0.595, 0.020, 0.605, 0.0, 0.595, -0.020, 0.560, -0.034, 0.120, -0.036], 0.004, 0.001)
	for i in 30: # dientes
		var f := 0.13 + i * 0.0155
		poly("steel", [f, 0.038, f + 0.010, 0.038, f + 0.009, 0.052, f + 0.005, 0.046], 0.006, 0.001)
		poly("steel", [f, -0.034, f + 0.010, -0.034, f + 0.005, -0.042, f + 0.001, -0.048], 0.006, 0.001)
	poly("dark", [0.0, 0.085, 0.022, 0.085, 0.022, 0.135, 0.100, 0.135, 0.100, 0.085, 0.120, 0.080, 0.120, 0.155, 0.0, 0.155], 0.011, 0.004)
	poly("dark", [-0.125, 0.060, -0.230, 0.050, -0.230, -0.045, -0.125, -0.045, -0.125, -0.022, -0.205, -0.022, -0.205, 0.030, -0.125, 0.036], 0.014, 0.005)
	info.merge({"muzzle": Vector2(0.60, 0.0), "left": Vector2(0.06, 0.145), "sight": 0.20, "mag": Vector2(0, 0)}, true)

func _plasma() -> void:
	poly("steel", [-0.160, 0.090, 0.150, 0.110, 0.230, 0.080, 0.230, 0.010, 0.060, 0.000, -0.160, 0.020], 0.032, 0.010)
	for i in 4:
		tube("blue_glow", 0.235 + i * 0.045, 0.255 + i * 0.045, 0.050, 0.030 - i * 0.002, -1.0, 0.0, 0.0, 20)
		tube("dark", 0.255 + i * 0.045, 0.280 + i * 0.045, 0.050, 0.040 - i * 0.002, -1.0, 0.0, 0.0, 20)
	tube("steel", 0.41, 0.47, 0.050, 0.030, 0.038, 0.0, 0.022, 20)
	bar("blue_glow", -0.10, 0.10, 0.040, 0.060, 0.0335, 0.002)
	poly("dark", [0.060, 0.0, 0.140, 0.0, 0.150, -0.075, 0.070, -0.080], 0.022, 0.006)
	bar("blue_glow", 0.082, 0.128, -0.065, -0.015, 0.0235, 0.002)
	poly("poly", [-0.160, 0.082, -0.290, 0.060, -0.290, -0.030, -0.160, 0.026], 0.024, 0.009)
	grip()
	iron(0.0, 0.14, 0.106, 0.02)
	info.merge({"muzzle": Vector2(0.47, 0.050), "left": Vector2(0.27, 0.005), "mag": Vector2(0.11, -0.05)}, true)

func _sun() -> void:
	tube("dark", -0.18, 0.10, 0.060, 0.085, 0.095, 0.0, 0.0, 24)
	tube("green_glow", 0.10, 0.24, 0.060, 0.070, 0.070, 0.0, 0.0, 24)
	for i in 6: # jaula
		var a := TAU * i / 6.0
		tube("chrome", 0.08, 0.27, 0.060 + sin(a) * 0.088, 0.010, 0.010, cos(a) * 0.088, 0.0, 8)
	tube("steel", 0.26, 0.40, 0.060, 0.100, 0.115, 0.0, 0.085, 24)
	tube("green_glow", 0.30, 0.31, 0.060, 0.084, 0.084, 0.0, 0.0, 24)
	poly("steel", [-0.10, 0.150, 0.08, 0.158, 0.08, 0.195, 0.05, 0.195, 0.05, 0.175, -0.07, 0.170, -0.07, 0.190, -0.10, 0.190], 0.012, 0.004)
	grip()
	poly("poly", [0.20, -0.030, 0.24, -0.030, 0.232, -0.110, 0.20, -0.110], 0.014, 0.005)
	info.merge({"muzzle": Vector2(0.40, 0.060), "left": Vector2(0.217, -0.07), "sight": 0.205, "mag": Vector2(0.0, 0.06)}, true)

func _tesla() -> void:
	tube("dark", -0.16, 0.12, 0.055, 0.040, 0.045, 0.0, 0.0, 20)
	for i in 9:
		tube("brass", 0.125 + i * 0.022, 0.138 + i * 0.022, 0.055, 0.034 - i * 0.002, -1.0, 0.0, 0.0, 18)
	tube("poly", 0.12, 0.33, 0.055, 0.017)
	for i in 8:
		tube("chrome", 0.33 + i * 0.008, 0.338 + i * 0.008, 0.055, 0.036 * sin(PI * (i + 0.15) / 8.3), 0.036 * sin(PI * (i + 1.0) / 8.3), 0.0, 0.0, 18)
	for x in [-0.042, 0.042]:
		tube("violet_glow", -0.02, 0.09, 0.080, 0.006, 0.006, x)
	poly("wood", [-0.16, 0.075, -0.30, 0.050, -0.30, -0.040, -0.16, 0.030], 0.020, 0.008)
	grip("wood")
	poly("dark", [0.10, 0.015, 0.20, 0.022, 0.20, 0.0, 0.10, -0.006], 0.018, 0.005)
	iron(-0.06, 0.10, 0.096, 0.02)
	info.merge({"muzzle": Vector2(0.40, 0.055), "left": Vector2(0.15, 0.0), "mag": Vector2(0.0, 0.02)}, true)

func _rail() -> void:
	poly("dark", [-0.200, 0.090, 0.200, 0.095, 0.240, 0.070, 0.240, 0.005, 0.060, 0.0, -0.200, 0.030], 0.028, 0.008)
	for y in [0.030, 0.080]:
		bar("chrome", 0.20, 0.82, y - 0.010, y + 0.010, 0.016, 0.004)
	bar("cyan_glow", 0.24, 0.81, 0.051, 0.059, 0.005, 0.001)
	for i in 7:
		bar("dark", 0.27 + i * 0.080, 0.295 + i * 0.080, 0.014, 0.096, 0.024, 0.006)
		bar("cyan_glow", 0.280 + i * 0.080, 0.285 + i * 0.080, 0.030, 0.080, 0.0246, 0.0005)
	poly("poly", [-0.200, 0.088, -0.330, 0.085, -0.340, -0.045, -0.300, -0.050, -0.200, 0.030], 0.022, 0.008)
	rail(-0.08, 0.14, 0.094)
	tube("dark", -0.06, 0.14, 0.135, 0.019, 0.024, 0.0, 0.0155, 20)
	grip()
	info.merge({"muzzle": Vector2(0.82, 0.055), "left": Vector2(0.34, 0.010), "sight": 0.135, "mag": Vector2(0.1, 0.0)}, true)

func _hole() -> void:
	poly("chrome", [-0.180, 0.070, 0.050, 0.100, 0.140, 0.080, 0.140, 0.010, 0.050, -0.005, -0.180, 0.025], 0.030, 0.012)
	for i in 3:
		tube("dark", 0.14 + i * 0.07, 0.155 + i * 0.07, 0.050, 0.070 - i * 0.008, -1.0, 0.0, 0.055 - i * 0.008, 28)
		tube("violet_glow", 0.156 + i * 0.07, 0.162 + i * 0.07, 0.050, 0.066 - i * 0.008, -1.0, 0.0, 0.056 - i * 0.008, 28)
	for a in 3:
		var r := TAU * a / 3.0 + PI / 2
		tube("chrome", 0.10, 0.32, 0.050 + sin(r) * 0.062, 0.006, 0.006, cos(r) * 0.062, 0.0, 8)
	for i in 8:
		tube("dark", 0.185 + i * 0.008, 0.193 + i * 0.008, 0.050, 0.030 * sin(PI * (i + 0.1) / 8.2), 0.030 * sin(PI * (i + 1.0) / 8.2), 0.0, 0.0, 18)
	poly("poly", [-0.180, 0.065, -0.290, 0.050, -0.290, -0.030, -0.180, 0.028], 0.020, 0.008)
	grip()
	poly("poly", [0.08, 0.0, 0.11, 0.0, 0.10, -0.080, 0.075, -0.080], 0.013, 0.005)
	info.merge({"muzzle": Vector2(0.36, 0.050), "left": Vector2(0.09, -0.04), "sight": 0.14, "mag": Vector2(0.05, 0.0)}, true)

func _chicken() -> void:
	tube("wood", 0.02, 0.34, 0.075, 0.062, 0.075, 0.0, 0.056, 22)
	for f in [0.03, 0.17, 0.31]:
		tube("brass", f, f + 0.018, 0.075, 0.073 if f > 0.1 else 0.066, -1.0, 0.0, 0.050, 22)
	bar("steel", -0.10, 0.03, 0.045, 0.100, 0.020)
	poly("wood", [-0.08, 0.090, -0.28, 0.060, -0.28, -0.040, -0.08, 0.030], 0.020, 0.008)
	# la próxima gallina, asomada
	tube("white", 0.24, 0.33, 0.075, 0.046, 0.030)
	tube("white", 0.33, 0.37, 0.088, 0.024, 0.020)
	tube("yellow", 0.37, 0.395, 0.086, 0.009, 0.001)
	poly("red", [0.325, 0.108, 0.368, 0.106, 0.362, 0.126, 0.352, 0.114, 0.343, 0.128, 0.335, 0.114], 0.004, 0.001)
	for x in [-0.017, 0.017]:
		tube("dark", 0.358, 0.368, 0.096, 0.004, 0.004, x)
	grip("wood")
	info.merge({"muzzle": Vector2(0.38, 0.075), "left": Vector2(0.18, 0.005), "sight": 0.16, "mag": Vector2(0.2, 0.07)}, true)

func _freeze() -> void:
	poly("steel", [-0.140, 0.080, 0.160, 0.090, 0.190, 0.060, 0.190, 0.010, 0.060, 0.0, -0.140, 0.020], 0.026, 0.008)
	tube("ice", -0.10, 0.10, 0.128, 0.036, 0.036, 0.0, 0.0, 20)
	tube("chrome", 0.10, 0.125, 0.128, 0.036, 0.018, 0.0, 0.0, 20)
	tube("chrome", -0.125, -0.10, 0.128, 0.018, 0.036, 0.0, 0.0, 20)
	tube("chrome", 0.19, 0.36, 0.050, 0.014, 0.014)
	for i in 6:
		tube("ice", 0.21 + i * 0.022, 0.222 + i * 0.022, 0.050, 0.022)
	tube("chrome", 0.35, 0.43, 0.050, 0.016, 0.042, 0.0, 0.0, 20)
	tube("cyan_glow", 0.4295, 0.431, 0.050, 0.036, 0.036, 0.0, 0.0, 20)
	poly("poly", [-0.140, 0.075, -0.270, 0.055, -0.270, -0.030, -0.140, 0.026], 0.020, 0.008)
	grip()
	poly("poly", [0.12, 0.004, 0.155, 0.004, 0.147, -0.075, 0.12, -0.075], 0.013, 0.005)
	info.merge({"muzzle": Vector2(0.43, 0.050), "left": Vector2(0.137, -0.035), "sight": 0.18, "mag": Vector2(0.0, 0.12)}, true)
