extends Node
## Red: descubrimiento -> elección -> partida. Un solo canal de eventos confiable
## (anfitrión -> todos) y un canal de estados no confiable (posición de lo que cada uno simula).

signal phase_changed(phase: String)
signal lobby_changed
signal game_event(ev: String, args: Array)
signal states_in(list: Array)
signal shot_in(src: int, weapon: int, from: Vector3, to: Vector3)

const GAME_PORT := 47900
const GATHER_S := 2.0
const WAIT_HOST_S := 7.0

var phase := "menu" ## menu | lobby | starting | joining | playing
var profile := {}
var my_name := "Jugador"
var my_uid := ""
var params := {}
var ref: Referee = null ## solo existe en el anfitrión
var disco: Discovery = null
var local_only := false
var room := 0 ## desplaza los puertos: salas aisladas en una misma máquina (pruebas)
var bytes_out := 0
var states_rx := 0
var forced_map := -1
var _t := 0.0
var _failed := {} ## anfitriones que no respondieron
var _over_t := 0.0
var _slow := 0
var _gov_t := 0.0

func _ready() -> void:
	my_uid = "%08x%08x" % [randi(), Time.get_ticks_usec() & 0xffffffff]
	multiplayer.peer_connected.connect(_tighten_timeout)
	multiplayer.peer_disconnected.connect(_on_peer_left)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func(): _host_lost())
	multiplayer.server_disconnected.connect(func(): _host_lost())

