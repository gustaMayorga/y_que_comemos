class_name Wire
## Estado compacto de una entidad: 14 bytes. 44 entidades = 616 bytes (entra en un paquete).

const SIZE := 14
const POS := 40.0 # 2,5 cm de precisión, ±819 m

static func write(b: StreamPeerBuffer, id: int, p: Vector3, a: float, bb: float, c: float, flags: int) -> void:
	b.put_u8(id)
	for v in [p.x, p.y, p.z]:
		b.put_16(clampi(roundi(v * POS), -32768, 32767))
	for v in [a, bb, c]:
		b.put_16(clampi(roundi(wrapf(v, -PI, PI) / PI * 32767.0), -32767, 32767))
	b.put_u8(flags)

static func read_all(bytes: PackedByteArray) -> Array:
	var out := []
	if bytes.size() % SIZE != 0:
		return out
	var b := StreamPeerBuffer.new()
	b.data_array = bytes
	for _i in int(bytes.size() / float(SIZE)):
		var id := b.get_u8()
		var p := Vector3(b.get_16(), b.get_16(), b.get_16()) / POS
		var r := Vector3(b.get_16(), b.get_16(), b.get_16()) * PI / 32767.0
		out.append({"id": id, "pos": p, "rot": r, "flags": b.get_u8()})
	return out
