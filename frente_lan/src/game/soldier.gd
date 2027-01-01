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
var rig: Skeleton3D
var anim: AnimationPlayer
var gun: MeshInstance3D
var socket: BoneAttachment3D
var prev_key := "pistol"
var stock := {} ## munición de reserva de las armas locas
var ads := 0.0 ## 0 cadera .. 1 apuntando
var slow_t := 0.0
var vel_est := Vector3.ZERO
var recoil := Vector2.ZERO ## retroceso que todavía se puede recuperar
var _spine := []
var _fall: Tween
var shape: CollisionShape3D
var tag: Label3D
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _rot_to := Vector3.ZERO
var _k := 1.0
var _step := 0.0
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
	rig = Rig.skeleton()
	rig.rotation.y = PI # el modelo mira a +Z
	body.add_child(rig)
	var m := Rig.skin_mesh(rig, "body.res", team)
	m.visibility_range_end = 380.0
	anim = AnimationPlayer.new()
	rig.add_child(anim)
	anim.root_node = NodePath("..")
	anim.add_animation_library("", load(Rig.DIR + "anims.res"))
	anim.playback_default_blend_time = 0.18
	for b in ["Bip01 Spine", "Bip01 Spine1", "Bip01 Spine2"]:
		_spine.append(rig.find_bone(b))
	socket = BoneAttachment3D.new()
	rig.add_child(socket)
	socket.bone_name = "Bip01 Spine2"
	gun = MeshInstance3D.new()
	socket.add_child(gun)
	tag = Label3D.new()
	tag.text = pname
	tag.modulate = Look.team_color(team).lightened(0.35)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.pixel_size = 0.005
	tag.outline_size = 8
	tag.position.y = 2.05
	tag.visibility_range_end = 70.0
	add_child(tag)
	_show_gun()

func _show_gun() -> void:
	gun.mesh = GunModel.get_gun(wkey).mesh
	var t := Rig.carry(wkey)
	gun.transform = Rig._rest["Bip01 Spine2"].affine_inverse() * t
	Rig.hold(rig, wkey, t)

func set_weapon(k: String) -> void:
	if k != wkey:
		prev_key = wkey
		wkey = k
		reload_t = 0.0
		cool = 0.35 + Catalog.WEAPONS[k].kg * 0.03
		ads = 0.0
		_show_gun()

func muzzle() -> Vector3:
	var inf: Vector2 = GunModel.get_gun(wkey).info.muzzle
	return gun.global_transform * Vector3(0, inf.y, -inf.x)

func spawn(p: Vector3, yaw: float) -> void:
	alive = true
	hp = Catalog.SOLDIER_HP
	seat = 0
	ammo.clear()
	stock.clear()
	slow_t = 0.0
	recoil = Vector2.ZERO
	reload_t = 0.0
	position = p
	_from = p
	_to = p
	_last = p
	velocity = Vector3.ZERO
	ctl.yaw = yaw
	ctl.pitch = 0.0
	if _fall:
		_fall.kill()
	body.position = Vector3.ZERO
	body.rotation = Vector3(0, yaw, 0)
	refresh()
	if brain:
		brain.reset()

func die() -> void:
	alive = false
	hp = 0
	refresh()
	# caída: cede el peso, gira y queda en el suelo
	anim.play("idle")
	anim.pause()
	if _fall:
		_fall.kill()
	var back := -1.0 if randf() < 0.5 else 1.0
	_fall = create_tween().set_parallel()
	_fall.tween_property(body, "rotation:x", back * PI / 2.0 * 0.97, 0.75).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_fall.tween_property(body, "rotation:z", randf_range(-0.35, 0.35), 0.75)
	_fall.tween_property(body, "position:y", 0.16, 0.75)
	_bend(0.5 * back, 0.0)

func refresh() -> void:
	var riding: bool = seat != 0 and not Catalog.VEHICLES[world.vehicles[seat].type].remote
	visible = not riding
	shape.disabled = riding or not alive
	tag.visible = alive and not is_local_player() and team == world.my_team()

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
		slow_t = maxf(0.0, slow_t - dt)
		var sp: float = SPEED * (0.5 if ctl.aim else 1.0) * (0.4 if slow_t > 0.0 else 1.0) * (1.0 - Catalog.WEAPONS[wkey].kg * 0.022)
		velocity.x = move_toward(velocity.x, dir.x * sp, dt * 45)
		velocity.z = move_toward(velocity.z, dir.z * sp, dt * 45)
		if is_on_floor():
			velocity.y = 5.4 if ctl.jump else -0.5
		else:
			velocity.y -= 15.0 * dt
		velocity += world.pull_at(position + Vector3.UP) * dt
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

## Munición fuera del cargador; -1 = sin límite.
func spare() -> int:
	var w: Dictionary = Catalog.WEAPONS[current_weapon()]
	return stock.get(current_weapon(), w.reserve - w.mag) if w.has("reserve") else -1

