class_name BotBrain
## Bot: piensa 5 veces por segundo (desfasado) y escribe un PlayerControl, igual que un humano.
## Maneja todo el arsenal: a pie, terrestres, helicóptero, avión y dron.

var s: Soldier
var path := PackedVector2Array()
var pi := 0
var target := 0
var sees := false
var skill := 0.5
var prefer := "" ## fuerza un tipo de vehículo (pruebas)
var _think := 0.0
var _repath := 0.0
var _stuck := 0.0
var _last := Vector3.ZERO
var _goal := Vector3.ZERO
var _ride_want := 0
var _ride_cd := 0.0
var _strafe := 1.0
var _err := Vector2.ZERO
var _away := 0.0

func _init(p: Soldier) -> void:
	s = p
	skill = randf_range(0.3, 0.9)
	_think = randf() * 0.2
	reset()

func reset() -> void:
	path = PackedVector2Array()
	target = 0
	_repath = 0.0
	_last = s.position
	_ride_cd = randf_range(0.0, 8.0)
	_ride_want = 0
	s.set_weapon(Catalog.CRAZY.pick_random() if randf() < 0.3 else ["rifle", "rifle", "rifle", "smg", "smg", "lmg", "shotgun", "sniper", "pistol", "rocket"].pick_random())

func think(dt: float) -> void:
	_repath -= dt
	_ride_cd -= dt
	_away -= dt
	_think -= dt
	var w = s.world
	if _think <= 0.0:
		_think = 0.2
		_pick_target(w)
		_err = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * (1.1 - skill) * 0.05
		if randf() < 0.1:
			_strafe = -_strafe
	var t: Node3D = w.entity(target) if target else null
	if s.seat != 0:
		_drive(w, w.vehicles[s.seat], t, dt)
	else:
		_foot(w, t, dt)

func _pick_target(w) -> void:
	var best := INF
	target = 0
	var from: Vector3 = _eye(w)
	for o: Soldier in w.soldiers.values():
		if o.team == s.team or not o.alive:
			continue
		var d := from.distance_squared_to(w.pos_of(o))
		if d < best:
			best = d
			target = o.id if o.visible else o.seat
	sees = false
	if target and best < 130.0 * 130.0:
		sees = w.line_clear(from, _center(w.entity(target)), s, target)

func _eye(w) -> Vector3:
	return w.vehicles[s.seat].position + Vector3(0, 2.2, 0) if s.seat != 0 else s.eye()

func _center(n: Node3D) -> Vector3:
	return n.position + Vector3(0, 1.0, 0)

func _aim(from: Vector3, to: Vector3, dt: float, rate := 6.0) -> float:
	var d := to - from
	var y := atan2(-d.x, -d.z) + _err.x
	var p := atan2(d.y, Vector2(d.x, d.z).length()) + _err.y
	s.ctl.yaw = rotate_toward(s.ctl.yaw, y, dt * rate)
	s.ctl.pitch = move_toward(s.ctl.pitch, clampf(p, -1.3, 1.3), dt * rate)
	return absf(wrapf(s.ctl.yaw - y, -PI, PI)) + absf(s.ctl.pitch - p)

## Sigue el camino y devuelve la dirección deseada en el plano.
func _follow(w, grid: AStarGrid2D, goal: Vector3, pos: Vector3, reach: float, dt: float) -> Vector3:
	if (pos - _last).length() < 0.8 * dt:
		_stuck += dt
	else:
		_stuck = maxf(0.0, _stuck - dt * 2)
	_last = pos
	if (_repath <= 0.0 or pi >= path.size() or _stuck > 1.2) and w.path_ticket():
		path = MapLayout.path(grid, pos, goal)
		pi = 1 if path.size() > 1 else 0
		_repath = randf_range(2.5, 4.0)
		if _stuck > 1.2:
			_stuck = 0.0
			_goal = Vector3.ZERO
	while pi < path.size() and Vector2(pos.x, pos.z).distance_to(path[pi]) < reach:
		pi += 1
	if pi >= path.size():
		return Vector3.ZERO
	return Vector3(path[pi].x - pos.x, 0, path[pi].y - pos.z).normalized()

func _objective(w, t: Node3D) -> Vector3:
	if t and t.position.y < 3.0:
		return t.position
	if _goal == Vector3.ZERO or _goal.distance_to(s.position) < 8.0:
		_goal = Vector3(randf_range(-70, 70), 0, randf_range(-80, 80))
	return _goal

