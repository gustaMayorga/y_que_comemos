extends SceneTree
## Tests de reglas puras, sin pantalla ni red. Cada test nombra el requisito que cubre.
## Uso: godot --headless --path . -s tests/run_tests.gd

var fails := 0
var checks := 0
var evs := []

func ok(c: bool, what: String) -> void:
	checks += 1
	if not c:
		fails += 1
		printerr("  FALLA: ", what)

func _init() -> void:
	for m in get_method_list():
		if m.name.begins_with("test_"):
			print("· ", m.name)
			call(m.name)
	print("%d comprobaciones, %d fallas" % [checks, fails])
	quit(1 if fails else 0)

func _ref(budgets := {1: 8}, combatants := 8) -> Referee:
	evs = []
	var r := Referee.new()
	r.combatants = combatants
	r.event.connect(func(n, a): evs.append([n, a]))
	r.start_match(0)
	for p in budgets:
		r.add_human(p, "J%d" % p, budgets[p])
	return r

func _human(r: Referee, peer: int) -> int:
	for id in r.soldiers:
		if r.soldiers[id].owner == peer and not r.soldiers[id].bot:
			return id
	return 0

func _veh(r: Referee, t: String) -> int:
	for id in r.vehicles:
		if r.vehicles[id].type == t:
			return id
	return 0

func _foe(r: Referee, id: int) -> int:
	for o in r.soldiers:
		if r.soldiers[o].team != r.soldiers[id].team:
			return o
	return 0

# REQ-001-3 / REQ-001-4
func test_eleccion() -> void:
	var a := {"id": "a", "score": 900}
	var b := {"id": "b", "score": 1500}
	var c := {"id": "c", "score": 1500}
	ok(Election.pick([a, b, c]).id == "b", "gana el más potente, desempata el id")
	for perm in [[a, c, b], [c, b, a], [b, a, c]]:
		ok(Election.pick(perm).id == "b", "el orden de llegada no cambia el resultado")
	ok(Election.pick([a, c]).id == "c", "si cae el elegido, sigue el próximo")

# REQ-001-6
func test_paquetes_invalidos() -> void:
	for s in ["", "x", "{", "[]", "{}", '{"app":"otra"}', '{"app":"frente-lan","id":5,"name":"a"}', '{"app":"frente-lan","id":"a","name":"b","v":"1","score":1,"port":1,"free":1}']:
		ok(Discovery.parse(s.to_utf8_buffer()).is_empty(), "rechaza: " + s)
	var big := PackedByteArray()
	big.resize(5000)
	big.fill(123)
	ok(Discovery.parse(big).is_empty(), "rechaza gigantes")
	var good := Discovery.parse('{"app":"frente-lan","id":"a","name":"nombre larguísimo de verdad","v":1,"score":999999999,"port":70000,"free":1,"state":"lobby"}'.to_utf8_buffer())
	ok(good.name.length() == 16 and good.score == 99999 and good.port == 65535, "recorta valores")
	ok(Discovery.is_private("192.168.43.1") and Discovery.is_private("172.20.10.2") and not Discovery.is_private("8.8.8.8") and not Discovery.is_private("fe80::1"), "solo red local")

# REQ-002-2 / REQ-002-3
func test_capacidad() -> void:
	var prev := Capacity.host_params(1, 6000)
	for s in range(50, 6000, 50):
		var p := Capacity.host_params(s, 6000)
		ok(p.max_players >= prev.max_players and p.combatants >= prev.combatants, "más potencia nunca da menos (%d)" % s)
		ok(p.max_players >= 2 and p.max_players <= 16 and p.combatants <= 32 and p.combatants >= p.max_players, "límites (%d)" % s)
		prev = p
	ok(Capacity.host_params(5000, 2000).max_players <= 6, "poca memoria limita jugadores")
	ok(Capacity.graphics_tier(3000, 2000) == 1 and Capacity.graphics_tier(3000, 8000) == 3, "nivel gráfico inicial")

# REQ-003-2 / REQ-003-3
func test_reparto_bots() -> void:
	var s := Capacity.assign_bots(12, {1: 8, 2: 8, 3: 2}, 1)
	ok(s[1] + s[2] + s[3] == 12, "no se pierde ninguno")
	ok(s[2] > s[1] and s[1] > s[3], "el anfitrión carga menos que un par igual; el débil, menos aún")
	s = Capacity.assign_bots(22, {1: 16, 2: 4, 3: 2}, 1)
	ok(s == {1: 16, 2: 4, 3: 2}, "nadie pasa su presupuesto")
	ok(Capacity.bot_count(32, 2, [3, 4]) == 7, "nunca supera la suma de presupuestos")

