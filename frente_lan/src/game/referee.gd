class_name Referee
extends RefCounted
## Única autoridad de la partida; corre solo en el anfitrión.
## NO simula física ni dibuja: recibe pedidos, valida y emite eventos. Por eso es liviano.
## Todo evento sale por `event(nombre, args)` y se reenvía igual a todos los teléfonos.

signal event(name: String, args: Array)

const RESPAWN := 4.0
const VEHICLE_RESPAWN := 15.0
const USE_RANGE := 7.0
const NAMES: Array[String] = ["Cóndor", "Puma", "Zorro", "Yacaré", "Halcón", "Ñandú", "Jaguar", "Cobra", "Lince", "Tero", "Búho", "Toro", "Lobo", "Águila", "Pirincho", "Carpincho"]

var layout := {}
var map_id := 0
var host_id := 1
var combatants := 12
var score_limit := 40
var time_limit := 600.0
var time_left := 600.0
var score := [0, 0]
var over := false
var soldiers := {} ## id -> {owner, team, name, bot, hp, alive, respawn, seat, pos, yaw, kills, deaths}
var vehicles := {} ## id -> {type, hp, alive, driver, owner, pos, yaw, home, home_yaw, respawn}
var budgets := {}  ## peer -> bots que puede simular
var states := {}   ## id -> último estado crudo (para retransmitir)
var _seen := {}    ## id -> tiempo del último estado aceptado
var _used := {}    ## "tirador:arma" -> disparos en esta vida (armas con reserva)
var _rate := {}    ## "tirador:arma" -> {tokens, t}
var _spawn_i := [0, 0]
var clock := 0.0

func _emit(n: String, args: Array) -> void:
	event.emit(n, args)

func start_match(p_map: int) -> void:
	map_id = p_map
	layout = MapLayout.make(p_map)
	score = [0, 0]
	time_left = time_limit
	over = false
	states.clear()
	_seen.clear()
	_rate.clear()
	_used.clear()
	vehicles.clear()
	var vid := Catalog.VEHICLE_ID_BASE
	for v in layout.vehicles:
		vehicles[vid] = {"type": v.type, "hp": Catalog.VEHICLES[v.type].hp, "alive": true, "driver": 0, "owner": host_id,
			"pos": v.pos, "yaw": v.yaw, "home": v.pos, "home_yaw": v.yaw, "respawn": 0.0}
		vid += 1
	for id in soldiers:
		soldiers[id].merge({"kills": 0, "deaths": 0}, true)
		_place(id)
	for e in full_state():
		_emit(e[0], e[1])

## Lo mismo que recibe quien entra tarde: una foto completa como lista de eventos.
func full_state() -> Array:
	var out := [["match", [map_id, time_left, score.duplicate(), score_limit, over]]]
	for id in soldiers:
		out.append(["soldier", _soldier_args(id)])
	for id in vehicles:
		var v: Dictionary = vehicles[id]
		out.append(["vehicle", [id, v.type, v.owner, v.driver, v.hp, v.alive, v.pos, v.yaw]])
	return out

func _soldier_args(id: int) -> Array:
	var s: Dictionary = soldiers[id]
	return [id, s.owner, s.team, s.name, s.bot, s.alive, s.hp, s.pos, s.yaw, s.kills, s.deaths, s.seat]

# --- Jugadores y bots -------------------------------------------------------

func add_human(peer: int, pname: String, budget: int) -> int:
	budgets[peer] = clampi(budget, 0, 16)
	var id := _add(peer, pname, false)
	balance()
	return id

func remove_peer(peer: int) -> void:
	budgets.erase(peer)
	for id in soldiers.keys():
		if soldiers[id].owner == peer and not soldiers[id].bot:
			_remove(id)
	balance() # los bots de ese teléfono pasan a otros

func _add(owner: int, pname: String, bot: bool) -> int:
	var n := [0, 0]
	var humans := [0, 0]
	for s in soldiers.values():
		n[s.team] += 1
		if not s.bot:
			humans[s.team] += 1
	var cmp: Array = n if bot else humans
	var id := 1
	while soldiers.has(id):
		id += 1
	if id >= Catalog.VEHICLE_ID_BASE:
		return 0
	soldiers[id] = {"owner": owner, "team": 0 if cmp[0] <= cmp[1] else 1, "name": pname, "bot": bot, "hp": Catalog.SOLDIER_HP,
		"alive": true, "respawn": 0.0, "seat": 0, "pos": Vector3.ZERO, "yaw": 0.0, "kills": 0, "deaths": 0}
	_place(id)
	_emit("soldier", _soldier_args(id))
	return id

func _remove(id: int) -> void:
	if soldiers[id].seat != 0:
		_leave(id)
	soldiers.erase(id)
	states.erase(id)
	_emit("remove", [id])