func reload() -> void:
	var w: Dictionary = Catalog.WEAPONS[current_weapon()]
	if reload_t <= 0.0 and ammo_left() < w.mag and spare() != 0:
		reload_t = w.reload_empty if ammo_left() == 0 and w.has("reload_empty") else w.reload
		world.fx.sound("reload", position + Vector3.UP * 1.3, -8.0)

func _weapons(dt: float) -> void:
	cool -= dt
	var adt: float = 0.14 + Catalog.WEAPONS[current_weapon()].kg * 0.028
	ads = move_toward(ads, 1.0 if ctl.aim and reload_t <= 0.0 else 0.0, dt / adt)
	# el tirador recupera parte del retroceso al soltar el gatillo
	if not ctl.fire and recoil.length() > 0.0001:
		var back := recoil * minf(1.0, dt * 7.0)
		ctl.pitch -= back.y * 0.75
		ctl.yaw -= back.x * 0.75
		recoil -= back
	var k := current_weapon()
	var w: Dictionary = Catalog.WEAPONS[k]
	if reload_t > 0.0:
		reload_t -= dt
		if reload_t <= 0.0:
			var sp := spare()
			var left := ammo_left()
			ammo[k] = Ballistics.refill(w, left, sp)
			if sp >= 0:
				stock[k] = sp - (ammo[k] - left)
		return
	var pull: bool = ctl.fire and (w.auto or not _fired or bot)
	_fired = ctl.fire
	if not pull or cool > 0.0:
		return
	if ammo_left() <= 0:
		if reload_t <= 0.0 and spare() == 0:
			cool = 0.5
			world.fx.sound("empty", eye(), -6.0)
			if bot:
				set_weapon("rifle")
		reload()
		return
	cool = 1.0 / w.rof
	ammo[k] = ammo_left() - 1
	world.fire(self, k)
	if seat == 0:
		kick(w)
	if ammo[k] <= 0:
		reload()

## Retroceso: sube siempre, deriva a un lado; apuntar y estar quieto lo reduce.
func kick(w: Dictionary) -> void:
	var k := 1.0 - 0.35 * ads
	var d := Vector2(randf_range(-1, 1) * w.recoil[1], w.recoil[0] * randf_range(0.85, 1.15)) * k * PI / 180.0
	ctl.pitch = clampf(ctl.pitch + d.y, -1.4, 1.4)
	ctl.yaw += d.x
	recoil += d

func spread() -> float:
	var w: Dictionary = Catalog.WEAPONS[current_weapon()]
	if seat != 0:
		return w.spread
	var mv := 1.0 + clampf(Vector2(velocity.x, velocity.z).length() / SPEED, 0, 1) * 0.7 + (0.0 if is_on_floor() else 1.2)
	return lerpf(w.spread * mv, w.ads * (1.0 + (mv - 1.0) * 0.5), ads)

func _bend(p: float, y: float) -> void:
	for i in _spine:
		var rest: Basis = rig.get_bone_rest(i).basis
		var g: Basis = Rig._rest[rig.get_bone_name(i)].basis
		var q := Quaternion((g.inverse() * Vector3.RIGHT).normalized(), -p / 3.0) * Quaternion((g.inverse() * Vector3.UP).normalized(), y / 3.0)
		rig.set_bone_pose_rotation(i, rest.get_rotation_quaternion() * q)

func _process(dt: float) -> void:
	var d := position - _last
	_last = position
	if d.length() < 3.0:
		vel_est = vel_est.lerp(d / maxf(dt, 0.001), minf(1.0, dt * 10.0))
	if not visible or not alive:
		return
	body.rotation.y = ctl.yaw
	if is_local_player() and seat == 0:
		_footsteps(dt)
		return # en primera persona no se ve el cuerpo propio
	var flat := Basis(Vector3.UP, -ctl.yaw) * Vector3(vel_est.x, 0, vel_est.z)
	var v := flat.length()
	var leg := 0.0
	var dir := 1.0
	if v > 0.5: # las piernas giran hacia donde camina; el torso sigue apuntando
		leg = atan2(-flat.x, -flat.z)
		if absf(leg) > 1.75:
			leg = wrapf(leg + PI, -PI, PI)
			dir = -1.0
	leg = clampf(leg, -1.0, 1.0)
	rig.rotation.y = lerp_angle(rig.rotation.y, PI + leg, minf(1.0, dt * 10))
	_bend(ctl.pitch, -wrapf(rig.rotation.y - PI, -PI, PI))
	var a := "idle" if v < 0.5 else ("walk" if v < 2.6 else "run")
	anim.play(a)
	anim.speed_scale = 1.0 if a == "idle" else dir * clampf(v / (1.45 if a == "walk" else 4.0), 0.5, 1.8)
	_footsteps(dt)

func _footsteps(dt: float) -> void:
	_step += Vector2(vel_est.x, vel_est.z).length() * dt
	if _step > 2.3:
		_step = 0.0
		if position.y < 0.3 and world.fx.cam and world.fx.cam.global_position.distance_to(position) < 25.0:
			world.fx.sound("step", position, -14.0 if is_local_player() else -5.0)
