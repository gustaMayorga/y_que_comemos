class_name MapLayout
## Escenarios como datos puros. Cada teléfono los genera localmente con la misma semilla:
## nada del mapa viaja por la red y el anfitrión no envía recursos.

const HALF := 130.0
const CELL := 2.0

static func make(id: int) -> Dictionary:
	var l := {"id": id, "boxes": [], "deco": [], "props": [], "vehicles": [], "spawns": [[], []],
		"bounds": Rect2(-HALF, -HALF, HALF * 2, HALF * 2), "strip": Rect2(88, -125, 36, 250)}
	var rng := RandomNumberGenerator.new()
	rng.seed = 7001 + id * 97
	if id == 0:
		_desert(l, rng)
	else:
		_harbor(l, rng)
	for team in 2:
		var s := -1.0 if team == 0 else 1.0
		var yaw := PI if team == 0 else 0.0
		for i in 16:
			l.spawns[team].append(Vector3(-35.0 + (i % 8) * 5.0, 0.1, s * (118.0 - int(i / 8.0) * 5.0)))
		for v in [["buggy", 12.0, 112.0], ["buggy", 20.0, 112.0], ["tank", 32.0, 112.0], ["heli", 50.0, 112.0], ["drone", -42.0, 110.0], ["drone", -45.0, 110.0]]:
			l.vehicles.append({"type": v[0], "pos": Vector3(v[1], 0.1, s * v[2]), "yaw": yaw})
		l.vehicles.append({"type": "plane", "pos": Vector3(98.0 if team == 0 else 114.0, 0.1, s * 118.0), "yaw": yaw})
	return l

static func _box(l: Dictionary, c: Vector3, s: Vector3, mat: String) -> void:
	l.boxes.append({"c": c, "s": s, "m": mat})

## Detalle solo visual: sin colisión ni efecto en los caminos.
static func _deco(l: Dictionary, c: Vector3, s: Vector3, mat: String) -> void:
	l.deco.append({"c": c, "s": s, "m": mat})

static func _dress(l: Dictionary, x: float, z: float, w: float, d: float, h: float, mat: String) -> void:
	var rural := mat in ["adobe", "plaster"]
	var trim := "wood" if rural else ("steel" if mat == "metal" else "concrete")
	_deco(l, Vector3(x, 0.02, z), Vector3(w - 0.7, 0.04, d - 0.7), "concrete") # piso
	for sgn in [-1.0, 1.0]:
		var zz: float = z + sgn * (d / 2.0 - 0.17)
		for sx in [-1.0, 1.0]: # marco de la puerta
			_deco(l, Vector3(x + sx * 1.06, 1.25, zz), Vector3(0.14, 2.5, 0.46), trim)
		_deco(l, Vector3(x, 2.50, zz), Vector3(2.7, 0.2, 0.48), trim)
		var xx: float = x + sgn * (w / 2.0 - 0.17)
		var span := (d - 0.7) / 2.0 - 0.6
		for k in [-0.5, 0.5]:
			var cz: float = z + k * span
			var wide := span - 1.2
			if wide < 0.5:
				continue
			_deco(l, Vector3(xx, 1.10, cz), Vector3(0.52, 0.09, wide + 0.2), trim)
			_deco(l, Vector3(xx, 2.22, cz), Vector3(0.46, 0.14, wide + 0.3), trim)
			if rural: # postigos abiertos contra la pared
				for e in [-1.0, 1.0]:
					_deco(l, Vector3(xx + sgn * 0.20, 1.65, cz + e * (wide / 2.0 + 0.27)), Vector3(0.05, 1.05, 0.5), "shutter")
		if rural: # vigas que asoman bajo el techo
			var n := int(w / 1.5)
			for i in n:
				_deco(l, Vector3(x + (i - (n - 1) / 2.0) * 1.5, h - 0.35, z + sgn * (d / 2.0 + 0.1)), Vector3(0.17, 0.17, 0.5), "wood")
		else:
			_deco(l, Vector3(x, h - 0.15, z + sgn * (d / 2.0 + 0.03)), Vector3(w + 0.1, 0.25, 0.12), trim)
			for i in 2: # bajadas de agua
				_deco(l, Vector3(x + (i * 2 - 1) * (w / 2.0 - 0.4), h / 2.0, z + sgn * (d / 2.0 + 0.06)), Vector3(0.12, h, 0.12), "steel")
	_deco(l, Vector3(x + w * 0.22, h + 0.75, z - d * 0.2), Vector3(1.3, 0.9, 0.9), "ac")
	_deco(l, Vector3(x - w / 2.0 - 0.18, h - 0.9, z + d * 0.25), Vector3(0.36, 0.6, 0.9), "ac")
	_deco(l, Vector3(x - w * 0.3, h + 1.6, z + d * 0.3), Vector3(0.05, 2.6, 0.05), "steel") # antena
	# barriles y cajones junto a la pared (sorteo propio: no altera el resto del mapa)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(x * 31.0 + z * 17.0) + 5000
	for i in rng.randi_range(2, 4):
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var at := Vector3(x + side * (w / 2.0 + 0.75), 0, z + rng.randf_range(-0.42, 0.42) * d)
		l.props.append({"t": "barrel" if rng.randf() < 0.55 else "crate", "p": at, "s": 1.0})