func humans_count() -> int:
	return soldiers.values().filter(func(s): return not s.bot).size()

func balance() -> void:
	if budgets.is_empty():
		return
	var want := Capacity.bot_count(combatants, humans_count(), budgets.values())
	var bots := soldiers.keys().filter(func(i): return soldiers[i].bot)
	while bots.size() > want:
		# sacar del equipo más numeroso
		var n := [0, 0]
		for s in soldiers.values():
			n[s.team] += 1
		var big := 0 if n[0] >= n[1] else 1
		var pick: int = bots[-1]
		for b in bots:
			if soldiers[b].team == big:
				pick = b
		bots.erase(pick)
		_remove(pick)
	while bots.size() < want:
		var nb := _add(host_id, NAMES[bots.size() % NAMES.size()], true)
		if nb == 0:
			break
		bots.append(nb)
	# reparto de carga entre teléfonos, moviendo lo mínimo
	var share := Capacity.assign_bots(bots.size(), budgets, host_id)
	var pending := []
	for b in bots:
		var o: int = soldiers[b].owner
		if share.get(o, 0) > 0:
			share[o] -= 1
		else:
			pending.append(b)
	for b in pending:
		for p in share:
			if share[p] > 0:
				share[p] -= 1
				soldiers[b].owner = p
				var seat: int = soldiers[b].seat
				if seat != 0:
					vehicles[seat].owner = p
				_emit("owner", [b, p, seat])
				break

func _place(id: int) -> void:
	var s: Dictionary = soldiers[id]
	if layout.is_empty():
		return
	var pts: Array = layout.spawns[s.team]
	_spawn_i[s.team] = (_spawn_i[s.team] + 1) % pts.size()
	s.merge({"pos": pts[_spawn_i[s.team]], "yaw": PI if s.team == 0 else 0.0, "hp": Catalog.SOLDIER_HP, "alive": true, "seat": 0}, true)
	states.erase(id)
	_seen[id] = clock
	for k in Catalog.CRAZY:
		_used.erase("%d:%s" % [id, k])

# --- Reloj ------------------------------------------------------------------

func tick(dt: float) -> void:
	clock += dt
	if over:
		return
	time_left -= dt
	for id in soldiers:
		var s: Dictionary = soldiers[id]
		if not s.alive:
			s.respawn -= dt
			if s.respawn <= 0.0:
				_place(id)
				_emit("spawn", [id, s.pos, s.yaw])
	for id in vehicles:
		var v: Dictionary = vehicles[id]
		if not v.alive:
			v.respawn -= dt
			if v.respawn <= 0.0:
				v.merge({"alive": true, "hp": Catalog.VEHICLES[v.type].hp, "pos": v.home, "yaw": v.home_yaw, "driver": 0, "owner": host_id}, true)
				states.erase(id)
				_seen[id] = clock
				_emit("vehicle", [id, v.type, v.owner, 0, v.hp, true, v.pos, v.yaw])
	if time_left <= 0.0 or score[0] >= score_limit or score[1] >= score_limit:
		over = true
		_emit("over", [-1 if score[0] == score[1] else (0 if score[0] > score[1] else 1)])

# --- Validación de pedidos --------------------------------------------------

func accept_state(peer: int, id: int, pos: Vector3) -> bool:
	var e: Dictionary = soldiers.get(id, vehicles.get(id, {}))
	if e.is_empty() or e.owner != peer or not e.alive:
		return false
	# anti-teletransporte: nadie supera la velocidad máxima de su modelo (con margen por lag)
	var vmax := 22.0
	if id >= Catalog.VEHICLE_ID_BASE:
		vmax = float(Catalog.VEHICLES[e.type].speed) * 1.8
	elif e.seat != 0:
		vmax = float(Catalog.VEHICLES[vehicles[e.seat].type].speed) * 1.8
	var since: float = clock - float(_seen.get(id, clock - 1.0))
	if e.pos.distance_to(pos) > vmax * minf(since, 2.0) + 6.0:
		return false
	e.pos = pos
	_seen[id] = clock
	return true

func _can_fire(peer: int, src: int, weapon: String) -> bool:
	var s: Dictionary = soldiers.get(src, {})
	if s.is_empty() or s.owner != peer or not s.alive or over or not Catalog.WEAPONS.has(weapon):
		return false
	if s.seat == 0:
		return weapon in Catalog.INFANTRY
	return weapon == "ram" or weapon in Catalog.VEHICLES[vehicles[s.seat].type].weapons

func _origin(src: int) -> Vector3:
	var s: Dictionary = soldiers[src]
	return vehicles[s.seat].pos if s.seat != 0 else s.pos