# REQ-003-2 / REQ-003-4
func test_bots_completan_y_migran() -> void:
	var r := _ref({1: 8, 2: 8}, 10)
	ok(r.soldiers.size() == 10 and r.humans_count() == 2, "completa hasta 10")
	var t := [0, 0]
	for s in r.soldiers.values():
		t[s.team] += 1
	ok(t == [5, 5], "equipos parejos %s" % [t])
	r.add_human(3, "J3", 4)
	ok(r.soldiers.size() == 10 and r.humans_count() == 3, "un humano reemplaza a un bot")
	r.remove_peer(2)
	ok(r.soldiers.values().filter(func(s): return s.owner == 2).is_empty(), "al irse un teléfono sus bots pasan a otro")
	ok(r.soldiers.size() == 10, "se vuelve a completar")

# REQ-003-1
func test_wire() -> void:
	var b := StreamPeerBuffer.new()
	Wire.write(b, 7, Vector3(-129.33, 80.5, 400.01), 3.1, -1.2, 0.5, 9)
	Wire.write(b, 120, Vector3.ZERO, 0, 0, 0, 0)
	ok(b.data_array.size() == Wire.SIZE * 2, "14 bytes por entidad")
	var l := Wire.read_all(b.data_array)
	ok(l[0].id == 7 and l[0].flags == 9 and l[0].pos.distance_to(Vector3(-129.33, 80.5, 400.01)) < 0.05 and absf(l[0].rot.x - 3.1) < 0.001, "ida y vuelta")
	ok(Wire.read_all(PackedByteArray([1, 2, 3])).is_empty(), "rechaza basura")
	ok(Wire.SIZE * 48 < 1200, "48 entidades entran en un paquete")

# REQ-003-5
func test_arbitro_rechaza_trampas() -> void:
	var r := _ref({1: 4, 2: 0}, 6)
	var me := _human(r, 2)
	var foe := _foe(r, me)
	r.soldiers[foe].pos = r.soldiers[me].pos + Vector3(10, 0, 0)
	ok(not r.request_hit(1, me, "rifle", foe), "no se dispara por otro")
	ok(not r.request_hit(2, me, "cannon", foe), "no se usa un arma que no se tiene")
	ok(not r.request_explosion(2, me, "rocket", r.soldiers[foe].pos), "explosión sin lanzamiento")
	var hits := 0
	for i in 50:
		if r.request_hit(2, me, "pistol", foe):
			hits += 1
	ok(hits <= 5, "cadencia limitada (%d)" % hits)
	r.soldiers[foe].pos = Vector3(0, 0, 900)
	r.clock += 5
	ok(not r.request_hit(2, me, "pistol", foe), "fuera de alcance")
	r.clock += 0.05
	r._seen[me] = r.clock - 0.05
	ok(not r.accept_state(2, me, r.soldiers[me].pos + Vector3(60, 0, 0)), "teletransporte")
	ok(r.accept_state(2, me, r.soldiers[me].pos + Vector3(0.3, 0, 0)), "movimiento normal")
	ok(not r.accept_state(1, me, r.soldiers[me].pos), "no se mueve lo ajeno")

# REQ-004-1 / REQ-004-4
func test_combate_y_reaparicion() -> void:
	var r := _ref({1: 8}, 6)
	var me := _human(r, 1)
	var foe := _foe(r, me)
	r.soldiers[foe].pos = r.soldiers[me].pos + Vector3(5, 0, 0)
	for i in 8:
		r.clock += 0.2
		r.request_hit(1, me, "rifle", foe)
	ok(not r.soldiers[foe].alive and r.score[r.soldiers[me].team] == 1, "baja suma un punto")
	r.tick(Referee.RESPAWN + 0.1)
	ok(r.soldiers[foe].alive and r.soldiers[foe].hp == 100, "reaparece")
	for o in r.soldiers:
		if o != me and r.soldiers[o].team == r.soldiers[me].team:
			r.soldiers[o].pos = r.soldiers[me].pos
			ok(not r.request_hit(1, me, "rifle", o), "sin fuego amigo")
	r.time_left = 0.01
	r.tick(0.1)
	ok(r.over and evs[-1][0] == "over", "termina por tiempo")