## Casa con puerta en los dos frentes y ventanas: se puede entrar y disparar desde adentro.
static func _house(l: Dictionary, x: float, z: float, w: float, d: float, h: float, mat: String) -> void:
	var t := 0.35
	var door := 2.2
	var side := (w - door) / 2.0
	for sgn in [-1.0, 1.0]:
		var zz: float = z + sgn * (d - t) / 2.0
		for sx in [-1.0, 1.0]:
			_box(l, Vector3(x + sx * (door + side) / 2.0, h / 2.0, zz), Vector3(side, h, t), mat)
		_box(l, Vector3(x, (h + 2.5) / 2.0, zz), Vector3(door, h - 2.5, t), mat)
		var xx: float = x + sgn * (w - t) / 2.0
		var dd := d - t * 2.0
		_box(l, Vector3(xx, 0.55, z), Vector3(t, 1.1, dd), mat)
		_box(l, Vector3(xx, (h + 2.2) / 2.0, z), Vector3(t, h - 2.2, dd), mat)
		for k in [-1.0, 0.0, 1.0]:
			_box(l, Vector3(xx, 1.65, z + k * (dd / 2.0 - 0.6)), Vector3(t, 1.1, 1.2), mat)
	_box(l, Vector3(x, h + 0.15, z), Vector3(w + 0.5, 0.3, d + 0.5), "roof")
	for sgn in [-1.0, 1.0]: # parapeto
		_box(l, Vector3(x, h + 0.6, z + sgn * d / 2.0), Vector3(w + 0.5, 0.6, 0.25), mat)
		_box(l, Vector3(x + sgn * w / 2.0, h + 0.6, z), Vector3(0.25, 0.6, d), mat)
	_dress(l, x, z, w, d, h, mat)

static func _tower(l: Dictionary, x: float, z: float, mat: String) -> void:
	for a in [-1.5, 1.5]:
		for b in [-1.5, 1.5]:
			_box(l, Vector3(x + a, 3.0, z + b), Vector3(0.3, 6.0, 0.3), mat)
	_box(l, Vector3(x, 6.1, z), Vector3(4, 0.25, 4), mat)
	_box(l, Vector3(x, 9.0, z), Vector3(4.6, 0.2, 4.6), "roof")
	for a in [-1.9, 1.9]:
		_box(l, Vector3(x + a, 6.7, z), Vector3(0.15, 1.0, 4), mat)
		_box(l, Vector3(x + a, 8.0, z + a), Vector3(0.2, 2.0, 0.2), mat)