## Cubeta de fichas por tirador y arma: tolera ráfagas por lag pero no cadencia imposible.
func _rate_ok(src: int, weapon: String, n := 1) -> bool:
	var w: Dictionary = Catalog.WEAPONS[weapon]
	var units: int = w.pellets * w.get("pierce", 1) # impactos posibles por disparo
	var per_s: float = w.rof * units * 1.15
	var cap: float = maxf(units * 2.0, per_s * 0.6)
	var k := "%d:%s" % [src, weapon]
	var r: Dictionary = _rate.get(k, {"tokens": cap, "t": clock})
	r.tokens = minf(cap, r.tokens + (clock - r.t) * per_s)
	r.t = clock
	var ok: bool = r.tokens >= n
	if ok and w.has("reserve"):
		var used: float = _used.get(k, 0.0) + float(n) / (units if w.kind == "ray" else 1)
		ok = used <= w.reserve + 0.01
		if ok:
			_used[k] = used
	if ok:
		r.tokens -= n
	_rate[k] = r
	return ok

func request_hit(peer: int, src: int, weapon: String, target: int, zone := 0, count := 1) -> bool:
	if not _can_fire(peer, src, weapon) or Catalog.WEAPONS[weapon].kind == "proj":
		return false
	var w: Dictionary = Catalog.WEAPONS[weapon]
	if count < 1 or count > w.pellets:
		return false
	var t: Dictionary = soldiers.get(target, vehicles.get(target, {}))
	if t.is_empty() or not t.alive or _origin(src).distance_to(t.pos) > w.range + (4.0 if w.kind != "ray" else 12.0):
		return false
	if not _rate_ok(src, weapon, count):
		return false
	var at: Vector3 = t.pos
	var dmg := Ballistics.damage(w, _origin(src).distance_to(at), zone if target < Catalog.VEHICLE_ID_BASE else 0) * count
	if target >= Catalog.VEHICLE_ID_BASE:
		dmg *= Catalog.VEHICLES[t.type].armor
	var ok := _damage(target, dmg, src, weapon)
	if ok and w.has("slow") and target < Catalog.VEHICLE_ID_BASE:
		_emit("slow", [target, w.slow])
	if ok and w.kind == "arc":
		_chain(src, weapon, target, at)
	return ok

## El arco salta a los dos enemigos más cercanos al primero, con la mitad del daño.
func _chain(src: int, weapon: String, first: int, at: Vector3) -> void:
	var near := []
	for id in soldiers:
		var o: Dictionary = soldiers[id]
		if id != first and o.alive and o.seat == 0 and o.team != soldiers[src].team and o.pos.distance_to(at) < 9.0:
			near.append([o.pos.distance_to(at), id])
	near.sort()
	for n in near.slice(0, 2):
		_emit("arc", [at, soldiers[n[1]].pos, weapon])
		_damage(n[1], Catalog.WEAPONS[weapon].dmg * 0.5, src, weapon)

func _shots(src: int, weapon: String) -> int:
	return _rate.get("%d:%s:launch" % [src, weapon], {"shots": 0}).shots

## Sol Verde: descargas a quien está cerca de la esfera mientras vuela.
func request_zap(peer: int, src: int, weapon: String, target: int, orb: Vector3) -> bool:
	var s: Dictionary = soldiers.get(src, {})
	var t: Dictionary = soldiers.get(target, {})
	var w: Dictionary = Catalog.WEAPONS.get(weapon, {})
	if s.is_empty() or s.owner != peer or t.is_empty() or not t.alive or t.seat != 0 or over or not w.has("aura") or not orb.is_finite():
		return false
	if _shots(src, weapon) <= 0 or t.pos.distance_to(orb) > w.aura + 4.0:
		return false
	var k := "%d:zap:%d" % [src, target]
	if clock - _rate.get(k, {"t": -9.0}).t < 0.4:
		return false
	_rate[k] = {"t": clock}
	_emit("arc", [orb, t.pos, weapon])
	return _damage(target, 30.0, src, weapon)

func request_hole(peer: int, src: int, weapon: String, pos: Vector3) -> bool:
	var s: Dictionary = soldiers.get(src, {})
	var w: Dictionary = Catalog.WEAPONS.get(weapon, {})
	if s.is_empty() or s.owner != peer or over or not w.has("hold") or not pos.is_finite() or _shots(src, weapon) <= 0:
		return false
	var k := "%d:singularity" % src # una singularidad por disparo
	if clock - _rate.get(k, {"t": -9.0}).t < w.hold:
		return false
	_rate[k] = {"t": clock}
	_emit("hole", [pos, w.radius * 1.6, w.hold])
	return true

