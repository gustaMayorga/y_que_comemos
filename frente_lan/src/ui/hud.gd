class_name Hud
extends Control
## Interfaz en partida: controles táctiles multitoque + teclado/mouse para probar en PC.

signal exit_pressed
var world: World
var show_touch := true
var auto_input := true
var _stick_id := -1
var _stick_c := Vector2.ZERO
var _stick := Vector2.ZERO
var _look := {} ## dedo -> true (arrastra para mirar)
var _held := {} ## dedo -> botón
var _feed := []
var _hit_t := 0.0
var _hit_kill := false
var _hit_head := false
var panel := false ## arsenal abierto
var _hurt_t := 0.0
var _hurt_dir := 0.0
var _end_text := ""
var _aim_toggle := false
var _font: Font
var _buttons := {}
var sens := 0.0042

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	world.feed.connect(func(t, c): _feed.append([t, c, 5.0]))
	world.hit_marker.connect(func(k, head):
		_hit_t = 0.25
		_hit_kill = k
		_hit_head = head)
	world.hurt.connect(_on_hurt)
	world.finished.connect(func(team):
		_end_text = "EMPATE" if team < 0 else ("VICTORIA" if team == world.my_team() else "DERROTA"))

func _on_hurt(from: Vector3) -> void:
	_hurt_t = 0.8
	var d := world.cam.global_basis.inverse() * (from - world.cam.global_position)
	_hurt_dir = atan2(d.x, -d.z)

func _margins() -> Vector2:
	var safe := DisplayServer.get_display_safe_area()
	var win := DisplayServer.window_get_size()
	if not OS.has_feature("mobile") or win.x <= 0:
		return Vector2.ZERO
	var k := size.x / win.x
	return Vector2(maxf(safe.position.x, win.x - safe.end.x) * k, 0)

func _layout_buttons() -> void:
	var m := _margins().x
	var r := size.x - m
	var b := size.y
	var me := world.me
	_buttons = {
		"fire": [Vector2(r - 130, b - 210), 62, "FUEGO"],
		"aim": [Vector2(r - 265, b - 250), 42, "MIRA"],
		"jump": [Vector2(r - 70, b - 75), 44, "SALTO"],
		"reload": [Vector2(r - 180, b - 80), 38, "RECARGA"],
		"weapon": [Vector2(r - 290, b - 130), 44, "CAMBIAR"],
		"arsenal": [Vector2(r - 355, b - 50), 38, "ARSENAL"],
		"exit": [Vector2(m + 46, 42), 26, "✕"],
	}
	if me and me.seat != 0:
		_buttons.erase("arsenal")
	if me and me.alive:
		var near := world.free_vehicle_near(me, Referee.USE_RANGE)
		if me.seat != 0:
			_buttons["use"] = [Vector2(r - 60, b - 330), 42, "SALIR"]
			if world.vehicles[me.seat].spec.model == "ground":
				_buttons.erase("jump")
			else:
				_buttons["jump"] = [Vector2(r - 50, b - 130), 40, "SUBE"]
				_buttons["down"] = [Vector2(r - 50, b - 42), 36, "BAJA"]
		elif near:
			_buttons["use"] = [Vector2(r - 60, b - 330), 46, String(world.vehicles[near].spec.name).to_upper().left(9)]

func _input(e: InputEvent) -> void:
	if e.device == InputEvent.DEVICE_ID_EMULATION or not world.me:
		return
	var c := world.me.ctl
	if e is InputEventScreenTouch:
		show_touch = true
		if e.pressed:
			if panel:
				_pick(e.position)
				return
			for k in _buttons:
				if e.position.distance_to(_buttons[k][0]) < _buttons[k][1] * 1.2:
					_held[e.index] = k
					_press(k)
					return
			if e.position.x < size.x * 0.42 and _stick_id < 0:
				_stick_id = e.index
				_stick_c = e.position
				_stick = Vector2.ZERO
			else:
				_look[e.index] = true
		else:
			_held.erase(e.index)
			_look.erase(e.index)
			if e.index == _stick_id:
				_stick_id = -1
				_stick = Vector2.ZERO
	elif e is InputEventScreenDrag:
		if e.index == _stick_id:
			_stick = ((e.position - _stick_c) / 75.0).limit_length(1.0)
		elif _look.has(e.index) or _held.get(e.index) in ["fire", "aim"]: # se puede apuntar mientras se dispara
			_turn(c, e.relative)
	elif e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_turn(c, e.relative * 0.6)
	elif e is InputEventMouseButton and e.pressed and panel:
		_pick(e.position)
	elif e is InputEventMouseButton and e.pressed and not DisplayServer.is_touchscreen_available():
		show_touch = false
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_E, KEY_F: _press("use")
			KEY_Q: _press("weapon")
			KEY_TAB: _press("arsenal")
			KEY_R: _press("reload")
			KEY_ESCAPE:
				if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				else:
					exit_pressed.emit()

