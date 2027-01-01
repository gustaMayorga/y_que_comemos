class_name Catalog
## Datos de armas, vehículos y escenarios. Agregar contenido = agregar una fila acá.

# kind: ray = bala simulada (velocidad, caída); proj = proyectil con explosión;
# melee = contacto; arc = rayo que salta; spray = chorro corto.
# cal/v0/drag/rof/mag: datos típicos del calibre (ver specs/008-balistica.md).
# recoil = [arriba, costado] en grados por disparo. kg afecta cuánto tarda en apuntar.
const WEAPONS := {
	"rifle":   {"name": "Fusil de asalto", "cal": "5,56×45 mm", "kind": "ray", "dmg": 30, "rof": 13.3, "mag": 30, "reload": 2.1, "reload_empty": 2.7, "range": 500.0, "v0": 900.0, "drag": 0.00105, "zones": true, "spread": 0.018, "ads": 0.0012, "pellets": 1, "auto": true, "zoom": 1.5, "recoil": [0.42, 0.16], "kg": 3.6},
	"smg":     {"name": "Subfusil", "cal": "9×19 mm", "kind": "ray", "dmg": 23, "rof": 13.3, "mag": 30, "reload": 1.8, "reload_empty": 2.4, "range": 250.0, "v0": 400.0, "drag": 0.0019, "zones": true, "spread": 0.022, "ads": 0.004, "pellets": 1, "auto": true, "zoom": 1.3, "recoil": [0.28, 0.16], "kg": 2.5},
	"shotgun": {"name": "Escopeta", "cal": "Cal. 12 · 9 postas", "kind": "ray", "dmg": 17, "rof": 1.25, "mag": 7, "reload": 3.0, "reload_empty": 3.6, "range": 80.0, "v0": 400.0, "drag": 0.0055, "zones": false, "spread": 0.045, "ads": 0.032, "pellets": 9, "auto": false, "zoom": 1.2, "recoil": [3.4, 0.7], "kg": 3.4},
	"sniper":  {"name": "Fusil de precisión", "cal": "7,62×51 mm", "kind": "ray", "dmg": 88, "rof": 0.83, "mag": 10, "reload": 2.9, "reload_empty": 3.6, "range": 900.0, "v0": 800.0, "drag": 0.00078, "zones": true, "spread": 0.05, "ads": 0.00015, "pellets": 1, "auto": false, "zoom": 6.0, "recoil": [3.0, 0.5], "kg": 6.0},
	"pistol":  {"name": "Pistola", "cal": "9×19 mm", "kind": "ray", "dmg": 25, "rof": 7.0, "mag": 17, "reload": 1.4, "reload_empty": 1.8, "range": 200.0, "v0": 375.0, "drag": 0.0019, "zones": true, "spread": 0.015, "ads": 0.005, "pellets": 1, "auto": false, "zoom": 1.25, "recoil": [0.9, 0.25], "kg": 0.9},
	"lmg":     {"name": "Ametralladora ligera", "cal": "5,56×45 mm", "kind": "ray", "dmg": 29, "rof": 13.3, "mag": 100, "reload": 5.0, "reload_empty": 5.8, "range": 550.0, "v0": 915.0, "drag": 0.00105, "zones": true, "spread": 0.034, "ads": 0.003, "pellets": 1, "auto": true, "zoom": 1.5, "recoil": [0.5, 0.26], "kg": 7.5},
	"rocket":  {"name": "Lanzacohetes", "cal": "Cohete 85 mm", "kind": "proj", "dmg": 190, "rof": 0.7, "mag": 1, "reload": 3.2, "range": 400.0, "spread": 0.002, "ads": 0.002, "pellets": 1, "auto": false, "zoom": 1.5, "speed": 90.0, "radius": 5.0, "gravity": 1.5, "recoil": [2.0, 0.6], "kg": 7.0},
	# Armas locas: reserve = munición total por vida
	"thunder": {"name": "Doble Trueno", "cal": "20 postas de un saque", "kind": "ray", "crazy": true, "dmg": 16, "rof": 1.4, "mag": 2, "reload": 1.9, "range": 60.0, "v0": 400.0, "drag": 0.0055, "spread": 0.085, "ads": 0.065, "pellets": 20, "auto": false, "zoom": 1.1, "recoil": [6.0, 1.2], "kg": 4.0, "reserve": 24},
	"saw":     {"name": "Motosierra", "cal": "Cuerpo a cuerpo", "kind": "melee", "crazy": true, "dmg": 26, "rof": 10.0, "mag": 200, "reload": 1.0, "range": 2.8, "spread": 0.0, "ads": 0.0, "pellets": 1, "auto": true, "zoom": 1.0, "recoil": [0.06, 0.3], "kg": 4.0, "reserve": 200},
	"plasma":  {"name": "Lanzaplasma", "cal": "Celda de plasma", "kind": "proj", "crazy": true, "dmg": 34, "rof": 9.0, "mag": 50, "reload": 2.2, "range": 200.0, "spread": 0.012, "ads": 0.006, "pellets": 1, "auto": true, "zoom": 1.3, "speed": 65.0, "radius": 1.8, "gravity": 0.0, "recoil": [0.15, 0.1], "kg": 4.0, "reserve": 150, "color": Color(0.25, 0.65, 1.0)},
	"sun":     {"name": "Sol Verde", "cal": "Antimateria, creemos", "kind": "proj", "crazy": true, "dmg": 420, "rof": 0.5, "mag": 1, "reload": 3.5, "range": 180.0, "spread": 0.0, "ads": 0.0, "pellets": 1, "auto": false, "zoom": 1.2, "speed": 20.0, "radius": 11.0, "gravity": 0.0, "recoil": [5.0, 1.0], "kg": 9.0, "reserve": 2, "color": Color(0.3, 1.0, 0.25), "aura": 11.0},
	"tesla":   {"name": "Rayo Tesla", "cal": "1,21 gigavatios", "kind": "arc", "crazy": true, "dmg": 13, "rof": 10.0, "mag": 60, "reload": 2.4, "range": 32.0, "spread": 0.16, "ads": 0.16, "pellets": 1, "auto": true, "zoom": 1.1, "recoil": [0.05, 0.1], "kg": 4.0, "reserve": 180, "color": Color(0.7, 0.6, 1.0)},
	"rail":    {"name": "Cañón de Riel", "cal": "Aguja a 2500 m/s", "kind": "ray", "crazy": true, "dmg": 130, "rof": 0.6, "mag": 1, "reload": 1.8, "range": 600.0, "v0": 2500.0, "drag": 0.0001, "spread": 0.004, "ads": 0.0, "pellets": 1, "auto": false, "zoom": 3.5, "recoil": [2.6, 0.4], "kg": 8.0, "reserve": 12, "pierce": 4, "color": Color(0.35, 1.0, 1.0)},
	"hole":    {"name": "Agujero Negro", "cal": "Singularidad de bolsillo", "kind": "proj", "crazy": true, "dmg": 260, "rof": 0.5, "mag": 1, "reload": 3.5, "range": 160.0, "spread": 0.0, "ads": 0.0, "pellets": 1, "auto": false, "zoom": 1.2, "speed": 34.0, "radius": 9.0, "gravity": 5.0, "recoil": [2.5, 0.5], "kg": 6.0, "reserve": 3, "color": Color(0.65, 0.2, 1.0), "hold": 2.6},
	"chicken": {"name": "Lanzagallinas", "cal": "Gallina de campo", "kind": "proj", "crazy": true, "dmg": 170, "rof": 1.6, "mag": 4, "reload": 2.6, "range": 200.0, "spread": 0.01, "ads": 0.01, "pellets": 1, "auto": false, "zoom": 1.1, "speed": 24.0, "radius": 5.5, "gravity": 9.81, "recoil": [1.2, 0.6], "kg": 3.0, "reserve": 16, "fuse": 2.4},
	"freeze":  {"name": "Congelador", "cal": "Nitrógeno líquido", "kind": "spray", "crazy": true, "dmg": 7, "rof": 10.0, "mag": 80, "reload": 2.4, "range": 14.0, "spread": 0.2, "ads": 0.2, "pellets": 1, "auto": true, "zoom": 1.0, "recoil": [0.02, 0.05], "kg": 5.0, "reserve": 240, "color": Color(0.7, 0.92, 1.0), "slow": 2.0},
	# Montadas en vehículos
	"mg":      {"name": "Ametralladora pesada", "cal": "12,7×99 mm", "kind": "ray", "dmg": 42, "rof": 9.2, "mag": 100, "reload": 4.0, "range": 900.0, "v0": 890.0, "drag": 0.0004, "zones": true, "spread": 0.006, "ads": 0.004, "pellets": 1, "auto": true, "zoom": 1.5, "recoil": [0.0, 0.0], "kg": 38.0},
	"cannon":  {"name": "Cañón", "cal": "120 mm", "kind": "proj", "dmg": 260, "rof": 0.5, "mag": 1, "reload": 2.8, "range": 500.0, "spread": 0.0, "ads": 0.0, "pellets": 1, "auto": false, "zoom": 2.5, "speed": 190.0, "radius": 6.0, "gravity": 4.0, "recoil": [0.0, 0.0], "kg": 0.0},
	"pod":     {"name": "Cohetes", "cal": "70 mm", "kind": "proj", "dmg": 90, "rof": 4.0, "mag": 8, "reload": 5.0, "range": 400.0, "spread": 0.012, "ads": 0.008, "pellets": 1, "auto": true, "zoom": 1.4, "speed": 110.0, "radius": 4.5, "gravity": 0.0, "recoil": [0.0, 0.0], "kg": 0.0},
	"bomb":    {"name": "Bombas", "cal": "250 kg", "kind": "proj", "dmg": 280, "rof": 2.0, "mag": 4, "reload": 7.0, "range": 500.0, "spread": 0.0, "ads": 0.0, "pellets": 1, "auto": false, "zoom": 1.0, "speed": 6.0, "radius": 10.0, "gravity": 9.81, "recoil": [0.0, 0.0], "kg": 0.0},
	"ram":     {"name": "Atropello", "cal": "", "kind": "melee", "dmg": 100, "rof": 3.0, "mag": 1, "reload": 0.0, "range": 12.0, "spread": 0.0, "ads": 0.0, "pellets": 1, "auto": true, "zoom": 1.0, "recoil": [0.0, 0.0], "kg": 0.0},
}
const REAL: Array[String] = ["rifle", "smg", "lmg", "shotgun", "sniper", "pistol", "rocket"]
const CRAZY: Array[String] = ["thunder", "saw", "plasma", "sun", "tesla", "rail", "hole", "chicken", "freeze"]
const INFANTRY: Array[String] = ["rifle", "smg", "lmg", "shotgun", "sniper", "pistol", "rocket", "thunder", "saw", "plasma", "sun", "tesla", "rail", "hole", "chicken", "freeze"]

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
