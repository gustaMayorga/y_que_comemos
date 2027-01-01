class_name Ballistics
## Balística externa simplificada: gravedad + rozamiento v' = -k·v² (v decae exp(-k·d)).

const G := 9.81
const SOUND := 343.0
enum Zone { TORSO, HEAD, LEGS }
const ZONE_MULT := [1.0, 2.6, 0.7]

static func step(p: Vector3, v: Vector3, k: float, dt: float) -> Array:
	# dos medios pasos alcanzan: a 60 Hz el error es de milímetros
	var h := dt * 0.5
	for _i in 2:
		v += (Vector3.DOWN * G - v * v.length() * k) * h
		p += v * h
	return [p, v]

static func speed_at(w: Dictionary, d: float) -> float:
	return w.v0 * exp(-w.drag * d)

static func flight_time(w: Dictionary, d: float) -> float:
	if w.drag <= 0.0:
		return d / w.v0
	return (exp(w.drag * d) - 1.0) / (w.drag * w.v0)

static func drop(w: Dictionary, d: float) -> float:
	var t := flight_time(w, d)
	return 0.5 * G * t * t

## El daño sigue a la energía (v²), con piso: una bala lenta igual hiere.
static func damage(w: Dictionary, d: float, zone: int) -> float:
	var energy := 1.0
	if w.has("drag"):
		energy = maxf(0.35, exp(-2.0 * w.drag * d))
	return w.dmg * energy * (ZONE_MULT[clampi(zone, 0, 2)] if w.get("zones", false) else 1.0)

static func zone_at(height: float) -> int:
	return Zone.HEAD if height > 1.52 else (Zone.LEGS if height < 0.85 else Zone.TORSO)

static func sound_delay(d: float) -> float:
	return d / SOUND

## Punto de la trayectoria más cercano al oído.
static func passes_near(from: Vector3, to: Vector3, ear: Vector3) -> Vector3:
	return Geometry3D.get_closest_point_to_segment(ear, from, to)

## Punto al que apuntar: adelanta según el vuelo del proyectil y compensa la caída.
static func solve(w: Dictionary, from: Vector3, at: Vector3, vel: Vector3) -> Vector3:
	var p := at
	for _i in 2: # la segunda vuelta corrige con la distancia ya adelantada
		var d := from.distance_to(p)
		if w.kind == "ray":
			p = at + vel * flight_time(w, d)
		elif w.kind == "proj":
			p = at + vel * (d / w.speed)
	var dist := from.distance_to(p)
	if w.kind == "ray":
		p.y += drop(w, dist)
	elif w.kind == "proj":
		var t: float = dist / w.speed
		p.y += 0.5 * w.gravity * t * t
	return p

## Con una bala en recámara el cargador nuevo suma una más.
static func refill(w: Dictionary, left: int, spare_n: int) -> int:
	if spare_n >= 0:
		return mini(w.mag, left + spare_n)
	return w.mag + (1 if left > 0 and w.has("reload_empty") and w.mag > 1 else 0)
