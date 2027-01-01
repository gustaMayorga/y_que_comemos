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
	ok(hits <= 4, "cadencia limitada (%d)" % hits)
	r.soldiers[foe].pos = Vector3(0, 0, 500)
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
		var at: Vector3 = r._origin(me) + Vector3(9, 0, 0)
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
