class_name World
extends Node3D
## Una partida vista desde un teléfono: arma el mapa, simula lo propio, interpola lo ajeno.

signal feed(text: String, color: Color)
signal hit_marker(kill: bool, head: bool)
signal hurt(from: Vector3)
signal finished(team: int)

var layout := {}
var soldiers := {}
var vehicles := {}
var score := [0, 0]
var score_limit := 40
var time_left := 0.0
var over := false
var nav_foot: AStarGrid2D
var nav_car: AStarGrid2D
var me: Soldier = null
var cam: Camera3D
var env: Environment
var sun: DirectionalLight3D
var fx: Fx
var _send_t := 0.0
var _paths := 0
var _shots: Array = [] ## proyectiles en vuelo
var _bullets: Array = [] ## balas que simula este teléfono
var _holes_active := [] ## singularidades: {pos, r, t, node}
var _map_node: Node3D
var _view: Node3D
var _view_key := ""
var _vrig: Skeleton3D
var _vgun: MeshInstance3D
var _vgrip := Transform3D.IDENTITY
var _vsolved := ""
var _vreload := false
var _vpos := Vector3(0.12, -0.2, -0.28)
var _saw_loop: AudioStreamPlayer3D
var _kick := 0.0
var _shake := 0.0
var _dead_cam := Vector3.ZERO
var stats := {"fired": 0, "used": {}, "deaths": 0, "seats": {}, "max_ms": 0.0}

func _ready() -> void:
	cam = Camera3D.new()
	cam.far = 900.0
	cam.near = 0.03
	cam.position = Vector3(0, 40, 120)
	add_child(cam)
	_view = Node3D.new()
	cam.add_child(_view)
	_vgun = MeshInstance3D.new()
	_view.add_child(_vgun)
	fx = Fx.new()
	fx.cam = cam
	add_child(fx)
	Net.game_event.connect(on_event)
	Net.states_in.connect(_on_states)
	Net.shot_in.connect(_on_shot)

func my_team() -> int:
	return me.team if me else -1

func entity(id: int) -> Node3D:
	return soldiers.get(id, vehicles.get(id))

## Posición efectiva: la del vehículo si va adentro.
func pos_of(s: Soldier) -> Vector3:
	return s.position if s.visible else vehicles[s.seat].position

# --- Eventos del anfitrión ----------------------------------------------------

func on_event(n: String, a: Array) -> void:
	match n:
		"match":
			_load(a[0])
			time_left = a[1]
			score = a[2].duplicate()
			score_limit = a[3]
			over = a[4]
		"soldier":
			if soldiers.has(a[0]):
				soldiers[a[0]].free()
			var s := Soldier.new()
			soldiers[a[0]] = s
			add_child(s)
			if a[1] == Net.my_id() and not a[4]:
				me = s
			s.setup(self, a)
			if a[11] != 0:
				_pending_seats.append([a[0], a[11], a[1]])
			for o: Soldier in soldiers.values():
				o.refresh()
		"vehicle":
			if vehicles.has(a[0]):
				vehicles[a[0]].apply_state(a)
			else:
				var v := Vehicle.new()
				vehicles[a[0]] = v
				add_child(v)
				v.setup(self, a)
			for p in _pending_seats.duplicate(): # quien entra tarde recibe soldados antes que vehículos
				if p[1] == a[0]:
					_pending_seats.erase(p)
					on_event("seat", [p[0], p[1], p[2], a[6]])
		"remove":
			if soldiers.has(a[0]):
				if soldiers[a[0]] == me:
					me = null
				soldiers[a[0]].queue_free()
				soldiers.erase(a[0])
		"owner":
			if soldiers.has(a[0]):
				soldiers[a[0]].set_owner_peer(a[1])
			if a[2] != 0 and vehicles.has(a[2]):
				vehicles[a[2]].set_owner_peer(a[1])
		"spawn":
			if soldiers.has(a[0]):
				soldiers[a[0]].spawn(a[1], a[2])
		"hp":
			_on_hp(a[0], a[1], a[2])
		"died":
			_on_died(a)
		"seat":
			var s: Soldier = soldiers.get(a[0])
			var v: Vehicle = vehicles.get(a[1])
			if s and v:
				s.seat = a[1]
				s.vslot = 0
				s.reload_t = 0.0
				v.driver = a[0]
				v.set_owner_peer(a[2])
				if s.mine:
					stats.seats[v.type] = stats.seats.get(v.type, 0) + 1
					s.ctl.yaw = v.yaw
					s.ctl.pitch = 0.0
				s.refresh()
		"unseat":
			var s: Soldier = soldiers.get(a[0])
			if s:
				s.seat = 0
				s.reload_t = 0.0
				s.position = a[2]
				s.push_state(a[2], Vector3(s.ctl.yaw, 0, 0))
				s.velocity = Vector3.ZERO
				s.refresh()
			if vehicles.has(a[1]):
				vehicles[a[1]].driver = 0
		"destroyed":
			var v: Vehicle = vehicles.get(a[0])
			if v:
				fx.boom(v.position + Vector3.UP, 7.0)
				v.alive = false
				v.driver = 0
				v.refresh()
		"boom":
			fx.boom(a[0], a[1], a[2])
			_shake = maxf(_shake, clampf(1.0 - cam.position.distance_to(a[0]) / 45.0, 0, 1))
		"slow":
			if soldiers.has(a[0]):
				soldiers[a[0]].slow_t = a[1]
				fx.emit("frost", soldiers[a[0]].position + Vector3.UP, Vector3.UP)
		"arc":
			fx.arc(a[0] + Vector3.UP * (0.0 if a[2] == "sun" else 1.2), a[1] + Vector3.UP * 1.2, Catalog.WEAPONS[a[2]].color, 0.14)
			fx.sound("tesla", a[1], -4.0)
		"hole":
			_open_hole(a[0], a[1], a[2])
		"launch":
			if soldiers.has(a[0]) and not soldiers[a[0]].mine:
				_spawn_shot(a[0], a[1], a[2], a[3], false)
		"over":
			over = true
			finished.emit(a[0])

