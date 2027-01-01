class_name Soldier
extends CharacterBody3D
## Soldado. Si `mine`, este teléfono lo simula (jugador o bot). Si no, solo interpola.

const SPEED := 6.2
const EYE := 1.62
var id := 0
var owner_peer := 0
var team := 0
var pname := ""
var bot := false
var mine := false
var alive := true
var hp := 100
var seat := 0
var kills := 0
var deaths := 0
var ctl := PlayerControl.new()
var brain: BotBrain = null
var world: Node
var wkey := "rifle"
var vslot := 0
var ammo := {}
var cool := 0.0
var reload_t := 0.0
var body: Node3D
var legs: Array[Node3D] = []
var arms: Node3D
var gun: Node3D
var shape: CollisionShape3D
var tag: Label3D
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _rot_to := Vector3.ZERO
var _k := 1.0
var _walk := 0.0
var _last := Vector3.ZERO
var _fired := false

func setup(w: Node, a: Array) -> void:
	world = w
	id = a[0]
	team = a[2]
	pname = a[3]
	bot = a[4]
	kills = a[9]
	deaths = a[10]
	collision_layer = 2
	collision_mask = 1 | 4
	set_meta("eid", id)
	shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.8
	shape.shape = cap
	shape.position.y = 0.9
	add_child(shape)
	_build()
	set_owner_peer(a[1])
	hp = a[6]
	spawn(a[7], a[8])
	if not a[5]:
		die()

func set_owner_peer(p: int) -> void:
	owner_peer = p
	mine = p == Net.my_id()
	brain = BotBrain.new(self) if mine and bot else null
	_to = position
	_from = position
	_k = 1.0

func is_local_player() -> bool:
	return mine and not bot

func _build() -> void:
	body = Node3D.new()
	add_child(body)
	var cloth := Look.surface(Color(0.33, 0.35, 0.27) if team == 0 else Color(0.45, 0.38, 0.27), 1.2, 0.95, 0.0, 0.3)
	var vest := Look.mat(Color(0.16, 0.18, 0.15))
	var tc := Look.mat(Look.team_color(team), 0.7)
	var skin := Look.mat(Color(0.72, 0.53, 0.40))
	var boot := Look.mat(Color(0.10, 0.09, 0.08))
	Look.part(body, Look.box(Vector3(0.44, 0.58, 0.26)), cloth, Vector3(0, 1.14, 0))
	Look.part(body, Look.box(Vector3(0.48, 0.42, 0.34)), vest, Vector3(0, 1.17, 0))
	Look.part(body, Look.box(Vector3(0.34, 0.40, 0.16)), tc, Vector3(0, 1.18, 0.24)) # mochila con color de equipo
	Look.part(body, Look.ball(0.135), skin, Vector3(0, 1.58, -0.01))
	Look.part(body, Look.ball(0.175), vest, Vector3(0, 1.645, 0.015))
	Look.part(body, Look.box(Vector3(0.26, 0.05, 0.05)), tc, Vector3(0, 1.64, -0.155))
	for sx in [-1.0, 1.0]:
		var hip := Node3D.new()
		hip.position = Vector3(sx * 0.12, 0.88, 0)
		body.add_child(hip)
		Look.part(hip, Look.box(Vector3(0.18, 0.76, 0.2)), cloth, Vector3(0, -0.38, 0))
		Look.part(hip, Look.box(Vector3(0.18, 0.14, 0.32)), boot, Vector3(0, -0.81, -0.04))
		legs.append(hip)
	arms = Node3D.new()
	arms.position = Vector3(0, 1.38, 0)
	body.add_child(arms)
	Look.part(arms, Look.box(Vector3(0.13, 0.13, 0.5)), cloth, Vector3(0.24, -0.09, -0.2), Vector3(8, 12, 0))
	Look.part(arms, Look.box(Vector3(0.13, 0.13, 0.56)), cloth, Vector3(-0.19, -0.1, -0.26), Vector3(8, -28, 0))
	tag = Label3D.new()
	tag.text = pname
	tag.modulate = Look.team_color(team).lightened(0.35)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.pixel_size = 0.006
	tag.outline_size = 8
	tag.position.y = 2.1
	add_child(tag)
	_show_gun()

func _show_gun() -> void:
	if gun:
		gun.queue_free()
	gun = Look.weapon(wkey)
	gun.position = Vector3(0.14, -0.03, -0.44)
	arms.add_child(gun)

func set_weapon(k: String) -> void:
	if k != wkey:
		wkey = k
		reload_t = 0.0
		cool = 0.25
		_show_gun()