func _turn(c: PlayerControl, d: Vector2) -> void:
	var k: float = sens / (Catalog.WEAPONS[world.me.current_weapon()].zoom if c.aim else 1.0)
	c.yaw = wrapf(c.yaw - d.x * k, -PI, PI)
	c.pitch = clampf(c.pitch - d.y * k, -1.4, 1.4)

func _press(k: String) -> void:
	match k:
		"aim": _aim_toggle = not _aim_toggle
		"reload": world.me.reload()
		"weapon":
			if world.me.seat != 0:
				world.me.next_weapon()
			else:
				world.me.set_weapon(world.me.prev_key)
		"arsenal":
			panel = not panel and world.me.seat == 0
			if panel:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		"use":
			_aim_toggle = false
			world.use_pressed()
		"exit": exit_pressed.emit()

## Celdas del arsenal: reales arriba, locas abajo.
func cells() -> Dictionary:
	var out := {}
	var cw := minf(172.0, (size.x - 80.0) / 7.0)
	for g in 2:
		var list: Array = [Catalog.REAL, Catalog.CRAZY][g]
		for i in list.size():
			var row := int(i / 7.0) + (0 if g == 0 else 1)
			out[list[i]] = Rect2((size.x - cw * 7) / 2 + (i % 7) * cw + 4, 150 + row * 128 + g * 52, cw - 8, 118)
	return out

func _pick(p: Vector2) -> void:
	panel = false
	if not DisplayServer.is_touchscreen_available() and not show_touch:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var c := cells()
	for k in c:
		if c[k].has_point(p) and world.me and world.me.seat == 0:
			world.me.set_weapon(k)

func _draw_panel() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.04, 0.05, 0.82))
	var c := cells()
	_text(Vector2(c.rifle.position.x, 136), "ARMAS REALES", 22, Color(0.85, 0.9, 0.95))
	_text(Vector2(c.thunder.position.x, c.thunder.position.y - 14), "ARMAS LOCAS · munición limitada por vida", 22, Color(0.75, 1.0, 0.45))
	for k in c:
		var r: Rect2 = c[k]
		var w: Dictionary = Catalog.WEAPONS[k]
		var on: bool = world.me.wkey == k
		draw_rect(r, Color(0.16, 0.19, 0.22, 0.95) if not on else Color(0.55, 0.36, 0.10, 0.95))
		draw_rect(r, Color(1, 1, 1, 0.25), false, 1.5)
		_text(r.position + Vector2(8, 26), w.name, 15, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 12)
		_text(r.position + Vector2(8, 48), w.cal, 12, Color(1, 1, 1, 0.65), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 12)
		var d: String = "%d m/s" % w.v0 if w.has("v0") else ("%d m/s" % w.speed if w.has("speed") else "alcance %d m" % w.range)
		_text(r.position + Vector2(8, 78), d, 12, Color(0.7, 0.85, 1.0), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 12)
		_text(r.position + Vector2(8, 98), "%d/min · %d%s" % [snappedi(roundi(w.rof * 60), 10 if w.rof > 2.0 else 1), w.mag, " +%d" % (w.reserve - w.mag) if w.has("reserve") else ""], 12, Color(0.7, 0.85, 1.0), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 12)