# REQ-004-2: todas las armas de infantería y vehículo hacen daño a través del árbitro
func test_todas_las_armas() -> void:
	for k in Catalog.WEAPONS:
		var r := _ref({1: 8}, 6)
		var me := _human(r, 1)
		var foe := _foe(r, me)
		if not k in Catalog.INFANTRY:
			for vid in r.vehicles:
				if k == "ram" or k in Catalog.VEHICLES[r.vehicles[vid].type].weapons:
					r.soldiers[me].pos = r.vehicles[vid].pos
					ok(r.request_seat(1, me, vid), "subir para usar " + k)
					break
		var near: bool = Catalog.WEAPONS[k].range < 9.0
		var at: Vector3 = r._origin(me) + Vector3(2 if near else 9, 0, 0)
		r.soldiers[foe].pos = at
		if Catalog.WEAPONS[k].kind == "proj":
			ok(r.request_launch(1, me, k) and r.request_explosion(1, me, k, at), "lanza " + k)
		else:
			ok(r.request_hit(1, me, k, foe), "impacta " + k)
		ok(r.soldiers[foe].hp < 100, "daña " + k)

# REQ-005-1 / REQ-005-3 / REQ-005-4
func test_vehiculos() -> void:
	for type in Catalog.VEHICLES:
		var r := _ref({1: 8}, 6)
		var me := _human(r, 1)
		var v := _veh(r, type)
		ok(not r.request_seat(1, me, v) or r.soldiers[me].pos.distance_to(r.vehicles[v].pos) < 10, "hay que estar cerca")
		if r.soldiers[me].seat != 0:
			r.request_seat(1, me, 0)
		r.soldiers[me].pos = r.vehicles[v].pos + Vector3(2, 0, 0)
		ok(r.request_seat(1, me, v) and r.vehicles[v].driver == me, "sube a " + type)
		var other := _foe(r, me)
		r.soldiers[other].pos = r.vehicles[v].pos
		ok(not r.request_seat(1, other, v), "asiento ocupado")
		r._damage(v, 99999, other, "cannon")
		ok(not r.vehicles[v].alive, type + " se destruye")
		ok(r.soldiers[me].alive == Catalog.VEHICLES[type].remote, "el piloto del dron sobrevive; el resto no")
		r.tick(Referee.VEHICLE_RESPAWN + 0.1)
		ok(r.vehicles[v].alive and r.vehicles[v].driver == 0, type + " reaparece")

# REQ-006-1 / REQ-006-2 / REQ-006-3
func test_escenarios() -> void:
	ok(Catalog.MAPS.size() >= 2, "al menos dos")
	var hashes := []
	for id in Catalog.MAPS.size():
		var l := MapLayout.make(id)
		ok(hash(var_to_str(l)) == hash(var_to_str(MapLayout.make(id))), "misma semilla, mismo mapa")
		hashes.append(hash(var_to_str(l.boxes)))
		var types := {}
		for v in l.vehicles:
			types[v.type] = true
			for b in l.boxes:
				ok(not AABB(b.c - b.s / 2, b.s).intersects(AABB(v.pos - Vector3(2, 0, 3), Vector3(4, 2, 6))), "%s libre de obstáculos en %s" % [v.type, l.name])
		ok(types.size() == Catalog.VEHICLES.size(), "todos los vehículos en " + l.name)
		for b in l.boxes:
			ok(not l.strip.intersects(Rect2(b.c.x - b.s.x / 2, b.c.z - b.s.z / 2, b.s.x, b.s.z)), "pista despejada en " + l.name)
		for g in [MapLayout.nav(l, 0.5), MapLayout.nav(l, 2.4)]:
			for p in l.spawns[0]:
				ok(MapLayout.path(g, p, l.spawns[1][0]).size() > 20, "hay camino entre bases")
	ok(hashes[0] != hashes[1], "son distintos")

# REQ-002-4
func test_calidad_adaptativa() -> void:
	var q := Quality.new(3)
	for i in 60:
		q.step(25)
	ok(q.tier == 0 and q.scale <= Quality.MIN_SCALE + 0.01, "baja hasta el mínimo si no alcanza")
	q = Quality.new(1)
	for i in 80:
		q.step(60)
	ok(q.tier == 3 and q.scale > 0.99, "sube al máximo si sobra")
	q = Quality.new(2) # el nivel 2 no se sostiene
	var flips := 0
	var last := q.tier
	for i in 400:
		q.step(40 if q.tier >= 2 else 60)
		flips += int(q.tier != last)
		last = q.tier
	ok(flips <= 1 and q.tier == 1, "no oscila (%d cambios)" % flips)