func _foot(w, t: Node3D, dt: float) -> void:
	var c := s.ctl
	c.fire = false
	c.jump = false
	c.aim = false
	if prefer != "" and _ride_want == 0:
		_ride_want = w.free_vehicle_near(s, 400.0, prefer)
	elif prefer == "" and _ride_cd <= 0.0 and not sees:
		_ride_cd = 6.0
		if randf() < 0.45:
			_ride_want = w.random_vehicle_near(s, 95.0)
	var goal := _objective(w, t)
	if _ride_want:
		var v: Vehicle = w.vehicles[_ride_want]
		if not v.alive or v.driver != 0:
			_ride_want = 0
		else:
			goal = v.position
			if s.position.distance_to(v.position) < Referee.USE_RANGE - 1.0:
				Net.ask("seat", [s.id, _ride_want])
				_ride_want = 0
				return
	var dir := _follow(w, w.nav_foot, goal, s.position, 1.3, dt)
	var wp: Dictionary = Catalog.WEAPONS[s.wkey]
	if t and sees:
		var dist := s.position.distance_to(t.position)
		var off := _aim(s.eye(), Ballistics.solve(wp, s.eye(), _center(t), _velocity(t)), dt, 3.0 + skill * 4.0)
		var far := minf(wp.range, {"shotgun": 30.0, "thunder": 22.0, "smg": 70.0, "pistol": 50.0, "chicken": 32.0, "hole": 45.0}.get(s.wkey, 130.0))
		c.aim = dist > 25.0 and wp.kind == "ray"
		c.fire = off < 0.12 and dist < far and (not wp.has("radius") or wp.radius < 3.0 or dist > wp.radius + 4.0)
		if c.fire and wp.auto and dist > 35.0 and wp.kind == "ray": # ráfagas cortas a distancia
			c.fire = fmod(Time.get_ticks_msec() * 0.001 + s.id, 0.9) < 0.45
		if dist < far * 0.5 and wp.kind != "melee":
			dir = Basis(Vector3.UP, s.ctl.yaw) * Vector3(_strafe, 0, 0.0)
	elif dir != Vector3.ZERO:
		_aim(s.eye(), s.eye() + dir * 10.0, dt)
	_steer_foot(dir)

func _velocity(t: Node3D) -> Vector3:
	return t.vel_est if t is Soldier else (t.velocity if t.mine else -t.basis.z * t.speed)

func _steer_foot(dir: Vector3) -> void:
	var l := Basis(Vector3.UP, -s.ctl.yaw) * dir
	s.ctl.move = Vector2(l.x, -l.z)

func _drive(w, v: Vehicle, t: Node3D, dt: float) -> void:
	var c := s.ctl
	c.fire = false
	c.lift = 0.0
	c.move = Vector2.ZERO
	var aim_off := 9.0
	var to := t.position if t else Vector3(0, 0, 0)
	var flat := Vector2(to.x - v.position.x, to.z - v.position.z).length()
	match v.spec.model:
		"ground":
			var dir := _follow(w, w.nav_car, _objective(w, t), v.position, 3.5, dt)
			if dir != Vector3.ZERO and not (sees and flat < 35.0 and v.type == "tank"):
				var dy := wrapf(atan2(-dir.x, -dir.z) - v.yaw, -PI, PI)
				c.move = Vector2(clampf(-dy * 2.0, -1, 1), 0.25 if absf(dy) > 0.9 else (0.8 if _stuck < 0.8 else -0.7))
			if t and sees:
				aim_off = _aim(v.position + Vector3.UP * 1.9, Ballistics.solve(Catalog.WEAPONS[s.current_weapon()], v.position + Vector3.UP * 1.9, _center(t), _velocity(t)), dt, 3.0)
				s.vslot = 1 if v.type == "tank" and flat < 18.0 else 0
			c.fire = aim_off < 0.1 and absf(wrapf(v.turret_yaw - c.yaw, -PI, PI)) < 0.08
		"hover":
			var h := 9.0 if v.type == "drone" else 24.0
			c.lift = clampf((h - v.position.y) * 0.3, -1, 1)
			if t:
				aim_off = _aim(v.muzzle(), Ballistics.solve(Catalog.WEAPONS[s.current_weapon()], v.muzzle(), _center(t), _velocity(t)), dt, 2.5)
				c.move = Vector2(_strafe * 0.4, clampf((flat - 38.0) / 15.0, -0.6, 0.9)) if v.position.y > h * 0.5 else Vector2.ZERO
				s.vslot = 0 if flat < 60.0 else 1
			c.fire = sees and aim_off < 0.1
		"plane":
			c.move.y = 1.0
			if v.position.y < 16.0 or v.speed < 32.0:
				c.pitch = move_toward(c.pitch, 0.35 if v.speed > 30.0 else 0.0, dt)
				if v.position.y < 2.0:
					c.yaw = PI if s.team == 0 else 0.0 # derecho por la pista
			elif _away > 0.0 or t == null or v.position.length() > 300.0:
				if v.position.length() > 220.0:
					_away = 0.0
				if _away <= 0.0:
					_aim(v.position, Vector3(0, 70, 0), dt, 1.5)
				else:
					c.pitch = move_toward(c.pitch, 0.25, dt)
			else:
				aim_off = _aim(v.position, _center(t), dt, 2.0)
				s.vslot = 0
				if flat < 55.0 or v.position.y < 24.0:
					_away = 4.5
				c.fire = sees and aim_off < 0.12
