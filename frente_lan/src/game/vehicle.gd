class_name Vehicle
extends CharacterBody3D
## Vehículo arcade. Lo simula el teléfono del conductor; los demás interpolan.
## Todos se manejan igual: joystick = mover, mirada = apuntar. El avión vuela hacia donde se mira.

var id := 0
var type := "buggy"
var spec := {}
var owner_peer := 0
var driver := 0
var alive := true
var hp := 1
var mine := false
var world: Node
var yaw := 0.0
var pitch := 0.0
var roll := 0.0
var speed := 0.0
var turret_yaw := 0.0
var turret_pitch := 0.0
var model: Node3D
var turret: Node3D
var barrel: Node3D
var spinners: Array[Node3D] = []
var wheels: Array[Node3D] = []
var shape: CollisionShape3D
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _rot_to := Vector3.ZERO
var _k := 1.0
var _ram_cd := 0.0
var _motor: AudioStreamPlayer3D

func setup(w: Node, a: Array) -> void:
	world = w
	id = a[0]
	type = a[1]
	spec = Catalog.VEHICLES[type]
	set_meta("eid", id)
	collision_layer = 4
	collision_mask = 1 | 4
	shape = CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = spec.size
	shape.shape = b
	shape.position.y = spec.size.y / 2.0 + 0.15
	add_child(shape)
	model = Node3D.new()
	add_child(model)
	VehicleModel.build(self)
	apply_state(a)

func apply_state(a: Array) -> void:
	set_owner_peer(a[2])
	driver = a[3]
	hp = a[4]
	alive = a[5]
	position = a[6]
	_from = position
	_to = position
	yaw = a[7]
	pitch = 0.0
	roll = 0.0
	_rot_to = Vector3(yaw, 0, 0)
	speed = 0.0
	velocity = Vector3.ZERO
	turret_yaw = yaw
	rotation = Vector3(0, yaw, 0)
	refresh()

func set_owner_peer(p: int) -> void:
	owner_peer = p
	mine = p == Net.my_id()
	_from = position
	_to = position
	_k = 1.0

func refresh() -> void:
	visible = alive
	shape.disabled = not alive

func push_state(p: Vector3, r: Vector3) -> void:
	_from = position
	_to = p
	_rot_to = r
	_k = 0.0

func step_remote(dt: float) -> void:
	if driver == 0:
		return
	_k = minf(_k + dt * Net.params.get("snapshot_hz", 20) * 0.85, 1.25)
	position = _from.lerp(_to, _k)
	speed = (_to - _from).length() * 15.0
	yaw = lerp_angle(yaw, _rot_to.x, minf(1.0, dt * 12))
	pitch = lerp_angle(pitch, _rot_to.y, minf(1.0, dt * 12))
	turret_yaw = lerp_angle(turret_yaw, _rot_to.z, minf(1.0, dt * 12))
	rotation = Vector3(pitch, yaw, 0)

func step_mine(dt: float) -> void:
	var s: Soldier = world.soldiers.get(driver)
	var c := s.ctl if s and s.alive else PlayerControl.new()
	_ram_cd -= dt
	if s == null:
		# sin conductor: se detiene; las aeronaves bajan
		speed = move_toward(speed, 0.0, dt * 12)
		if position.y > 0.15:
			velocity = Vector3(velocity.x * 0.98, maxf(velocity.y - 9.0 * dt, -12.0), velocity.z * 0.98)
			move_and_slide()
		elif velocity.length() > 0.1 and spec.model == "ground":
			velocity = velocity.move_toward(Vector3.ZERO, dt * 20)
			move_and_slide()
		position.y = maxf(position.y, 0.1)
		return
	match spec.model:
		"ground": _ground(c, dt)
		"hover": _hover(c, dt)
		"plane": _plane(c, dt)
	rotation = Vector3(pitch, yaw, roll)
	turret_yaw = rotate_toward(turret_yaw, c.yaw, dt * (1.6 if type == "tank" else 7.0))
	turret_pitch = clampf(c.pitch, -0.25, 0.5) if spec.model == "ground" else c.pitch
	_ram()

func _ground(c: PlayerControl, dt: float) -> void:
	var target: float = c.move.y * spec.speed * (1.0 if c.move.y > 0 else 0.5)
	speed = move_toward(speed, target, dt * (spec.accel if absf(target) > absf(speed) else spec.accel * 2.0))
	var steer: float = clampf(absf(speed) / 6.0, 0.35 if type == "tank" else 0.0, 1.0) * (-1.0 if speed < -0.5 else 1.0)
	yaw = wrapf(yaw - c.move.x * spec.turn * steer * dt, -PI, PI)
	var f := Basis(Vector3.UP, yaw) * Vector3.FORWARD
	velocity = Vector3(f.x * speed, velocity.y - 15.0 * dt if position.y > 0.12 else 0.0, f.z * speed)
	move_and_slide()
	if get_slide_collision_count() > 0 and is_on_wall():
		speed = move_toward(speed, 0.0, dt * 50)
	position.y = maxf(position.y, 0.1)
	var b: Rect2 = world.layout.bounds
	position.x = clampf(position.x, b.position.x + 3, b.end.x - 3)
	position.z = clampf(position.z, b.position.y + 3, b.end.y - 3)
	roll = lerpf(roll, c.move.x * speed * 0.003, dt * 5)

