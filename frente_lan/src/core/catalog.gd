class_name Catalog
## Datos de armas, vehículos y escenarios. Agregar contenido = agregar una fila acá.

# kind: ray = impacto instantáneo; proj = proyectil con explosión.
const WEAPONS := {
	"rifle":   {"name": "Fusil", "kind": "ray", "dmg": 24, "rof": 10.0, "mag": 30, "reload": 2.0, "range": 160.0, "spread": 0.012, "pellets": 1, "auto": true, "zoom": 1.6},
	"smg":     {"name": "Subfusil", "kind": "ray", "dmg": 17, "rof": 15.0, "mag": 35, "reload": 1.7, "range": 80.0, "spread": 0.028, "pellets": 1, "auto": true, "zoom": 1.3},
	"shotgun": {"name": "Escopeta", "kind": "ray", "dmg": 13, "rof": 1.3, "mag": 7, "reload": 2.6, "range": 35.0, "spread": 0.07, "pellets": 8, "auto": false, "zoom": 1.2},
	"sniper":  {"name": "Francotirador", "kind": "ray", "dmg": 95, "rof": 0.9, "mag": 5, "reload": 3.0, "range": 400.0, "spread": 0.001, "pellets": 1, "auto": false, "zoom": 5.0},
	"pistol":  {"name": "Pistola", "kind": "ray", "dmg": 30, "rof": 5.0, "mag": 12, "reload": 1.2, "range": 60.0, "spread": 0.014, "pellets": 1, "auto": false, "zoom": 1.3},
	"rocket":  {"name": "Lanzacohetes", "kind": "proj", "dmg": 170, "rof": 0.7, "mag": 1, "reload": 2.8, "range": 300.0, "spread": 0.0, "pellets": 1, "auto": false, "zoom": 1.6, "speed": 55.0, "radius": 5.0, "gravity": 0.0},
	# Montadas en vehículos
	"mg":      {"name": "Ametralladora", "kind": "ray", "dmg": 20, "rof": 11.0, "mag": 100, "reload": 3.0, "range": 200.0, "spread": 0.015, "pellets": 1, "auto": true, "zoom": 1.4},
	"cannon":  {"name": "Cañón", "kind": "proj", "dmg": 220, "rof": 0.5, "mag": 1, "reload": 2.2, "range": 400.0, "spread": 0.0, "pellets": 1, "auto": false, "zoom": 2.0, "speed": 120.0, "radius": 6.0, "gravity": 4.0},
	"pod":     {"name": "Cohetes", "kind": "proj", "dmg": 90, "rof": 4.0, "mag": 8, "reload": 5.0, "range": 300.0, "spread": 0.015, "pellets": 1, "auto": true, "zoom": 1.4, "speed": 80.0, "radius": 4.5, "gravity": 0.0},
	"bomb":    {"name": "Bombas", "kind": "proj", "dmg": 260, "rof": 2.0, "mag": 4, "reload": 7.0, "range": 400.0, "spread": 0.0, "pellets": 1, "auto": false, "zoom": 1.0, "speed": 6.0, "radius": 9.0, "gravity": 18.0},
	"ram":     {"name": "Atropello", "kind": "ray", "dmg": 100, "rof": 3.0, "mag": 1, "reload": 0.0, "range": 12.0, "spread": 0.0, "pellets": 1, "auto": true, "zoom": 1.0},
}
const INFANTRY: Array[String] = ["rifle", "smg", "shotgun", "sniper", "pistol", "rocket"]

# model: ground | hover | plane. remote: se pilotea a distancia, el cuerpo queda en el lugar.
const VEHICLES := {
	"buggy": {"name": "Buggy", "model": "ground", "hp": 350, "speed": 24.0, "accel": 14.0, "turn": 2.0, "weapons": ["mg"], "size": Vector3(2.0, 1.3, 3.6), "remote": false, "armor": 1.0},
	"tank":  {"name": "Tanque", "model": "ground", "hp": 1100, "speed": 11.0, "accel": 6.0, "turn": 1.1, "weapons": ["cannon", "mg"], "size": Vector3(3.2, 2.1, 5.6), "remote": false, "armor": 0.25},
	"heli":  {"name": "Helicóptero", "model": "hover", "hp": 600, "speed": 28.0, "accel": 12.0, "turn": 2.0, "weapons": ["mg", "pod"], "size": Vector3(2.2, 2.2, 6.0), "remote": false, "armor": 0.7},
	"plane": {"name": "Avión", "model": "plane", "hp": 450, "speed": 62.0, "accel": 13.0, "turn": 1.25, "weapons": ["mg", "bomb"], "size": Vector3(3.0, 1.6, 7.0), "remote": false, "armor": 1.0},
	"drone": {"name": "Dron", "model": "hover", "hp": 60, "speed": 17.0, "accel": 20.0, "turn": 4.0, "weapons": ["pod"], "size": Vector3(0.9, 0.4, 0.9), "remote": true, "armor": 1.0},
}
const MAPS: Array[String] = ["Medanal", "Puerto Niebla"]

const SOLDIER_HP := 100
const VEHICLE_ID_BASE := 100 ## ids < 100: soldados; >= 100: vehículos

static func weapon_index(key: String) -> int:
	return WEAPONS.keys().find(key)

static func weapon_key(idx: int) -> String:
	var k := WEAPONS.keys()
	return k[idx] if idx >= 0 and idx < k.size() else ""