## ENet espera hasta 30 s por defecto; acá una caída se nota en 3 a 6 s.
func _tighten_timeout(id: int) -> void:
	var link := (multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(id) if is_host() or id == 1 else null
	if link:
		link.set_timeout(8, 3000, 6000)

func is_host() -> bool:
	return ref != null

func my_id() -> int:
	return multiplayer.get_unique_id()

func _set_phase(p: String) -> void:
	phase = p
	if disco:
		disco.me.state = "host" if is_host() else p
		disco.beat_now()
	phase_changed.emit(p)

# --- Sala -------------------------------------------------------------------

func enter_lobby() -> bool:
	if disco == null:
		disco = Discovery.new()
		disco.local_only = local_only
		disco.base = Discovery.PORT + room * 200
		if not disco.start({"id": my_uid, "name": my_name, "score": profile.score, "state": "lobby", "port": 0, "free": 0}):
			disco.free()
			disco = null
			return false
		add_child(disco)
	_failed.clear()
	_recovering = false
	_t = 0.0
	_set_phase("lobby")
	return true

func begin() -> void:
	if phase == "lobby":
		_t = 0.0
		_set_phase("starting")

func candidates() -> Array:
	var out := [{"id": my_uid, "name": my_name, "score": profile.score}]
	if disco:
		for p in disco.peers.values():
			if p.v == Discovery.PROTO and (p.state in ["lobby", "starting"] or (_recovering and p.state == "playing")) and not _failed.has(p.id):
				out.append(p)
	return out

func leave() -> void:
	_drop_link()
	if disco:
		disco.queue_free()
		disco = null
	_set_phase("menu")

func _drop_link() -> void:
	if ref:
		ref = null
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null

func _process(dt: float) -> void:
	_t += dt
	match phase:
		"lobby", "starting":
			if Engine.get_process_frames() % 20 == 0:
				lobby_changed.emit()
			for p in disco.peers.values():
				if p.v != Discovery.PROTO or _failed.has(p.id):
					continue
				if p.state == "host" and p.free > 0:
					_join(p)
					return
				if p.state == "starting" and phase == "lobby":
					begin()
					return
			if phase == "starting" and _t > GATHER_S:
				var w := Election.pick(candidates())
				if w.id == my_uid:
					_host()
				elif _t > GATHER_S + WAIT_HOST_S:
					_failed[w.id] = true # no abrió la partida: se elige al siguiente
					_t = GATHER_S
		"joining":
			if _t > WAIT_HOST_S:
				_host_lost()
		"playing":
			if is_host():
				_host_process(dt)

func _host() -> void:
	params = Capacity.host_params(profile.score, profile.ram_mb)
	var peer := ENetMultiplayerPeer.new()
	var port := GAME_PORT + room * 200
	while peer.create_server(port, params.max_players - 1) != OK:
		port += 1
		if port > GAME_PORT + room * 200 + 8:
			leave()
			return
	multiplayer.multiplayer_peer = peer
	ref = Referee.new()
	ref.combatants = params.combatants
	ref.event.connect(func(n: String, a: Array):
		for p in multiplayer.get_peers():
			if ref and ref.budgets.has(p): # solo a quien ya recibió la foto inicial
				_ev.rpc_id(p, n, a)
		game_event.emit(n, a))
	disco.me.port = port
	_set_phase("playing")
	ref.start_match(forced_map if forced_map >= 0 else randi() % Catalog.MAPS.size())
	ref.add_human(1, my_name, Capacity.bot_budget(profile.score))
	_update_card()

func _update_card() -> void:
	disco.me.free = params.max_players - ref.humans_count()

func _join(p: Dictionary) -> void:
	var peer := ENetMultiplayerPeer.new()
	_t = 0.0
	if peer.create_client(p.ip, p.port) != OK:
		_failed[p.id] = true
		return
	_joining_id = p.id
	multiplayer.multiplayer_peer = peer
	_set_phase("joining")

var _joining_id := ""
var _recovering := false

func _on_connected() -> void:
	_hello.rpc_id(1, my_name, Capacity.bot_budget(profile.score))

## Se cayó el anfitrión: se vuelve a la sala y se elige otro con los que quedan.
func _host_lost() -> void:
	if phase in ["joining", "playing"] and not is_host():
		var was_playing := phase == "playing"
		if disco:
			disco.peers.erase(_joining_id)
		_drop_link()
		enter_lobby()
		_failed[_joining_id] = true
		if was_playing:
			_recovering = true # contar también a los que aún no notaron la caída
			begin()

func _on_peer_left(id: int) -> void:
	if ref:
		ref.remove_peer(id)
		_update_card()

@rpc("any_peer", "reliable")
func _hello(pname: String, budget: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if ref == null or ref.budgets.has(id):
		return
	for e in ref.full_state():
		_ev.rpc_id(id, e[0], e[1])
	ref.budgets[id] = 0
	_welcome.rpc_id(id, params)
	ref.add_human(id, pname.strip_edges().left(16) if pname.strip_edges() != "" else "Jugador", budget)
	_update_card()

@rpc("authority", "reliable")
func _welcome(p: Dictionary) -> void:
	params = p

@rpc("authority", "reliable")
func _ev(n: String, args: Array) -> void:
	if phase == "joining":
		_set_phase("playing")
	game_event.emit(n, args)

# --- Anfitrión ---------------------------------------------------------------

func _host_process(dt: float) -> void:
	# dos anfitriones a la vez (se vieron tarde): cede el que está solo y es menos potente
	if ref.humans_count() == 1:
		for p in disco.peers.values():
			if p.v == Discovery.PROTO and p.state == "host" and p.free > 0 and Election.better(p, {"id": my_uid, "score": profile.score}):
				_drop_link()
				_join(p)
				return
	ref.tick(dt)
	if ref.over:
		_over_t += dt
		if _over_t > 9.0:
			_over_t = 0.0
			ref.start_match((ref.map_id + 1) % Catalog.MAPS.size())
	# si el anfitrión va lento de forma sostenida, baja la cantidad de bots
	_gov_t += dt
	if _gov_t >= 1.0:
		_gov_t = 0.0
		_slow = _slow + 1 if Engine.get_frames_per_second() < 27 else 0
		if _slow >= 6 and ref.combatants > 6:
			_slow = 0
			ref.combatants -= 2
			ref.balance()

## El mundo llama a esto con los estados de lo que simula este teléfono.
func send_states(bytes: PackedByteArray) -> void:
	if bytes.is_empty() and not is_host():
		return
	if is_host():
		_take_states(1, bytes)
		_relay()
	else:
		bytes_out += bytes.size()
		_up.rpc_id(1, bytes)

@rpc("any_peer", "unreliable_ordered", "call_remote", 1)
func _up(bytes: PackedByteArray) -> void:
	if ref and bytes.size() <= Wire.SIZE * 64:
		_take_states(multiplayer.get_remote_sender_id(), bytes)

func _take_states(from: int, bytes: PackedByteArray) -> void:
	var list := []
	var i := 0
	for s in Wire.read_all(bytes):
		if ref.accept_state(from, s.id, s.pos):
			if s.id < Catalog.VEHICLE_ID_BASE:
				ref.soldiers[s.id].yaw = s.rot.x
			else:
				ref.vehicles[s.id].yaw = s.rot.x
			ref.states[s.id] = bytes.slice(i * Wire.SIZE, (i + 1) * Wire.SIZE)
			list.append(s)
		i += 1
	if from != 1:
		states_rx += list.size()
		states_in.emit(list)

func _relay() -> void:
	var all := PackedByteArray()
	for id in ref.states:
		all.append_array(ref.states[id])
	for p in multiplayer.get_peers():
		if ref.budgets.has(p):
			bytes_out += all.size()
			_down.rpc_id(p, all)
	ref.states.clear() # solo viaja lo que cambió desde el último envío

@rpc("authority", "unreliable_ordered", "call_remote", 1)
func _down(bytes: PackedByteArray) -> void:
	var list := Wire.read_all(bytes)
	states_rx += list.size()
	states_in.emit(list)

# --- Pedidos al anfitrión ------------------------------------------------------

func ask(what: String, args: Array) -> void:
	if phase != "playing":
		return
	if is_host():
		_serve(1, what, args)
	else:
		_ask.rpc_id(1, what, args)

@rpc("any_peer", "reliable")
func _ask(what: String, args: Array) -> void:
	_serve(multiplayer.get_remote_sender_id(), what, args)

const SIGNATURES := {
	"hit": [TYPE_INT, TYPE_STRING, TYPE_INT, TYPE_INT, TYPE_INT], "zap": [TYPE_INT, TYPE_STRING, TYPE_INT, TYPE_VECTOR3], "hole": [TYPE_INT, TYPE_STRING, TYPE_VECTOR3], "boom": [TYPE_INT, TYPE_STRING, TYPE_VECTOR3],
	"launch": [TYPE_INT, TYPE_STRING, TYPE_VECTOR3, TYPE_VECTOR3], "seat": [TYPE_INT, TYPE_INT], "crash": [TYPE_INT],
}

func _serve(from: int, what: String, a: Array) -> void:
	var sig: Array = SIGNATURES.get(what, [])
	if ref == null or sig.is_empty() or a.size() != sig.size():
		return
	for i in sig.size():
		if typeof(a[i]) != sig[i]:
			return
	match what:
		"hit": ref.request_hit(from, a[0], a[1], a[2], a[3], a[4])
		"zap": ref.request_zap(from, a[0], a[1], a[2], a[3])
		"hole": ref.request_hole(from, a[0], a[1], a[2])
		"boom": ref.request_explosion(from, a[0], a[1], a[2])
		"seat": ref.request_seat(from, a[0], a[1])
		"crash": ref.request_crash(from, a[0])
		"launch":
			if a[2].is_finite() and a[3].is_finite() and ref.request_launch(from, a[0], a[1]):
				ref.event.emit("launch", [a[0], a[1], a[2], a[3]])

## Trazadoras: solo visual, se puede perder.
func send_shot(src: int, weapon: int, from: Vector3, to: Vector3) -> void:
	if is_host():
		for p in multiplayer.get_peers():
			_shot.rpc_id(p, src, weapon, from, to)
	elif phase == "playing":
		_shot_up.rpc_id(1, src, weapon, from, to)

@rpc("any_peer", "unreliable", "call_remote", 2)
func _shot_up(src: int, weapon: int, from: Vector3, to: Vector3) -> void:
	var id := multiplayer.get_remote_sender_id()
	if ref == null or not ref.soldiers.has(src) or ref.soldiers[src].owner != id or not (from.is_finite() and to.is_finite()):
		return
	shot_in.emit(src, weapon, from, to)
	for p in multiplayer.get_peers():
		if p != id:
			_shot.rpc_id(p, src, weapon, from, to)

@rpc("authority", "unreliable", "call_remote", 2)
func _shot(src: int, weapon: int, from: Vector3, to: Vector3) -> void:
	shot_in.emit(src, weapon, from, to)