var _pending_seats := []
var _last_zone := 0

func _on_hp(id: int, hp: int, src: int) -> void:
	var e = entity(id)
	if e == null:
		return
	e.hp = hp
	if me and src == me.id and id != me.id:
		hit_marker.emit(hp <= 0, _last_zone == Ballistics.Zone.HEAD and id < Catalog.VEHICLE_ID_BASE)
	if me and (id == me.id or (me.seat != 0 and id == me.seat)):
		var from = entity(src)
		hurt.emit(from.position if from else e.position)
		_shake = maxf(_shake, 0.25)

func _on_died(a: Array) -> void:
	var s: Soldier = soldiers.get(a[0])
	var k: Soldier = soldiers.get(a[1])
	score = a[3].duplicate()
	if s == null:
		return
	s.die()
	s.deaths += 1
	if s.mine:
		stats.deaths += 1
	if s == me:
		_dead_cam = cam.position
	if k and k != s:
		if k.team != s.team:
			k.kills += 1
		feed.emit("%s  [%s]  %s" % [k.pname, Catalog.WEAPONS[a[2]].name, s.pname], Look.team_color(k.team).lightened(0.3))
	else:
		feed.emit("%s  ✕" % s.pname, Color.GRAY)

func _load(map_id: int) -> void:
	for d in [soldiers, vehicles]:
		for e in d.values():
			e.queue_free()
		d.clear()
	for sh in _shots:
		sh.node.queue_free()
	_shots.clear()
	_bullets.clear()
	for h in _holes_active:
		h.node.queue_free()
	_holes_active.clear()
	_pending_seats.clear()
	me = null
	if _map_node:
		_map_node.queue_free()
	layout = MapLayout.make(map_id)
	nav_foot = MapLayout.nav(layout, 0.5)
	nav_car = MapLayout.nav(layout, 2.4)
	_map_node = MapBuilder.build(layout)
	add_child(_map_node)
	env = _map_node.get_meta("env")
	sun = _map_node.get_meta("sun")

# --- Simulación -----------------------------------------------------------------

func _physics_process(dt: float) -> void:
	if layout.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	_paths = 2
	if not over:
		time_left = maxf(0.0, time_left - dt)
		for s: Soldier in soldiers.values():
			if s.mine:
				s.step_mine(dt)
			else:
				s.step_remote(dt)
	for v: Vehicle in vehicles.values():
		if v.alive:
			if v.mine:
				v.step_mine(dt)
			else:
				v.step_remote(dt)
	_step_shots(dt)
	_step_bullets(dt)
	_step_holes(dt)
	_send_t += dt
	if _send_t >= 1.0 / Net.params.get("snapshot_hz", 20):
		_send_t = 0.0
		_send()
	stats.max_ms = lerpf(stats.max_ms, (Time.get_ticks_usec() - t0) / 1000.0, 0.02)