# REQ-008-1 / REQ-008-2 / REQ-008-6
func test_balistica() -> void:
	var w: Dictionary = Catalog.WEAPONS.rifle
	var p := Vector3.ZERO
	var v := Vector3(0, 0, -w.v0)
	var t := 0.0
	while -p.z < 300.0:
		var n := Ballistics.step(p, v, w.drag, 1.0 / 60.0)
		p = n[0]
		v = n[1]
		t += 1.0 / 60.0
	var d := -p.z
	ok(absf(t - Ballistics.flight_time(w, d)) < 0.01, "tiempo de vuelo simulado = fórmula (%.3f s)" % t)
	ok(absf(-p.y - Ballistics.drop(w, d)) < 0.12, "caída a %.0f m: %.2f m" % [d, -p.y])
	ok(v.length() < 700.0 and v.length() > 600.0, "a 300 m conserva %.0f de 900 m/s" % v.length())
	ok(Ballistics.drop(Catalog.WEAPONS.smg, 100) > Ballistics.drop(w, 100) * 3.0, "la 9 mm cae mucho más que la 5,56")
	for k in Catalog.REAL:
		var x: Dictionary = Catalog.WEAPONS[k]
		if x.kind == "ray":
			ok(Ballistics.damage(x, 5, 0) > Ballistics.damage(x, 100, 0), "pierde daño con la distancia: " + k)
	ok(absf(Ballistics.sound_delay(343.0) - 1.0) < 0.001, "a 343 m el sonido tarda 1 s")
	ok(Ballistics.passes_near(Vector3.ZERO, Vector3(0, 0, -100), Vector3(2, 0, -50)).is_equal_approx(Vector3(0, 0, -50)), "punto de paso de la bala")

# REQ-008-3
func test_zonas() -> void:
	ok(Ballistics.zone_at(1.65) == Ballistics.Zone.HEAD and Ballistics.zone_at(1.2) == Ballistics.Zone.TORSO and Ballistics.zone_at(0.4) == Ballistics.Zone.LEGS, "alturas")
	var left := []
	for zone in 3:
		var r := _ref({1: 8}, 6)
		var me := _human(r, 1)
		var foe := _foe(r, me)
		r.soldiers[foe].pos = r.soldiers[me].pos + Vector3(8, 0, 0)
		r.request_hit(1, me, "rifle", foe, zone)
		left.append(r.soldiers[foe].hp)
	ok(left[1] < left[0] and left[0] < left[2], "cabeza > torso > piernas: %s" % [left])

# REQ-008-4 / REQ-008-5
func test_manejo_del_arma() -> void:
	for k in Catalog.REAL:
		var w: Dictionary = Catalog.WEAPONS[k]
		ok(w.ads <= w.spread and w.recoil[0] > 0.0, "apuntar mejora y hay retroceso: " + k)
	var w: Dictionary = Catalog.WEAPONS.rifle
	ok(Ballistics.refill(w, 5, -1) == 31 and Ballistics.refill(w, 0, -1) == 30 and w.reload < w.reload_empty, "recarga táctica 30+1")
	ok(Ballistics.refill(Catalog.WEAPONS.plasma, 10, 20) == 30, "las locas solo cargan lo que queda")

# REQ-008-7
func test_punteria_bots() -> void:
	for k in ["rifle", "sniper", "rocket", "chicken", "plasma"]:
		var w: Dictionary = Catalog.WEAPONS[k]
		var at := Vector3(0, 1, -28)
		var vel := Vector3(4, 0, 0)
		var d := Ballistics.solve(w, Vector3(0, 1.6, 0), at, vel) - Vector3(0, 1.6, 0)
		var p := Vector3(0, 1.6, 0)
		var v: Vector3 = d.normalized() * w.get("v0", w.get("speed", 0.0))
		var best := INF
		for i in 1200:
			if w.kind == "ray":
				var n := Ballistics.step(p, v, w.drag, 0.0025)
				p = n[0]
				v = n[1]
			else:
				v.y -= w.gravity * 0.0025
				p += v * 0.0025
			best = minf(best, p.distance_to(at + vel * (i + 1) * 0.0025))
		ok(best < (1.6 if k in ["rifle", "sniper"] else 1.2), "%s acierta a un blanco en movimiento (error %.2f m)" % [k, best])

