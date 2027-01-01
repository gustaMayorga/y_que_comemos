extends SceneTree
## REQ-007-1/2: controles multitoque con eventos sintéticos sobre la partida real.
## Uso: godot --headless --path . -s tests/touch_test.gd -- --auto --local --room=49 --wait=0.5 --map=0
var fails := 0

func ok(c: bool, what: String) -> void:
	print("  ok     " if c else "  FALLA  ", what)
	fails += int(not c)

func touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = down
	root.push_input(e, true)

func drag(i: int, p: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = p
	e.relative = rel
	root.push_input(e, true)

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var main: Node = load("res://src/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(5.0).timeout
	var hud = main.hud
	var me = hud.world.me
	ok(me != null and hud.size.x >= 1280, "partida iniciada y HUD a pantalla completa")
	# pulgar izquierdo avanza, derecho dispara y apunta a la vez
	var p0: Vector3 = me.position
	var yaw0: float = me.ctl.yaw
	touch(0, Vector2(150, 550), true)
	drag(0, Vector2(150, 450), Vector2(0, -100))
	var f: Vector2 = hud._buttons.fire[0]
	touch(1, f, true)
	drag(1, f + Vector2(40, 0), Vector2(40, 0))
	await create_timer(0.7).timeout
	ok(me.ctl.move.y > 0.9, "joystick adelante")
	ok(me.position.distance_to(p0) > 1.5, "el soldado avanza")
	ok(me.ctl.fire and me.ammo_left() < 30, "dispara mientras camina")
	ok(absf(wrapf(me.ctl.yaw - yaw0, -PI, PI)) > 0.1, "gira arrastrando desde FUEGO")
	touch(0, Vector2(150, 450), false)
	touch(1, f, false)
	await create_timer(0.2).timeout
	ok(me.ctl.move == Vector2.ZERO and not me.ctl.fire, "al soltar, se detiene")
	var w0: String = me.wkey
	touch(2, hud._buttons.weapon[0], true)
	touch(2, hud._buttons.weapon[0], false)
	ok(me.wkey != w0, "vuelve al arma anterior")
	touch(2, hud._buttons.arsenal[0], true) # REQ-009-5
	touch(2, hud._buttons.arsenal[0], false)
	ok(hud.panel, "abre el arsenal")
	touch(2, hud.cells().plasma.get_center(), true)
	touch(2, hud.cells().plasma.get_center(), false)
	ok(me.wkey == "plasma" and not hud.panel, "elige un arma loca")
	await create_timer(1.0).timeout
	touch(1, hud._buttons.fire[0], true)
	await create_timer(0.5).timeout
	touch(1, hud._buttons.fire[0], false)
	ok(me.ammo_left() < 50, "y la dispara")
	# subir a un vehículo cercano con el botón contextual
	var v = hud.world.vehicles.values().filter(func(x): return x.type == "heli" and x.position.z < 0)[0]
	if me.team == 1:
		v = hud.world.vehicles.values().filter(func(x): return x.type == "heli" and x.position.z > 0)[0]
	root.get_node("Net").ref.soldiers[me.id].pos = v.position
	me.position = v.position + Vector3(3, 0, 0)
	await create_timer(0.3).timeout
	ok(hud._buttons.has("use"), "aparece el botón del vehículo")
	if hud._buttons.has("use"):
		touch(3, hud._buttons.use[0], true)
		touch(3, Vector2.ZERO, false)
		await create_timer(0.2).timeout
		touch(4, hud._buttons.jump[0], true)
		await create_timer(1.5).timeout
		ok(me.seat == v.id and v.position.y > 3.0, "sube al helicóptero y despega (%.1f m)" % v.position.y)
	quit(1 if fails else 0)
