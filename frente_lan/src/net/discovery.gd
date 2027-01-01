class_name Discovery
extends Node
## Encuentra teléfonos en la misma Wi-Fi o hotspot, sin internet.
## Además del broadcast hace un barrido unicast /24: iOS bloquea broadcast/multicast
## sin un permiso especial de Apple, pero el unicast solo pide "Red local".

const PORT := 47800
const PORTS := 8 # varias instancias en una misma máquina (pruebas)
const PROTO := 2 ## subir al cambiar reglas o mensajes: versiones distintas no se mezclan
const TIMEOUT_MS := 4000
const SKIP_IFACES: Array[String] = ["rmnet", "pdp_ip", "ccmni", "tun", "utun", "ipsec", "docker", "veth"]

var me := {} ## ficha propia: id, name, score, state, port, free
var peers := {} ## id -> ficha + ip + seen
var local_only := false
var base := PORT
var _udp := PacketPeerUDP.new()
var _beat := 0.0
var _beats := 0
var _sweep: Array[String] = []

func start(card: Dictionary) -> bool:
	me = card
	_udp.set_broadcast_enabled(true)
	for i in PORTS:
		if _udp.bind(base + i) == OK:
			return true
	return false

func beat_now() -> void:
	_beat = 0.0

func _process(dt: float) -> void:
	while _udp.get_available_packet_count() > 0:
		var pkt := _udp.get_packet()
		var card := parse(pkt)
		if card.is_empty() or card.id == me.id:
			continue
		card.ip = _udp.get_packet_ip()
		card.udp = _udp.get_packet_port()
		card.seen = Time.get_ticks_msec()
		peers[card.id] = card
	for id in peers.keys():
		if Time.get_ticks_msec() - int(peers[id].seen) > TIMEOUT_MS:
			peers.erase(id)
	_beat -= dt
	if _beat <= 0.0:
		_beat = 0.6
		_beats += 1
		_send_beat()
	# barrido repartido en cuadros para no saturar la Wi-Fi
	if not _sweep.is_empty():
		var data := _payload()
		for _i in mini(24, _sweep.size()):
			_send(data, _sweep.pop_back(), base)

func _payload() -> PackedByteArray:
	var c := me.duplicate()
	c.app = "frente-lan"
	c.v = PROTO
	return JSON.stringify(c).to_utf8_buffer()

func _send_beat() -> void:
	var data := _payload()
	for p in peers.values():
		_send(data, p.ip, p.udp)
	for i in PORTS:
		_send(data, "127.0.0.1", base + i)
	if local_only:
		return
	_send(data, "255.255.255.255", base)
	if _beats % 4 == 1 and _sweep.is_empty():
		for ip in lan_ips():
			var base: String = ip.get_slice(".", 0) + "." + ip.get_slice(".", 1) + "." + ip.get_slice(".", 2) + "."
			for h in range(1, 255):
				if base + str(h) != ip:
					_sweep.append(base + str(h))

func _send(data: PackedByteArray, ip: String, port: int) -> void:
	if _udp.set_dest_address(ip, port) == OK:
		_udp.put_packet(data)

static func lan_ips() -> Array[String]:
	var out: Array[String] = []
	for iface in IP.get_local_interfaces():
		var n := str(iface.get("name", "")) + " " + str(iface.get("friendly", ""))
		var skip := false
		for s in SKIP_IFACES:
			if n.contains(s):
				skip = true
		if skip:
			continue
		for a in iface.get("addresses", []):
			if is_private(a) and not out.has(a):
				out.append(a)
	return out

static func is_private(ip: String) -> bool:
	var q := ip.split(".")
	if q.size() != 4:
		return false
	var a := int(q[0])
	var b := int(q[1])
	return a == 10 or (a == 192 and b == 168) or (a == 172 and b >= 16 and b <= 31)

## Lo que llega por la red no es confiable: se valida campo por campo.
static func parse(pkt: PackedByteArray) -> Dictionary:
	if pkt.size() > 1024 or pkt.is_empty() or pkt[0] != 123:
		return {}
	var j := JSON.new()
	if j.parse(pkt.get_string_from_utf8()) != OK or not j.data is Dictionary:
		return {}
	var d: Dictionary = j.data
	if d.get("app") != "frente-lan" or not d.get("id") is String or not d.get("name") is String:
		return {}
	for k in ["v", "score", "port", "free"]:
		if not (d.get(k) is float or d.get(k) is int):
			return {}
	return {"id": str(d.id).left(40), "name": str(d.name).left(16), "v": int(d.v),
		"score": clampi(int(d.score), 0, 99999), "state": str(d.get("state", "")).left(12),
		"port": clampi(int(d.port), 0, 65535), "free": int(d.free)}

func _exit_tree() -> void:
	_udp.close()