static func _desert(l: Dictionary, rng: RandomNumberGenerator) -> void:
	l.merge({"name": "Medanal", "ground": Color(0.76, 0.61, 0.42), "sky_top": Color(0.20, 0.42, 0.72), "sky_hor": Color(0.86, 0.74, 0.58),
		"sun": Color(1.0, 0.90, 0.74), "sun_rot": Vector3(-47.9, 145.8, 0), "sun_energy": 2.2, "fog": 0.0016, "sky": "cielo_medanal", "sky_gain": 0.85, "fog_col": Color(0.66, 0.67, 0.68), "water": false})
	for gx in 5:
		for gz in 5:
			var x := -85.0 + gx * 37.0
			var z := -72.0 + gz * 36.0
			var r := rng.randf()
			if gx == 2 and gz == 2:
				_tower(l, x, z, "wood")
			elif r < 0.68:
				_house(l, x, z, rng.randf_range(9, 15), rng.randf_range(9, 14), rng.randf_range(3.4, 5.2), "adobe" if rng.randf() < 0.6 else "plaster")
			else:
				for _k in 4:
					_box(l, Vector3(x + rng.randf_range(-6, 6), 0.7, z + rng.randf_range(-6, 6)), Vector3(rng.randf_range(1.4, 4), 1.4, 1.3), "sandbag")
			l.props.append({"t": "palm", "p": Vector3(x + rng.randf_range(9, 12), 0, z + rng.randf_range(-10, 10)), "s": rng.randf_range(0.8, 1.3)})
			l.props.append({"t": "rock", "p": Vector3(x + rng.randf_range(10, 15), 0, z + rng.randf_range(12, 16)), "s": rng.randf_range(0.8, 2.2)})
	for i in 10:
		_box(l, Vector3(rng.randf_range(-100, 70), 0.6, (-1.0 if i < 5 else 1.0) * rng.randf_range(94, 100)), Vector3(5, 1.2, 1.0), "sandbag")

static func _harbor(l: Dictionary, rng: RandomNumberGenerator) -> void:
	l.merge({"name": "Puerto Niebla", "ground": Color(0.36, 0.38, 0.40), "sky_top": Color(0.13, 0.20, 0.33), "sky_hor": Color(0.66, 0.52, 0.48),
		"sun": Color(1.0, 0.68, 0.46), "sun_rot": Vector3(-15, 142.3, 0), "sun_energy": 2.0, "fog": 0.0024, "sky": "cielo_puerto", "sky_gain": 0.55, "fog_col": Color(0.50, 0.42, 0.40), "water": true})
	l.bounds = Rect2(-96, -HALF, 96 + HALF, HALF * 2)
	for row in 6:
		for col in 5:
			if rng.randf() < 0.2 or (row in [2, 3] and col in [2, 3]):
				continue
			var x := -72.0 + col * 24.0
			var z := -80.0 + row * 31.0
			for k in 2:
				var levels := rng.randi_range(1, 3)
				for h in levels:
					_box(l, Vector3(x, 1.3 + h * 2.6, z + k * 3.2), Vector3(12.0, 2.6, 2.5), ["cont_r", "cont_b", "cont_g", "cont_y"][rng.randi() % 4])
			l.props.append({"t": "lamp", "p": Vector3(x + 9, 0, z + 9), "s": 1.0})
	_house(l, 12, 0, 30, 24, 8.0, "metal")
	_house(l, 62, -40, 18, 26, 7.0, "brick")
	_house(l, 62, 40, 18, 26, 7.0, "brick")
	for z in [-55.0, 0.0, 55.0]: # grúas pórtico sobre el muelle
		for a in [-91.0, -79.0]:
			for b in [-4.0, 4.0]:
				_box(l, Vector3(a, 9, z + b), Vector3(0.9, 18, 0.9), "crane")
		_box(l, Vector3(-96, 18.5, z), Vector3(46, 1.2, 2.0), "crane")
		_box(l, Vector3(-85, 20.5, z), Vector3(4, 3, 4), "crane")
	_box(l, Vector3(-120, 3, 10), Vector3(20, 9, 110), "hull") # barco amarrado
	_box(l, Vector3(-120, 12, 48), Vector3(14, 10, 14), "plaster")
	for i in 9: # ojos de buey, ventanas del puente y baranda
		_deco(l, Vector3(-109.95, 5.2, -36.0 + i * 11.5), Vector3(0.12, 0.7, 0.7), "glass")
	for y in [10.5, 14.0]:
		_deco(l, Vector3(-112.95, y, 48), Vector3(0.12, 1.1, 11.5), "glass")
	_deco(l, Vector3(-110.1, 8.45, 10), Vector3(0.08, 0.08, 110), "steel")
	_deco(l, Vector3(-110.1, 8.0, 10), Vector3(0.05, 0.05, 110), "steel")
	for i in 23:
		_deco(l, Vector3(-110.1, 8.0, -45.0 + i * 5.0), Vector3(0.07, 1.0, 0.07), "steel")
	for z in [-55.0, 0.0, 55.0]:
		for a in [-91.0, -79.0]:
			_deco(l, Vector3(a, 6.0, z), Vector3(0.5, 0.5, 8), "crane")
			_deco(l, Vector3(a, 13.0, z), Vector3(0.5, 0.5, 8), "crane")
			_deco(l, Vector3(a, 0.35, z), Vector3(1.5, 0.7, 10), "steel")
		for sx in [-0.8, 0.8]: # cables y gancho
			_deco(l, Vector3(-104 + sx, 15.0, z), Vector3(0.05, 7.0, 0.05), "steel")
		_deco(l, Vector3(-104, 11.4, z), Vector3(2.4, 0.5, 6.0), "crane")
		_deco(l, Vector3(-82.9, 20.7, z), Vector3(0.1, 1.4, 3.2), "glass")
	for i in 12:
		_box(l, Vector3(rng.randf_range(-70, 75), 0.5, rng.randf_range(-100, 100)), Vector3(3, 1.0, 0.6), "concrete")