func _send() -> void:
	var b := StreamPeerBuffer.new()
	for s: Soldier in soldiers.values():
		if s.mine and s.alive and s.visible:
			Wire.write(b, s.id, s.position, s.ctl.yaw, s.ctl.pitch, 0.0, 0)
	for v: Vehicle in vehicles.values():
		if v.mine and v.alive and v.driver != 0:
			Wire.write(b, v.id, v.position, v.yaw, v.pitch, v.turret_yaw, 0)
	Net.send_states(b.data_array)

func _on_states(list: Array) -> void:
	for st in list:
		var e = entity(st.id)
		if e and not e.mine and e.alive:
			e.push_state(st.pos, st.rot)

## Máximo 2 búsquedas de camino por paso: evita picos de CPU.
func path_ticket() -> bool:
	_paths -= 1
	return _paths >= 0

func line_clear(from: Vector3, to: Vector3, s: Soldier, target: int) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 4, _mask_out(s))
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return r.is_empty() or r.collider.get_meta("eid", 0) == target

func _mask_out(s: Soldier) -> Array[RID]:
	var out: Array[RID] = [s.get_rid()]
	if s.seat != 0:
		out.append(vehicles[s.seat].get_rid())
	return out

## Opción al azar para bots: así aparece todo el arsenal y no solo lo más cercano.
func random_vehicle_near(s: Soldier, r: float) -> int:
	var ids := vehicles.keys().filter(func(i): return vehicles[i].alive and vehicles[i].driver == 0 and vehicles[i].position.distance_to(s.position) < r)
	return ids.pick_random() if not ids.is_empty() else 0

func free_vehicle_near(s: Soldier, r: float, type := "") -> int:
	var best := r
	var id := 0
	for v: Vehicle in vehicles.values():
		if v.alive and v.driver == 0 and (type == "" or v.type == type):
			var d := v.position.distance_to(s.position)
			if d < best:
				best = d
				id = v.id
	return id

func use_pressed() -> void:
	if me and me.alive:
		Net.ask("seat", [me.id, 0 if me.seat != 0 else free_vehicle_near(me, Referee.USE_RANGE)])

func crash(v: Vehicle) -> void:
	Net.ask("crash", [v.id])

# --- Disparos ---------------------------------------------------------------------

func fire(s: Soldier, k: String) -> void:
	stats.fired += 1
	stats.used[k] = stats.used.get(k, 0) + 1
	var w: Dictionary = Catalog.WEAPONS[k]
	var origin := s.eye()
	var muzzle := _view_muzzle() if s == me else s.muzzle()
	var dir := s.aim_dir()
	var v: Vehicle = vehicles.get(s.seat)
	if v:
		muzzle = v.muzzle()
		origin = muzzle
		if s == me: # desde la cámara hacia lo que marca la mira
			dir = (_aim_point() - muzzle).normalized()
		if v.spec.model == "ground": # el cañón dispara hacia donde apunta la torreta
			var f := Basis.from_euler(Vector3(0, v.turret_yaw, 0)) * Vector3.FORWARD
			if f.angle_to(Vector3(dir.x, 0, dir.z)) > 0.15:
				dir = Vector3(f.x, dir.y, f.z).normalized()
		elif v.spec.model == "plane" and k == "mg" and (-v.basis.z).angle_to(dir) > 0.35:
			dir = -v.basis.z
	if k == "bomb":
		dir = Vector3.DOWN
		muzzle = v.position + Vector3(0, -0.6, 0)
	if s == me:
		_kick = minf(_kick + 0.012 + w.recoil[0] * 0.012, 0.09)
		_shake = maxf(_shake, minf(0.35, w.recoil[0] * 0.05))
	var spread := s.spread()
	match w.kind:
		"proj":
			var d := _scatter(dir, spread)
			var start := muzzle if v else origin + d * 0.7 + (muzzle - origin) * 0.3
			Net.ask("launch", [s.id, k, start, d])
			_spawn_shot(s.id, k, start, d, true)
			return
		"ray":
			for i in w.pellets:
				var d := _scatter(dir, spread)
				_bullets.append({"p": origin, "v": d * w.v0, "k": w.drag, "src": s.id, "w": k, "left": w.range, "ex": _mask_out(s), "pierce": w.get("pierce", 1)})
			var end: Vector3 = origin + dir * minf(w.range, 400.0)
			var r := _ray(origin, end, _mask_out(s))
			if not r.is_empty():
				end = r.position
			fx.shot(k, muzzle, end, s == me)
			if not v and w.has("reload_empty"):
				var side := Basis(Vector3.UP, s.ctl.yaw) * Vector3.RIGHT
				fx.casing(muzzle - dir * 0.45 + side * 0.03, side)
			Net.send_shot(s.id, Catalog.weapon_index(k), muzzle, end)
		_:
			_short_range(s, k, w, origin, muzzle, dir)

