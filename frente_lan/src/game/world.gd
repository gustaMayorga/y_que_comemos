class_name World
extends Node3D
## Una partida vista desde un teléfono: arma el mapa, simula lo propio, interpola lo ajeno.

signal feed(text: String, color: Color)
signal hit_marker(kill: bool)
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
var _map_node: Node3D
var _view: Node3D
var _view_key := ""
var _kick := 0.0
var _shake := 0.0
var _dead_cam := Vector3.ZERO
var stats := {"fired": 0, "deaths": 0, "seats": {}, "max_ms": 0.0}

func _ready() -> void:
	cam = Camera3D.new()
	cam.far = 900.0
	cam.near = 0.06
	cam.position = Vector3(0, 40, 120)
	add_child(cam)
	_view = Node3D.new()
	cam.add_child(_view)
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
			fx.boom(a[0], a[1])
			_shake = maxf(_shake, clampf(1.0 - cam.position.distance_to(a[0]) / 45.0, 0, 1))
		"launch":
			if soldiers.has(a[0]) and not soldiers[a[0]].mine:
				_spawn_shot(a[0], a[1], a[2], a[3], false)
		"over":
			over = true
			finished.emit(a[0])

var _pending_seats := []

func _on_hp(id: int, hp: int, src: int) -> void:
	var e = entity(id)
	if e == null:
		return
	e.hp = hp
	if me and src == me.id and id != me.id:
		hit_marker.emit(hp <= 0)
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
	var w: Dictionary = Catalog.WEAPONS[k]
	var origin := s.eye()
	var muzzle := origin + Basis(Vector3.UP, s.ctl.yaw) * Vector3(0.16, -0.14, -0.9)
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
	var spread: float = w.spread * (0.45 if s.ctl.aim else 1.0)
	if s == me:
		_kick = minf(_kick + 0.05 + w.dmg * 0.0008, 0.16)
		if not v:
			s.ctl.pitch = minf(s.ctl.pitch + 0.004 + w.dmg * 0.00022, 1.4)
	if w.kind == "proj":
		Net.ask("launch", [s.id, k, muzzle, dir])
		_spawn_shot(s.id, k, muzzle, dir, true)
		return
	var end := Vector3.ZERO
	for i in w.pellets:
		var d := (dir + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * spread).normalized()
		end = origin + d * w.range
		var q := PhysicsRayQueryParameters3D.create(origin, end, 7, _mask_out(s))
		var r := get_world_3d().direct_space_state.intersect_ray(q)
		if not r.is_empty():
			end = r.position
			var id: int = r.collider.get_meta("eid", 0)
			if id:
				Net.ask("hit", [s.id, k, id])
			fx.spark(end, r.normal, id != 0)
	fx.shot(k, muzzle, end, s == me)
	Net.send_shot(s.id, Catalog.weapon_index(k), muzzle, end)

func _on_shot(src: int, widx: int, from: Vector3, to: Vector3) -> void:
	var k := Catalog.weapon_key(widx)
	if k != "" and soldiers.has(src):
		if k in Catalog.INFANTRY:
			soldiers[src].set_weapon(k)
		fx.shot(k, from, to, false)

func _spawn_shot(src: int, k: String, p: Vector3, d: Vector3, mine: bool) -> void:
	var w: Dictionary = Catalog.WEAPONS[k]
	var n := Look.part(self, Look.cyl(0.02, 0.11, 0.6, 8), Look.mat(Color(1.0, 0.62, 0.25), 0.5, 0.0, 2.5), p)
	var vel: Vector3 = d * w.speed
	if k == "bomb" and vehicles.has(soldiers[src].seat):
		vel += vehicles[soldiers[src].seat].velocity
	_shots.append({"node": n, "v": vel, "g": w.gravity, "src": src, "k": k, "mine": mine, "left": w.range, "ex": _mask_out(soldiers[src])})
	fx.shot(k, p, p, src == (me.id if me else 0))

func _step_shots(dt: float) -> void:
	for sh in _shots.duplicate():
		var a: Vector3 = sh.node.position
		sh.v.y -= sh.g * dt
		var b: Vector3 = a + sh.v * dt
		var q := PhysicsRayQueryParameters3D.create(a, b, 7, sh.ex)
		var r := get_world_3d().direct_space_state.intersect_ray(q)
		sh.left -= a.distance_to(b)
		if r.is_empty() and sh.left > 0.0:
			sh.node.position = b
			if sh.v.length() > 1.0 and absf(sh.v.normalized().y) < 0.99:
				sh.node.look_at(b + sh.v)
				sh.node.rotate_object_local(Vector3.RIGHT, -PI / 2)
			continue
		if sh.mine:
			Net.ask("boom", [sh.src, sh.k, b if r.is_empty() else r.position])
		sh.node.queue_free()
		_shots.erase(sh)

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
	if me.ctl.aim and me.alive:
		want_fov /= Catalog.WEAPONS[me.current_weapon()].zoom
	cam.fov = lerpf(cam.fov, want_fov, minf(1.0, dt * 12))
	me.body.visible = not (me.alive and me.seat == 0)
	if _shake > 0.0:
		cam.h_offset = randf_range(-1, 1) * _shake * 0.12
		cam.v_offset = randf_range(-1, 1) * _shake * 0.12

func _first_person(dt: float) -> void:
	if _view_key != me.wkey:
		_view_key = me.wkey
		for c in _view.get_children():
			c.queue_free()
		_view.add_child(Look.weapon(me.wkey))
		var sleeve := Look.mat(Color(0.33, 0.35, 0.27), 0.95)
		Look.part(_view, Look.box(Vector3(0.08, 0.08, 0.42)), sleeve, Vector3(0.05, -0.14, 0.24), Vector3(12, 14, 0))
		if me.wkey != "pistol":
			Look.part(_view, Look.box(Vector3(0.08, 0.08, 0.5)), sleeve, Vector3(-0.1, -0.13, -0.02), Vector3(12, -24, 0))
	_view.visible = not (me.ctl.aim and me.wkey == "sniper")
	var base := Vector3(0.0, -0.095, -0.34) if me.ctl.aim else Vector3(0.19, -0.19, -0.42)
	var bob := clampf(Vector2(me.velocity.x, me.velocity.z).length() / 6.0, 0, 1) * (0.2 if me.ctl.aim else 1.0)
	var t := Time.get_ticks_msec() * 0.009
	base += Vector3(sin(t) * 0.008, -absf(cos(t)) * 0.010, 0) * bob + Vector3(0, 0, _kick)
	if me.reload_t > 0.0:
		base.y -= 0.16
	_view.position = _view.position.lerp(base, minf(1.0, dt * 16))
	_view.rotation.x = _kick * 0.7 + (-0.5 if me.reload_t > 0.0 else 0.0)