## Grilla de caminos para bots. margin separa a los vehículos grandes de las paredes.
static func nav(l: Dictionary, margin: float) -> AStarGrid2D:
	var g := AStarGrid2D.new()
	var n := int(HALF / CELL)
	g.region = Rect2i(-n, -n, n * 2, n * 2)
	g.cell_size = Vector2(CELL, CELL)
	g.offset = Vector2(CELL / 2.0, CELL / 2.0)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	# los interiores no se recorren: se bloquea la huella completa bajo los techos
	for b in l.boxes:
		if b.c.y - b.s.y / 2.0 > 2.4 and b.m != "roof":
			continue
		_block(g, Rect2(b.c.x - b.s.x / 2.0, b.c.z - b.s.z / 2.0, b.s.x, b.s.z).grow(margin))
	for p in l.props:
		var r: float = (p.s * 1.3 if p.t == "rock" else (0.5 if p.t in ["barrel", "crate"] else 0.3)) + margin
		_block(g, Rect2(p.p.x - r, p.p.z - r, r * 2, r * 2))
	var bd: Rect2 = l.bounds
	for x in range(-n, n):
		for z in range(-n, n):
			if not bd.grow(-3.0).has_point(Vector2(x, z) * CELL + Vector2.ONE):
				g.set_point_solid(Vector2i(x, z))
	return g

static func _block(g: AStarGrid2D, r: Rect2) -> void:
	var a := Vector2i((r.position / CELL).floor())
	var b := Vector2i((r.end / CELL).ceil())
	var rr := Rect2i(a, b - a).intersection(g.region)
	if rr.has_area():
		g.fill_solid_region(rr)

static func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))

static func path(g: AStarGrid2D, from: Vector3, to: Vector3) -> PackedVector2Array:
	var a := nearest_free(g, cell_of(from))
	var b := nearest_free(g, cell_of(to))
	return g.get_point_path(a, b, true)

static func nearest_free(g: AStarGrid2D, c: Vector2i) -> Vector2i:
	c = c.clamp(g.region.position, g.region.end - Vector2i.ONE)
	for r in 12:
		for x in range(-r, r + 1):
			for z in range(-r, r + 1):
				var q := c + Vector2i(x, z)
				if maxi(absi(x), absi(z)) == r and g.is_in_boundsv(q) and not g.is_point_solid(q):
					return q
	return c