func _scatter(dir: Vector3, spread: float) -> Vector3:
	var a := randf() * TAU
	var r := spread * sqrt(randf())
	var x := dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized()
	return (dir + (x * cos(a) + x.cross(dir) * sin(a)) * r).normalized()

func _ray(a: Vector3, b: Vector3, ex: Array, mask := 7) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, mask, ex))

## Motosierra, Tesla y Congelador: buscan blancos dentro de un cono corto.
func _short_range(s: Soldier, k: String, w: Dictionary, origin: Vector3, muzzle: Vector3, dir: Vector3) -> void:
	var found := []
	for e in soldiers.values() + vehicles.values():
		if not e.alive or not e.visible or e == s:
			continue
		if e is Soldier and e.team == s.team:
			continue
		if e is Vehicle and (e.driver == 0 or not soldiers.has(e.driver) or soldiers[e.driver].team == s.team):
			continue
		var to: Vector3 = e.position + Vector3.UP * 1.1 - origin
		var reach: float = w.range + (1.5 if e is Vehicle else 0.0)
		if to.length() < reach and dir.angle_to(to) < (0.75 if w.kind == "melee" else 0.28) and line_clear(origin, origin + to, s, e.id):
			found.append([to.length(), e.id, origin + to])
	found.sort()
	var end: Vector3 = muzzle + dir * w.range * 0.6
	for f in found.slice(0, 1 if w.kind != "spray" else 4):
		Net.ask("hit", [s.id, k, f[1], 0, 1])
		end = f[2]
		if w.kind == "melee":
			fx.impact(f[2], -dir, "metal" if f[1] >= Catalog.VEHICLE_ID_BASE else "body")
	if found.is_empty() and w.kind == "melee":
		var r := _ray(origin, origin + dir * w.range, _mask_out(s), 1)
		if not r.is_empty():
			fx.impact(r.position, r.normal, _surface(r))
	fx.shot(k, muzzle, end, s == me)
	Net.send_shot(s.id, Catalog.weapon_index(k), muzzle, end)

func _surface(r: Dictionary) -> String:
	if r.collider is Soldier:
		return "body"
	if r.collider is Vehicle:
		return "metal"
	var l: Array = _map_node.get_meta("surf", [])
	return l[r.shape] if r.shape < l.size() else "wall"

func _step_bullets(dt: float) -> void:
	if _bullets.is_empty():
		return
	var hits := {} # un pedido por blanco, arma y zona: 20 postas no son 20 mensajes
	for i in range(_bullets.size() - 1, -1, -1):
		var b: Dictionary = _bullets[i]
		var n := Ballistics.step(b.p, b.v, b.k, dt)
		var done := false
		var from: Vector3 = b.p
		for _try in b.pierce:
			var r := _ray(from, n[0], b.ex)
			if r.is_empty():
				break
			var id: int = r.collider.get_meta("eid", 0)
			fx.impact(r.position, r.normal, _surface(r), layout.ground if _surface(r) == "ground" else Color(0.66, 0.62, 0.56))
			if id:
				var zone := Ballistics.zone_at(r.position.y - r.collider.position.y) if r.collider is Soldier else 0
				var key := [b.src, b.w, id, zone]
				hits[key] = hits.get(key, 0) + 1
			b.pierce -= 1
			if not r.collider is Soldier or b.pierce <= 0:
				done = true
				break
			b.ex = b.ex + [r.collider.get_rid()]
			from = r.position
		b.left -= b.p.distance_to(n[0])
		b.p = n[0]
		b.v = n[1]
		if done or b.left <= 0.0:
			_bullets.remove_at(i)
	for key in hits:
		if me and key[0] == me.id:
			_last_zone = key[3]
		Net.ask("hit", [key[0], key[1], key[2], key[3], hits[key]])

