class_name Rig
## Esqueleto del soldado: pose de brazos por cinemática inversa para que las manos
## agarren de verdad cada arma. Se resuelve una vez por arma, no en cada cuadro.

const DIR := "res://assets/soldier/"
static var _rest := {} ## hueso -> Transform3D global en reposo
static var _mats := {}

static func skeleton() -> Skeleton3D:
	var sk: Skeleton3D = load(DIR + "skeleton.scn").instantiate()
	if _rest.is_empty():
		for i in sk.get_bone_count():
			_rest[sk.get_bone_name(i)] = sk.get_bone_global_rest(i)
	return sk

static func material(team: int) -> StandardMaterial3D:
	if not _mats.has(team):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(DIR + ("azul.jpg" if team == 0 else "naranja.jpg"))
		m.normal_enabled = true
		m.normal_texture = load(DIR + "normal.png")
		m.roughness = 0.82
		m.metallic_specular = 0.3
		_mats[team] = m
	return _mats[team]

static func skin_mesh(sk: Skeleton3D, file: String, team: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = load(DIR + file)
	mi.skin = load(DIR + "skin.res")
	mi.material_override = material(team)
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	return mi

static func _set_global(sk: Skeleton3D, bone: String, b: Basis, parent: Basis) -> void:
	sk.set_bone_pose_rotation(sk.find_bone(bone), (parent.inverse() * b).get_rotation_quaternion())

static func _look(dir: Vector3, up: Vector3) -> Basis:
	var z := dir.normalized()
	var x := up.cross(z).normalized()
	return Basis(x, z.cross(x), z)

## Devuelve cuánto le faltó al brazo para llegar (m).
## target en espacio del esqueleto; fingers = hacia dónde apuntan los dedos; palm = hacia dónde mira la palma.
static func arm(sk: Skeleton3D, side: String, target: Vector3, fingers: Vector3, palm: Vector3, curl: float, pole: Vector3) -> float:
	var p := "Bip01 %s " % side
	var U: Transform3D = _rest[p + "UpperArm"]
	var F: Transform3D = _rest[p + "Forearm"]
	var H: Transform3D = _rest[p + "Hand"]
	var idx: Vector3 = _rest[p + "Finger1"].origin
	var mid: Vector3 = _rest[p + "Finger2"].origin
	var pinky: Vector3 = _rest[p + "Finger4"].origin
	var rest_f := (mid - H.origin).normalized()
	# palma en reposo: mira hacia el cuerpo y abajo
	var rest_p := rest_f.cross(idx - pinky).normalized()
	if rest_p.dot(Vector3(-signf(U.origin.x), -0.6, 0)) < 0.0:
		rest_p = -rest_p
	var hand_rot := _look(fingers, palm) * _look(rest_f, rest_p).inverse()
	# target es el centro de la palma: la muñeca queda detrás
	var wrist := target - hand_rot * ((mid - H.origin) * 0.85 + rest_p * 0.025)
	var l1 := U.origin.distance_to(F.origin)
	var l2 := F.origin.distance_to(H.origin)
	var d := wrist - U.origin
	var len := clampf(d.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.002)
	d = d.normalized()
	var along := (l1 * l1 - l2 * l2 + len * len) / (2.0 * len)
	var perp := (pole - d * pole.dot(d)).normalized()
	var elbow := U.origin + d * along + perp * sqrt(maxf(0.0, l1 * l1 - along * along))
	var end := U.origin + d * len
	var ub := Basis(Quaternion((F.origin - U.origin).normalized(), (elbow - U.origin).normalized())) * U.basis
	var fb := Basis(Quaternion((H.origin - F.origin).normalized(), (end - elbow).normalized())) * F.basis
	var hb := hand_rot * H.basis
	_set_global(sk, p + "UpperArm", ub, _rest[p + "Clavicle"].basis)
	_set_global(sk, p + "Forearm", fb, ub)
	_set_global(sk, p + "Hand", hb, fb)
	# dedos: curvar alrededor del eje de los nudillos
	var axis := rest_f.cross(rest_p).normalized()
	for n in ["1", "11", "12", "2", "21", "22", "3", "31", "32", "4", "41", "42"]:
		_curl(sk, p + "Finger" + n, axis, curl * (0.75 if n.length() == 1 else 1.0))
	_curl(sk, p + "Finger01", axis, curl * 0.45)
	return end.distance_to(wrist)

static func _curl(sk: Skeleton3D, bone: String, axis: Vector3, ang: float) -> void:
	var i := sk.find_bone(bone)
	if i < 0:
		return
	var local: Vector3 = (_rest[bone].basis.inverse() * axis).normalized()
	sk.set_bone_pose_rotation(i, sk.get_bone_rest(i).basis.get_rotation_quaternion() * Quaternion(local, ang))

## Las dos manos sobre el arma. gun: transformación del arma en espacio del esqueleto.
static func hold(sk: Skeleton3D, key: String, gun: Transform3D, left_off := Vector3.ZERO) -> float:
	var inf: Dictionary = GunModel.get_gun(key).info
	var b := gun.basis
	var fwd := -b.z
	var right := b.x
	var miss := arm(sk, "R", gun * Vector3(0.0, -0.045, 0.0), (fwd + b.y * 0.15 - right * 0.25).normalized(), -right, 1.05, Vector3(-0.7, -1, -0.2))
	var l: Vector2 = inf.left
	var left := _left(sk, key, gun, l, left_off)
	for _i in 3: # si no llega, toma el guardamano más cerca del cuerpo
		if left < 0.005 or l.x < 0.12:
			break
		l.x = maxf(0.10, l.x - left * 1.15)
		left = _left(sk, key, gun, l, left_off)
	return maxf(miss, left)

static func _left(sk: Skeleton3D, key: String, gun: Transform3D, l: Vector2, off: Vector3) -> float:
	var b := gun.basis
	var fwd := -b.z
	var right := b.x
	var at := gun * Vector3(0.0, l.y, -l.x) + off
	if key == "pistol":
		return arm(sk, "L", at + b * Vector3(-0.012, 0, -0.01), (fwd * 0.8 + right * 0.5).normalized(), right, 0.95, Vector3(0.7, -1, -0.2))
	if key == "saw":
		return arm(sk, "L", at, right, -b.y, 1.1, Vector3(0.8, -0.4, 0))
	if key in ["rocket", "rifle", "sun", "hole", "freeze"]: # empuñadura vertical
		return arm(sk, "L", at, (fwd * 0.6 + right * 0.8).normalized(), right, 1.05, Vector3(0.7, -1, 0))
	# mano por debajo del guardamano
	return arm(sk, "L", at + b * Vector3(-0.005, -0.012, 0), (fwd * 0.55 + right * 0.75 + b.y * 0.2).normalized(), (b.y + right * 0.45).normalized(), 1.0, Vector3(0.6, -1, 0))

## Dónde lleva el arma un soldado, en espacio del esqueleto.
static func carry(wkey: String) -> Transform3D:
	var t := Transform3D(Basis(Vector3.UP, PI), Vector3(-0.085, 1.385, 0.245))
	match wkey:
		"saw": t.origin = Vector3(-0.10, 1.08, 0.36)
		"pistol": t.origin = Vector3(-0.03, 1.46, 0.48)
		"rocket": t.origin = Vector3(-0.19, 1.45, 0.25)
		"sun", "chicken", "freeze", "hole": t.origin = Vector3(-0.10, 1.25, 0.28)
	return t
