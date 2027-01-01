extends Node
## Arranque. Opciones de prueba (después de `--`): ver README.

var menu: Menu
var world: World
var hud: Hud
var quality: Quality
var opts := {}
var _sec := 0.0
var _life := 0.0
var _shot_i := 0
var _pilot: BotBrain
var _ride := {"type": "", "secs": 0.0, "dist": 0.0, "max_alt": 0.0, "max_speed": 0.0}

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		opts[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Net.profile = DeviceProfile.measure()
	if opts.has("score"):
		Net.profile.score = int(opts.score)
	Net.local_only = opts.has("local")
	Net.room = clampi(int(opts.get("room", 0)), 0, 50)
	Net.forced_map = int(opts.get("map", -1))
	quality = Quality.new(int(opts.get("tier", Capacity.graphics_tier(Net.profile.score, Net.profile.ram_mb))))
	menu = Menu.new()
	add_child(menu)
	Net.phase_changed.connect(_on_phase)
	Net.game_event.connect(_early_event)
	if opts.has("auto"):
		Net.my_name = opts.get("name", "Auto")
		Net.enter_lobby()
		get_tree().create_timer(float(opts.get("wait", 1.5))).timeout.connect(Net.begin)

func _on_phase(p: String) -> void:
	if p == "playing" and world == null:
		world = World.new()
		add_child(world)
		hud = Hud.new()
		hud.world = world
		hud.auto_input = not opts.has("pilot")
		hud.exit_pressed.connect(Net.leave)
		add_child(hud)
		menu.hide()
	elif p != "playing" and world:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		hud.queue_free()
		world.queue_free()
		world = null
		hud = null
		_pilot = null
		menu.show()

func _early_event(n: String, _a: Array) -> void:
	if n == "match":
		_apply_quality.call_deferred() # después de que el mundo arme el mapa

func _apply_quality() -> void:
	if world and world.env:
		_use_quality()

func _use_quality() -> void:
	quality.apply(get_viewport(), world.env, world.sun)
	world.fx.rich = quality.tier >= 2

func _process(dt: float) -> void:
	_life += dt
	_sec += dt
	if _sec >= 1.0:
		_sec = 0.0
		if world and world.env and not opts.has("tier") and quality.step(Engine.get_frames_per_second(), minf(60.0, maxf(30.0, DisplayServer.screen_get_refresh_rate()))):
			_use_quality()
	if opts.has("shots"): # sin GPU, dibujar solo cerca de cada captura acelera la prueba
		var next := float(opts.get("shot_from", 6)) + _shot_i * float(opts.get("shot_every", 3))
		RenderingServer.render_loop_enabled = _life > next - 0.25 and _shot_i < int(opts.shots)
	if opts.has("shots") and _life > float(opts.get("shot_from", 6)) + _shot_i * float(opts.get("shot_every", 3)) and _shot_i < int(opts.shots):
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [opts.shot_path, _shot_i])
		_shot_i += 1
	if opts.has("quit") and _life > float(opts.quit):
		opts.erase("quit")
		_report()
		# margen: si el anfitrión cerrara primero, los demás informarían una caída
		get_tree().create_timer(3.0).timeout.connect(_close)

## Cierre ordenado: primero se callan los sonidos y se libera el mundo.
func _close() -> void:
	opts.erase("pilot")
	if world:
		hud.queue_free()
		world.queue_free()
		world = null
		hud = null
	for _i in 12: # el audio suelta sus flujos en su propio hilo
		await get_tree().process_frame
	get_tree().quit()

func _physics_process(dt: float) -> void:
	if opts.has("pilot") and world and world.me and world.me.alive: # el jugador local lo maneja un bot (pruebas)
		if _pilot == null or _pilot.s != world.me:
			_pilot = BotBrain.new(world.me)
			_pilot.prefer = opts.get("ride", "")
		if opts.has("ride") and Net.is_host() and world.me.seat == 0: # prueba de manejo: aparece al lado del vehículo
			var vid := world.free_vehicle_near(world.me, 400.0, opts.ride)
			if vid and world.me.position.distance_to(world.vehicles[vid].position) > 6.0:
				world.me.position = world.vehicles[vid].position + Vector3(4, 0, 0)
				Net.ref.soldiers[world.me.id].pos = world.me.position
		_pilot.think(dt)
		if world.me.seat != 0:
			var v: Vehicle = world.vehicles[world.me.seat]
			_ride.type = v.type
			_ride.secs += dt
			_ride.dist += absf(v.speed) * dt
			_ride.max_alt = maxf(_ride.max_alt, v.position.y)
			_ride.max_speed = maxf(_ride.max_speed, absf(v.speed))

func _report() -> void:
	var r := {"phase": Net.phase, "host": Net.is_host(), "name": Net.my_name, "params": Net.params, "profile": Net.profile,
		"bytes_out": Net.bytes_out, "states_rx": Net.states_rx, "secs": _life, "fps": Engine.get_frames_per_second(), "quality": [quality.tier, quality.scale]}
	if world:
		r.map = world.layout.get("name", "")
		r.score = world.score
		r.soldiers = world.soldiers.size()
		r.humans = world.soldiers.values().filter(func(s): return not s.bot).size()
		r.mine = world.soldiers.values().filter(func(s): return s.mine).size()
		r.sim_ms = world.stats.max_ms
		r.stats = world.stats
		r.ride = _ride
		r.pos = {}
		for s in world.soldiers.values():
			r.pos[str(s.id)] = [snappedf(world.pos_of(s).x, 0.01), snappedf(world.pos_of(s).z, 0.01), s.alive]
	var f := FileAccess.open(opts.get("report", "user://report.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(r))
	f.close()