func _on_shot(src: int, widx: int, from: Vector3, to: Vector3) -> void:
	var k := Catalog.weapon_key(widx)
	if k == "" or not soldiers.has(src):
		return
	var s: Soldier = soldiers[src]
	if k in Catalog.INFANTRY:
		s.set_weapon(k)
	fx.shot(k, from, to, false)
	var w: Dictionary = Catalog.WEAPONS[k]
	if w.kind == "ray" and cam.position.distance_to(to) < 90.0:
		var d := (to - from).normalized()
		var r := _ray(to - d * 0.5, to + d * 0.5, _mask_out(s))
		if not r.is_empty():
			fx.impact(r.position, r.normal, _surface(r), layout.ground if _surface(r) == "ground" else Color(0.66, 0.62, 0.56))

func _spawn_shot(src: int, k: String, p: Vector3, d: Vector3, mine: bool) -> void:
	var w: Dictionary = Catalog.WEAPONS[k]
	var n := ShotModel.build(k, w)
	add_child(n)
	n.position = p
	var vel: Vector3 = d * w.speed
	var s: Soldier = soldiers[src]
	if k == "bomb" and vehicles.has(s.seat):
		vel += vehicles[s.seat].velocity
	if k in Catalog.INFANTRY and not mine:
		s.set_weapon(k)
	_shots.append({"node": n, "v": vel, "g": w.gravity, "src": src, "k": k, "mine": mine, "left": w.range, "ex": _mask_out(s), "fuse": w.get("fuse", 0.0), "zap": 0.0})
	fx.shot(k, p, p, s == me)

func _step_shots(dt: float) -> void:
	for sh in _shots.duplicate():
		var w: Dictionary = Catalog.WEAPONS[sh.k]
		var a: Vector3 = sh.node.position
		sh.v.y -= sh.g * dt
		var b: Vector3 = a + sh.v * dt
		var r := _ray(a, b, sh.ex)
		sh.left -= a.distance_to(b)
		if sh.mine and w.has("aura"):
			sh.zap -= dt
			if sh.zap <= 0.0 and soldiers.has(sh.src):
				sh.zap = 0.2
				var s: Soldier = soldiers[sh.src]
				for o: Soldier in soldiers.values():
					if o.alive and o.visible and o.team != s.team and o.position.distance_to(a) < w.aura and line_clear(a, o.position + Vector3.UP, s, o.id):
						Net.ask("zap", [sh.src, sh.k, o.id, a])
		if sh.fuse > 0.0: # rebota hasta que se acaba la mecha o toca a alguien
			sh.fuse -= dt
			var live: bool = not r.is_empty() and r.collider.get_meta("eid", 0) != 0
			if sh.fuse > 0.0 and not live:
				if not r.is_empty():
					b = r.position + r.normal * 0.15
					sh.v = sh.v.bounce(r.normal) * 0.62
					if sh.v.length() > 2.5:
						fx.sound("chicken", b, -8.0)
				sh.node.position = b
				sh.node.rotate_y(dt * 9.0)
				sh.node.rotation.z = sin(sh.fuse * 24.0) * 0.5
				continue
		elif r.is_empty() and sh.left > 0.0:
			sh.node.position = b
			if sh.v.length() > 1.0 and absf(sh.v.normalized().y) < 0.99:
				sh.node.look_at(b + sh.v)
			continue
		var at: Vector3 = b if r.is_empty() else r.position + r.normal * 0.05
		if sh.mine:
			if w.has("hold"):
				Net.ask("hole", [sh.src, sh.k, at])
				_later_boom(sh.src, sh.k, at, w.hold)
			else:
				Net.ask("boom", [sh.src, sh.k, at])
		sh.node.queue_free()
		_shots.erase(sh)

func _later_boom(src: int, k: String, at: Vector3, secs: float) -> void:
	await get_tree().create_timer(secs).timeout
	if is_inside_tree():
		Net.ask("boom", [src, k, at])