func spawn(p: Vector3, yaw: float) -> void:
	alive = true
	hp = Catalog.SOLDIER_HP
	seat = 0
	ammo.clear()
	reload_t = 0.0
	position = p
	_from = p
	_to = p
	_last = p
	velocity = Vector3.ZERO
	ctl.yaw = yaw
	ctl.pitch = 0.0
	body.rotation = Vector3(0, yaw, 0)
	refresh()
	if brain:
		brain.reset()

func die() -> void:
	alive = false
	hp = 0
	refresh()

func refresh() -> void:
	var riding: bool = seat != 0 and not Catalog.VEHICLES[world.vehicles[seat].type].remote
	visible = not riding
	shape.disabled = riding or not alive
	tag.visible = alive and not is_local_player() and team == world.my_team()
	body.rotation.x = 0.0 if alive else -PI / 2.0
	body.position.y = 0.0 if alive else 0.25

func push_state(p: Vector3, rot: Vector3) -> void:
	_from = position
	_to = p
	_rot_to = rot
	_k = 0.0

func aim_dir() -> Vector3:
	return Basis.from_euler(Vector3(ctl.pitch, ctl.yaw, 0)) * Vector3.FORWARD

func eye() -> Vector3:
	return position + Vector3(0, EYE, 0)

func step_remote(dt: float) -> void:
	if seat == 0 or visible:
		_k = minf(_k + dt * Net.params.get("snapshot_hz", 20) * 0.85, 1.25)
		position = _from.lerp(_to, _k)
		ctl.yaw = lerp_angle(ctl.yaw, _rot_to.x, minf(1.0, dt * 14))
		ctl.pitch = lerpf(ctl.pitch, _rot_to.y, minf(1.0, dt * 14))

func step_mine(dt: float) -> void:
	if brain and alive:
		brain.think(dt)
	if not alive:
		return
	if seat == 0:
		var dir := Basis(Vector3.UP, ctl.yaw) * Vector3(ctl.move.x, 0, -ctl.move.y)
		var sp := SPEED * (0.55 if ctl.aim else 1.0)
		velocity.x = move_toward(velocity.x, dir.x * sp, dt * 45)
		velocity.z = move_toward(velocity.z, dir.z * sp, dt * 45)
		if is_on_floor():
			velocity.y = 5.4 if ctl.jump else -0.5
		else:
			velocity.y -= 15.0 * dt
		move_and_slide()
		var b: Rect2 = world.layout.bounds
		position.x = clampf(position.x, b.position.x + 1, b.end.x - 1)
		position.z = clampf(position.z, b.position.y + 1, b.end.y - 1)
		if position.y < -1.0:
			position.y = 0.1
	_weapons(dt)

func current_weapon() -> String:
	if seat == 0:
		return wkey
	var ws: Array = Catalog.VEHICLES[world.vehicles[seat].type].weapons
	return ws[vslot % ws.size()]

func next_weapon() -> void:
	if seat != 0:
		vslot += 1
		cool = maxf(cool, 0.2)
	else:
		set_weapon(Catalog.INFANTRY[(Catalog.INFANTRY.find(wkey) + 1) % Catalog.INFANTRY.size()])

func ammo_left() -> int:
	var k := current_weapon()
	return ammo.get(k, Catalog.WEAPONS[k].mag)

func reload() -> void:
	var w: Dictionary = Catalog.WEAPONS[current_weapon()]
	if reload_t <= 0.0 and ammo_left() < w.mag:
		reload_t = w.reload

func _weapons(dt: float) -> void:
	cool -= dt
	var k := current_weapon()
	var w: Dictionary = Catalog.WEAPONS[k]
	if reload_t > 0.0:
		reload_t -= dt
		if reload_t <= 0.0:
			ammo[k] = w.mag
		return
	var pull: bool = ctl.fire and (w.auto or not _fired or bot)
	_fired = ctl.fire
	if not pull or cool > 0.0:
		return
	if ammo_left() <= 0:
		reload()
		return
	cool = 1.0 / w.rof
	ammo[k] = ammo_left() - 1
	world.fire(self, k)
	if ammo[k] <= 0:
		reload()

func _process(dt: float) -> void:
	if not visible:
		return
	if alive:
		body.rotation.y = ctl.yaw
		arms.rotation.x = ctl.pitch
	var v := (position - _last).length() / maxf(dt, 0.001)
	_last = _last.lerp(position, 1.0) if v < 40 else position
	_walk += v * dt * 2.6
	var sw := sin(_walk) * clampf(v / 5.0, 0.0, 1.0) * 0.7 if alive else 0.0
	legs[0].rotation.x = sw
	legs[1].rotation.x = -sw