func _process(dt: float) -> void:
	_hit_t -= dt
	_hurt_t -= dt
	for f in _feed.duplicate():
		f[2] -= dt
		if f[2] <= 0:
			_feed.erase(f)
	if not world.over:
		_end_text = ""
	_layout_buttons()
	if world.me and (not world.me.alive or world.me.seat != 0):
		panel = false
	if world.me and auto_input:
		var c := world.me.ctl
		var held := _held.values()
		var kb := Vector2(Input.get_axis("ui_left", "ui_right"), 0) * 0.0
		kb.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		kb.y = float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
		c.move = (Vector2(_stick.x, -_stick.y) + kb).limit_length(1.0)
		var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		c.fire = "fire" in held or (captured and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
		c.jump = "jump" in held or Input.is_physical_key_pressed(KEY_SPACE)
		c.aim = _aim_toggle or (captured and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))
		c.lift = float(c.jump) - float("down" in held or Input.is_physical_key_pressed(KEY_CTRL))
	queue_redraw()

func _text(p: Vector2, t: String, fs: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string_outline(_font, p, t, align, w, fs, 6, Color(0, 0, 0, 0.6))
	draw_string(_font, p, t, align, w, fs, c)

func _draw() -> void:
	var m := _margins().x
	var mid := size / 2
	var t0 := Look.team_color(0).lightened(0.25)
	var t1 := Look.team_color(1).lightened(0.15)
	# marcador
	draw_rect(Rect2(mid.x - 130, 8, 260, 44), Color(0.04, 0.06, 0.08, 0.55))
	_text(Vector2(mid.x - 125, 40), str(world.score[0]), 28, t0, HORIZONTAL_ALIGNMENT_CENTER, 70)
	_text(Vector2(mid.x + 55, 40), str(world.score[1]), 28, t1, HORIZONTAL_ALIGNMENT_CENTER, 70)
	_text(Vector2(mid.x - 50, 38), "%d:%02d" % [int(world.time_left) / 60, int(world.time_left) % 60], 22, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 100)
	var y := 78.0
	for f in _feed.slice(-5):
		_text(Vector2(size.x - m - 430, y), f[0], 16, Color(f[1], clampf(f[2], 0, 1)), HORIZONTAL_ALIGNMENT_RIGHT, 415)
		y += 23
	_text(Vector2(m + 84, 30), "%d fps · %s" % [Engine.get_frames_per_second(), "anfitrión" if Net.is_host() else "cliente"], 14, Color(1, 1, 1, 0.65))
	var me := world.me
	if me == null:
		return
	if me.alive:
		var k := me.current_weapon()
		var w: Dictionary = Catalog.WEAPONS[k]
		if me.ads > 0.85 and k == "sniper" and me.seat == 0:
			var r := size.y * 0.46
			draw_rect(Rect2(0, 0, mid.x - r, size.y), Color.BLACK)
			draw_rect(Rect2(mid.x + r, 0, mid.x - r, size.y), Color.BLACK)
			draw_arc(mid, r * 1.2, 0, TAU, 64, Color.BLACK, r * 0.4)
			draw_line(mid - Vector2(r, 0), mid + Vector2(r, 0), Color.BLACK, 1.5)
			draw_line(mid - Vector2(0, r), mid + Vector2(0, r), Color.BLACK, 1.5)
			# marcas de caída reales de esta munición
			var px := size.y / (2.0 * tan(deg_to_rad(world.cam.fov) * 0.5))
			for dist in [200, 300, 400, 500]:
				var y2: float = mid.y + Ballistics.drop(w, dist) / dist * px
				draw_line(Vector2(mid.x - 14, y2), Vector2(mid.x + 14, y2), Color.BLACK, 1.5)
				_text(Vector2(mid.x + 20, y2 + 5), str(dist), 12, Color.WHITE)
		elif me.seat != 0 or me.ads < 0.7:
			var g: float = 5.0 + me.spread() * 420.0
			for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
				draw_line(mid + d * g, mid + d * (g + 9), Color(0, 0, 0, 0.5), 4)
				draw_line(mid + d * g, mid + d * (g + 9), Color.WHITE, 2)
		if _hit_t > 0:
			var hc := Color(1, 0.25, 0.2) if _hit_kill else (Color(1, 0.85, 0.2) if _hit_head else Color.WHITE)
			for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				draw_line(mid + d * 9, mid + d * 18, hc, 3)
		if _hurt_t > 0:
			draw_arc(mid, 120, _hurt_dir - PI / 2 - 0.35, _hurt_dir - PI / 2 + 0.35, 16, Color(1, 0.15, 0.1, _hurt_t), 9)
		# vida y arma
		var bar := Rect2(mid.x - 150, size.y - 42, 190, 14)
		_bar(bar, me.hp / 100.0, Color(0.45, 0.85, 0.45) if me.hp > 35 else Color(0.95, 0.3, 0.2))
		if me.seat != 0:
			var v: Vehicle = world.vehicles[me.seat]
			_bar(Rect2(bar.position - Vector2(0, 22), bar.size), float(v.hp) / v.spec.hp, Color(0.95, 0.75, 0.3))
			_text(bar.position - Vector2(0, 30), "%s   %d km/h   %d m" % [v.spec.name, absf(v.speed) * 3.6, v.position.y], 17, Color.WHITE)
		_text(Vector2(mid.x + 55, size.y - 27), "%s  %s" % [w.name, "recargando…" if me.reload_t > 0 else "%d / %s" % [me.ammo_left(), "∞" if me.spare() < 0 else str(me.spare())]], 20, Color.WHITE)
	elif not world.over:
		_text(Vector2(0, mid.y - 60), "Reapareciendo…", 30, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, size.x)
		if me.alive and me.hp < 45:
			for i in 14: # viñeta suave
				draw_rect(Rect2(Vector2.ONE * (i * 6 + 3), size - Vector2.ONE * (i * 12 + 6)), Color(0.45, 0.01, 0.0, (45 - me.hp) / 45.0 * 0.42 * pow(1.0 - i / 14.0, 2.0)), false, 6)
		if me.slow_t > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.7, 0.9, 1.0, 0.18))
	if panel and me.alive and not world.over:
		_draw_panel()
		return
	if show_touch and not world.over:
		_draw_touch(m)
	if world.over:
		_scoreboard()