func _open_hole(p: Vector3, r: float, secs: float) -> void:
	var n := ShotModel.singularity()
	add_child(n)
	n.position = p + Vector3.UP * 1.3
	fx.sound("hole", p, 6.0)
	_holes_active.append({"pos": n.position, "r": r, "t": secs, "node": n})

func _step_holes(dt: float) -> void:
	for h in _holes_active.duplicate():
		h.t -= dt
		h.node.rotate_y(dt * 5.0)
		h.node.scale = Vector3.ONE * (1.0 + 0.15 * sin(h.t * 18.0)) * clampf(h.t * 6.0, 0.05, 1.0)
		if h.t <= 0.0:
			h.node.queue_free()
			_holes_active.erase(h)

## Aceleración hacia los agujeros negros cercanos.
func pull_at(p: Vector3) -> Vector3:
	var a := Vector3.ZERO
	for h in _holes_active:
		var d: Vector3 = h.pos - p
		var l := d.length()
		if l < h.r and l > 0.6:
			a += d / l * 85.0 * (1.0 - 0.5 * l / h.r)
	return a

# --- Cámara ------------------------------------------------------------------------

func _aim_point() -> Vector3:
	var f := -cam.global_basis.z
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from + f * 2.0, from + f * 500.0, 7, _mask_out(me))
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return from + f * 500.0 if r.is_empty() else r.position

func _process(dt: float) -> void:
	_kick = move_toward(_kick, 0.0, dt * 0.9)
	_shake = move_toward(_shake, 0.0, dt * 1.6)
	if me == null:
		return
	var want_fov := 72.0
	_view.visible = false
	if not me.alive:
		cam.position = cam.position.lerp(me.position + Vector3(0, 7, 6), dt * 2)
		cam.look_at(me.position + Vector3(0.01, 0.3, 0))
	elif me.seat != 0:
		var v: Vehicle = vehicles[me.seat]
		var rot := Basis.from_euler(Vector3(me.ctl.pitch, me.ctl.yaw, 0))
		var d: float = {"buggy": 7.0, "tank": 10.0, "heli": 12.0, "plane": 14.0, "drone": 3.0}[v.type]
		var focus := v.position + Vector3(0, v.spec.size.y + d * 0.16, 0)
		var at := focus + rot * Vector3(0, 0, d)
		var q := PhysicsRayQueryParameters3D.create(focus, at, 1, _mask_out(me))
		var r := get_world_3d().direct_space_state.intersect_ray(q)
		cam.position = at if r.is_empty() else r.position.lerp(focus, 0.08)
		cam.position.y = maxf(cam.position.y, 0.4)
		cam.basis = rot
		want_fov = 78.0
	else:
		cam.position = me.eye()
		cam.basis = Basis.from_euler(Vector3(me.ctl.pitch, me.ctl.yaw, 0))
		_first_person(dt)
	_saw_sound()
	if me.alive:
		want_fov /= lerpf(1.0, Catalog.WEAPONS[me.current_weapon()].zoom, me.ads if me.seat == 0 else float(me.ctl.aim))
	cam.fov = lerpf(cam.fov, want_fov, minf(1.0, dt * 12))
	me.body.visible = not (me.alive and me.seat == 0)
	if _shake > 0.0:
		cam.h_offset = randf_range(-1, 1) * _shake * 0.12
		cam.v_offset = randf_range(-1, 1) * _shake * 0.12

func _saw_sound() -> void:
	if _saw_loop == null:
		_saw_loop = AudioStreamPlayer3D.new()
		_saw_loop.stream = Look.loop("saw")
		_saw_loop.unit_size = 8.0
		add_child(_saw_loop)
	var who: Soldier = null
	for s: Soldier in soldiers.values():
		if s.alive and s.visible and s.wkey == "saw" and (who == null or s.position.distance_to(cam.position) < who.position.distance_to(cam.position)):
			who = s
	if who:
		_saw_loop.position = who.position + Vector3.UP
		_saw_loop.pitch_scale = 1.35 if who.ctl.fire else 0.7
		if not _saw_loop.playing:
			_saw_loop.play()
	elif _saw_loop.playing:
		_saw_loop.stop()