func request_explosion(peer: int, src: int, weapon: String, pos: Vector3) -> bool:
	# el proyectil puede llegar después de morir o bajarse: se exige dueño, no estar vivo
	var s: Dictionary = soldiers.get(src, {})
	if s.is_empty() or s.owner != peer or over or not pos.is_finite():
		return false
	var w: Dictionary = Catalog.WEAPONS.get(weapon, {})
	if w.get("kind", "") != "proj" or not _rate.has("%d:%s:launch" % [src, weapon]):
		return false
	var key := "%d:%s:launch" % [src, weapon]
	if _rate[key].shots <= 0 or _rate[key].from.distance_to(pos) > w.range + 40.0:
		return false
	_rate[key].shots -= 1
	_emit("boom", [pos, w.radius, weapon])
	for id in soldiers.keys() + vehicles.keys():
		var t: Dictionary = soldiers.get(id, vehicles.get(id, {}))
		if not t.alive or (id < Catalog.VEHICLE_ID_BASE and t.seat != 0 and not Catalog.VEHICLES[vehicles[t.seat].type].remote):
			continue
		var d: float = maxf(0.0, t.pos.distance_to(pos) - (2.0 if id >= Catalog.VEHICLE_ID_BASE else 0.5))
		if d < w.radius:
			_damage(id, w.dmg * (1.0 - 0.7 * d / w.radius), src, weapon)
	return true

func request_launch(peer: int, src: int, weapon: String) -> bool:
	if not _can_fire(peer, src, weapon) or Catalog.WEAPONS[weapon].kind != "proj" or not _rate_ok(src, weapon):
		return false
	var key := "%d:%s:launch" % [src, weapon]
	_rate[key] = {"shots": _rate.get(key, {"shots": 0}).shots + 1, "from": _origin(src)}
	return true

func _team_of(id: int) -> int:
	if id < Catalog.VEHICLE_ID_BASE:
		return soldiers[id].team
	return soldiers[vehicles[id].driver].team if vehicles[id].driver != 0 else -1

func _damage(target: int, dmg: float, src: int, weapon: String) -> bool:
	if src != 0 and soldiers.has(src) and _team_of(target) == soldiers[src].team:
		var own_ride: bool = soldiers[src].seat == target
		if src != target and not own_ride: # sin fuego amigo
			return false
	var t: Dictionary = soldiers.get(target, vehicles.get(target, {}))
	t.hp = maxi(0, int(t.hp - roundf(dmg)))
	_emit("hp", [target, t.hp, src])
	if t.hp <= 0:
		if target >= Catalog.VEHICLE_ID_BASE:
			_destroy(target, src, weapon)
		else:
			_kill(target, src, weapon)
	return true

func _kill(id: int, src: int, weapon: String) -> void:
	var s: Dictionary = soldiers[id]
	if not s.alive:
		return
	if s.seat != 0:
		_leave(id)
	s.merge({"alive": false, "hp": 0, "respawn": RESPAWN}, true)
	s.deaths += 1
	if soldiers.has(src) and soldiers[src].team != s.team:
		soldiers[src].kills += 1
		score[soldiers[src].team] += 1
	_emit("died", [id, src, weapon, score.duplicate()])

func _destroy(vid: int, src: int, weapon: String) -> void:
	var v: Dictionary = vehicles[vid]
	if not v.alive:
		return
	var d: int = v.driver
	var remote: bool = Catalog.VEHICLES[v.type].remote
	if d != 0:
		_leave(d)
	v.merge({"alive": false, "hp": 0, "respawn": VEHICLE_RESPAWN}, true)
	_emit("destroyed", [vid])
	if d != 0 and not remote:
		_kill(d, src, weapon)

func request_crash(peer: int, vid: int) -> void:
	var v: Dictionary = vehicles.get(vid, {})
	if not v.is_empty() and v.alive and v.driver != 0 and v.owner == peer:
		_destroy(vid, v.driver, "ram")

# --- Subir y bajar ----------------------------------------------------------

func request_seat(peer: int, sid: int, vid: int) -> bool:
	var s: Dictionary = soldiers.get(sid, {})
	if s.is_empty() or s.owner != peer or not s.alive or over:
		return false
	if vid == 0:
		if s.seat == 0:
			return false
		_leave(sid)
		return true
	var v: Dictionary = vehicles.get(vid, {})
	if s.seat != 0 or v.is_empty() or not v.alive or v.driver != 0 or s.pos.distance_to(v.pos) > USE_RANGE + 3.0:
		return false
	s.seat = vid
	v.driver = sid
	v.owner = peer
	_emit("seat", [sid, vid, peer, v.pos])
	return true

func _leave(sid: int) -> void:
	var s: Dictionary = soldiers[sid]
	var v: Dictionary = vehicles[s.seat]
	var vid: int = s.seat
	v.driver = 0
	s.seat = 0
	if not Catalog.VEHICLES[v.type].remote:
		s.pos = v.pos + Basis(Vector3.UP, v.yaw) * Vector3(Catalog.VEHICLES[v.type].size.x * 0.5 + 1.2, 0.3, 0)
	_seen[sid] = clock
	_emit("unseat", [sid, vid, s.pos])