func _hover(c: PlayerControl, dt: float) -> void:
	yaw = rotate_toward(yaw, c.yaw, spec.turn * dt)
	var b := Basis(Vector3.UP, yaw)
	var want: Vector3 = b * Vector3(c.move.x, 0, -c.move.y) * spec.speed
	want.y = c.lift * spec.speed * 0.45
	velocity = velocity.move_toward(want, dt * spec.accel)
	move_and_slide()
	_air_limits(2.0)
	var local := b.inverse() * velocity
	pitch = lerpf(pitch, local.z / spec.speed * 0.3, dt * 4)
	roll = lerpf(roll, -local.x / spec.speed * 0.3, dt * 4)
	speed = velocity.length()

func _plane(c: PlayerControl, dt: float) -> void:
	# acelerador: joystick adelante/atrás; sin tocar mantiene crucero en vuelo
	var air := position.y > 0.6
	var cruise: float = spec.speed * 0.7 if air else 0.0
	var target: float = cruise + c.move.y * (spec.speed - cruise if c.move.y > 0 else cruise * 0.55)
	speed = move_toward(speed, target, dt * spec.accel)
	var auth := clampf((speed - 12.0) / 14.0, 0.0, 1.0)
	var dy := wrapf(c.yaw - yaw, -PI, PI)
	var turn: float = clampf(dy * 2.0, -1.0, 1.0) * spec.turn * (auth if air else clampf(speed / 15.0, 0, 1) * 0.6)
	yaw = wrapf(yaw + turn * dt, -PI, PI)
	var want_pitch := clampf(c.pitch + c.lift * 0.5, -0.9, 0.8)
	if not air:
		want_pitch = maxf(want_pitch, 0.0)
	pitch = move_toward(pitch, want_pitch * auth, dt * 1.1)
	roll = lerpf(roll, clampf(turn / spec.turn, -1, 1) * 1.1 if air else 0.0, dt * 3)
	var f := Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3.FORWARD
	velocity = f * speed + Vector3.DOWN * (1.0 - auth) * (9.0 if air else 0.0)
	var impact := speed
	move_and_slide()
	if get_slide_collision_count() > 0:
		var n := get_slide_collision(0).get_normal()
		if impact > 16.0 and (absf(n.y) < 0.7 or pitch < -0.25):
			world.crash(self)
			return
		if n.y < 0.7:
			speed *= 0.5
	_air_limits(0.0)

func _air_limits(_m: float) -> void:
	position = position.clamp(Vector3(-420, 0.1, -420), Vector3(420, 140, 420))

func _ram() -> void:
	if _ram_cd > 0.0 or absf(speed) < 7.0 or type == "drone":
		return
	var me: Soldier = world.soldiers[driver]
	for o: Soldier in world.soldiers.values():
		if o.alive and o.team != me.team and o.visible:
			var l := global_transform.affine_inverse() * o.position
			if absf(l.x) < spec.size.x / 2 + 0.5 and absf(l.z) < spec.size.z / 2 + 0.7 and absf(l.y) < 2.5:
				_ram_cd = 0.3
				Net.ask("hit", [driver, "ram", o.id, 0, 1])
				return

func _motor_sound() -> void:
	if driver == 0 or not alive:
		if _motor and _motor.playing:
			_motor.stop()
		return
	if _motor == null:
		_motor = AudioStreamPlayer3D.new()
		_motor.stream = Look.loop({"heli": "rotor", "plane": "prop", "drone": "drone"}.get(type, "engine"))
		_motor.unit_size = {"drone": 4.0, "buggy": 7.0}.get(type, 13.0)
		_motor.max_distance = 300.0
		_motor.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
		add_child(_motor)
	_motor.pitch_scale = (0.75 if type == "tank" else 1.0) * (0.75 + clampf(absf(speed) / spec.speed, 0, 1) * 0.75)
	if not _motor.playing:
		_motor.play()

func muzzle() -> Vector3:
	return barrel.global_position if barrel else global_position + Vector3.UP

func _process(dt: float) -> void:
	_motor_sound()
	if not visible:
		return
	if turret:
		turret.rotation.y = turret_yaw - yaw
		if barrel:
			barrel.get_parent().rotation.x = turret_pitch
	if driver != 0 or position.y > 0.5:
		for s in spinners:
			s.rotate_object_local(Vector3.UP, dt * 38.0)
	for w in wheels:
		w.rotate_object_local(Vector3.UP, speed * dt * 2.0)