func _view_muzzle() -> Vector3:
	if me.seat != 0 or not _vgun.mesh:
		return me.muzzle()
	var inf: Vector2 = GunModel.get_gun(me.wkey).info.muzzle
	return _vgun.global_transform * Vector3(0, inf.y, -inf.x)

func _first_person(dt: float) -> void:
	if _vrig == null:
		_vrig = Rig.skeleton()
		_view.add_child(_vrig)
		Rig.skin_mesh(_vrig, "arms.res", me.team).name = "Arms"
		_vrig.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0.03, -1.60, -0.07))
	(_vrig.get_node("Arms") as MeshInstance3D).material_override = Rig.material(me.team)
	var g := GunModel.get_gun(me.wkey)
	if _view_key != me.wkey:
		_view_key = me.wkey
		_vgun.mesh = g.mesh
		_vpos.y = -0.55 # sube desde abajo al cambiar
	var w: Dictionary = Catalog.WEAPONS[me.wkey]
	var ads := smoothstep(0.0, 1.0, me.ads)
	_view.visible = not (me.wkey == "sniper" and me.ads > 0.85)
	var hip := Vector3(0.105, -0.185, -0.27)
	match me.wkey:
		"pistol": hip = Vector3(0.07, -0.16, -0.42)
		"saw": hip = Vector3(0.14, -0.30, -0.36)
		"rocket": hip = Vector3(0.16, -0.20, -0.25)
		"sun": hip = Vector3(0.17, -0.30, -0.34)
		"chicken", "freeze", "hole": hip = Vector3(0.13, -0.24, -0.30)
	var aim := Vector3(0, -g.info.sight, -0.24 if me.wkey != "pistol" else -0.44)
	if w.get("crazy", false) and not me.wkey in ["thunder", "rail"]:
		aim = hip + Vector3(-0.04, 0.015, 0.02)
	var base := hip.lerp(aim, ads)
	var sp := clampf(Vector2(me.velocity.x, me.velocity.z).length() / 6.0, 0, 1)
	var t := Time.get_ticks_msec() * 0.001
	var loose := lerpf(1.0, 0.15, ads)
	base += Vector3(sin(t * 8.5) * 0.010, -absf(cos(t * 8.5)) * 0.011, 0) * sp * loose # paso
	base += Vector3(sin(t * 0.9) * 0.0016, sin(t * 1.7) * 0.0022, 0) * loose # respiración
	base.z += _kick
	var left := Vector3.ZERO
	var tilt := Vector3.ZERO
	if me.reload_t > 0.0:
		var total: float = w.reload_empty if me.ammo_left() == 0 and w.has("reload_empty") else w.reload
		var k := 1.0 - me.reload_t / total
		var in_out := smoothstep(0.0, 0.15, k) * (1.0 - smoothstep(0.85, 1.0, k))
		tilt = Vector3(0.28, 0.12, -0.45) * in_out
		base += Vector3(-0.03, -0.03, 0.02) * in_out
		# la mano izquierda va al cargador, baja, vuelve con otro
		var m: Vector2 = g.info.mag
		var l: Vector2 = g.info.left
		var reach := smoothstep(0.08, 0.2, k) * (1.0 - smoothstep(0.78, 0.92, k))
		left = Vector3(-0.01, m.y - l.y, l.x - m.x) * reach + Vector3(-0.05, -0.28, 0.06) * smoothstep(0.24, 0.40, k) * (1.0 - smoothstep(0.46, 0.62, k))
	_vpos = _vpos.lerp(base, minf(1.0, dt * 22))
	if me.wkey == "saw" and me.ctl.fire:
		_vpos += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.003
	var rot := tilt + Vector3(_kick * 1.1, 0.02 * loose, 0)
	_vgun.transform = Transform3D(Basis.from_euler(rot), _vpos)
	# los brazos acompañan al arma; la pose se recalcula solo al cambiar de arma o recargar
	if _vsolved != me.wkey or left != Vector3.ZERO or _vreload:
		_vgrip = Transform3D(Basis(Vector3.UP, PI), Vector3(0.03, -1.60, -0.07)).affine_inverse() * Transform3D(Basis.IDENTITY, hip)
		Rig.hold(_vrig, me.wkey, _vgrip, _vgrip.basis * left)
		_vsolved = me.wkey
		_vreload = left != Vector3.ZERO
	_vrig.transform = _vgun.transform * _vgrip.affine_inverse()