# REQ-009-1 / REQ-009-2 / REQ-009-3 / REQ-009-4
func test_armas_locas() -> void:
	ok(Catalog.CRAZY.size() == 9, "son nueve")
	var r := _ref({1: 16}, 12)
	var me := _human(r, 1)
	var foes := r.soldiers.keys().filter(func(i): return r.soldiers[i].team != r.soldiers[me].team)
	for i in foes.size():
		r.soldiers[foes[i]].pos = r.soldiers[me].pos + Vector3(8 + i, 0, 0)
	evs.clear()
	r.request_hit(1, me, "tesla", foes[0])
	var hurt := foes.filter(func(i): return r.soldiers[i].hp < 100)
	ok(hurt.size() == 3 and evs.filter(func(e): return e[0] == "arc").size() == 2, "el Tesla alcanza al blanco y salta a dos (%d)" % hurt.size())
	r.request_hit(1, me, "freeze", foes[1])
	ok(evs.any(func(e): return e[0] == "slow" and e[1][0] == foes[1]), "el Congelador frena")
	ok(not r.request_hole(1, me, "hole", Vector3.ZERO), "no hay agujero negro sin disparo")
	ok(r.request_launch(1, me, "hole") and r.request_hole(1, me, "hole", r.soldiers[foes[0]].pos), "se abre el agujero negro")
	ok(not r.request_hole(1, me, "hole", Vector3.ZERO), "uno por disparo")
	ok(not r.request_zap(1, me, "sun", foes[2], r.soldiers[foes[2]].pos), "sin esfera no hay descarga")
	r.request_launch(1, me, "sun")
	ok(r.request_zap(1, me, "sun", foes[2], r.soldiers[foes[2]].pos) and not r.request_zap(1, me, "sun", foes[2], r.soldiers[foes[2]].pos), "el Sol Verde electrocuta con cadencia limitada")
	var n := 0
	for i in 20:
		r.clock += 5.0
		n += int(r.request_launch(1, me, "sun"))
	ok(n == 1, "dos soles por vida (queda %d)" % n)
	r._kill(me, 0, "rifle")
	r.tick(Referee.RESPAWN + 0.1)
	ok(r.request_launch(1, me, "sun"), "al reaparecer se repone")
	r = _ref({1: 8}, 6)
	me = _human(r, 1)
	var foe := _foe(r, me)
	r.soldiers[foe].pos = r.soldiers[me].pos + Vector3(8, 0, 0)
	ok(not r.request_hit(1, me, "thunder", foe, 0, 21), "no hay más postas que las del cartucho")
	ok(r.request_hit(1, me, "thunder", foe, 0, 20) and not r.soldiers[foe].alive, "Doble Trueno de cerca es letal")

# REQ-010-1
func test_texturas() -> void:
	var n := 0
	for f in DirAccess.get_files_at("res://assets/env"):
		if f.ends_with("_d.jpg"):
			n += 1
			for s in ["_d", "_n", "_o"]:
				var c := ConfigFile.new()
				ok(c.load("res://assets/env/" + f.replace("_d", s) + ".import") == OK and c.get_value("params", "compress/mode") == 2 and c.get_value("params", "mipmaps/generate"), "textura lista para GPU: " + f.replace("_d", s))
	ok(n >= 14, "hay %d materiales fotográficos" % n)

# REQ-010-2 / REQ-010-4
func test_modelos_de_armas() -> void:
	var sk := Rig.skeleton()
	var boxes := {}
	for k in Catalog.INFANTRY:
		var g := GunModel.get_gun(k)
		var tris := 0
		for i in g.mesh.get_surface_count():
			tris += g.mesh.surface_get_array_len(i) / 3
		ok(tris > 150 and tris < 9000, "%s: %d triángulos" % [k, tris])
		var size: Vector3 = g.mesh.get_aabb().size.snappedf(0.001)
		ok(not boxes.has(size), "silueta propia: " + k)
		boxes[size] = true
		ok(absf(-g.mesh.get_aabb().position.z - g.info.muzzle.x) < 0.1, "la boca está en la punta: " + k)
		var miss := Rig.hold(sk, k, Rig.carry(k))
		ok(miss < 0.04, "las manos llegan a %s (faltan %.3f m)" % [k, miss])
	sk.free()

# REQ-010-3
func test_decorado() -> void:
	for id in 2:
		var l := MapLayout.make(id)
		ok(l.deco.size() > 80, "hay detalles")
		for p in l.props:
			if p.t in ["barrel", "crate"]:
				for s in l.spawns[0] + l.spawns[1]:
					ok(s.distance_to(p.p) > 3.0, "zona de aparición libre")
				for v in l.vehicles:
					ok(v.pos.distance_to(p.p) > 5.0, "vehículo libre")