func _bar(r: Rect2, k: float, c: Color) -> void:
	draw_rect(r.grow(2), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(k, 0, 1), r.size.y)), c)

func _draw_touch(m: float) -> void:
	var c := _stick_c if _stick_id >= 0 else Vector2(m + 150, size.y - 150)
	draw_circle(c, 78, Color(0.04, 0.05, 0.06, 0.28))
	draw_arc(c, 78, 0, TAU, 48, Color(1, 1, 1, 0.35), 2, true)
	draw_circle(c + _stick * 60, 32, Color(1, 1, 1, 0.35))
	for k in _buttons:
		var b: Array = _buttons[k]
		var on: bool = k in _held.values() or (k == "aim" and _aim_toggle)
		var col := Color(0.95, 0.35, 0.2) if k == "fire" else (Color(0.95, 0.75, 0.25) if k == "use" else Color(0.85, 0.9, 1.0))
		draw_circle(b[0], b[1], Color(0.04, 0.05, 0.06, 0.42))
		draw_circle(b[0], b[1], Color(col, 0.5 if on else 0.10))
		draw_arc(b[0], b[1], 0, TAU, 40, Color(col, 0.75), 2, true)
		_text(b[0] + Vector2(-b[1], 5), b[2], 14, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, b[1] * 2.0)

func _scoreboard() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.05, 0.78))
	_text(Vector2(0, 120), _end_text, 54, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	for team in 2:
		var x := size.x / 2 - 400 + team * 420
		_text(Vector2(x, 180), ["AZUL", "NARANJA"][team] + "  %d" % world.score[team], 24, Look.team_color(team).lightened(0.3))
		var list := world.soldiers.values().filter(func(s): return s.team == team)
		list.sort_custom(func(a, b): return a.kills > b.kills)
		for i in mini(list.size(), 14):
			var s: Soldier = list[i]
			_text(Vector2(x, 212 + i * 25), "%s%s" % [s.pname, "  (bot)" if s.bot else ""], 17, Color.YELLOW if s == world.me else Color(0.9, 0.9, 0.9))
			_text(Vector2(x + 280, 212 + i * 25), "%d / %d" % [s.kills, s.deaths], 17, Color.WHITE)
	_text(Vector2(0, size.y - 40), "El próximo escenario empieza en unos segundos", 18, Color(1, 1, 1, 0.7), HORIZONTAL_ALIGNMENT_CENTER, size.x)
