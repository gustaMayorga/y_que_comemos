class_name Capacity
## Traduce la potencia medida de cada teléfono en parámetros de partida.
## Funciones puras: mismas entradas => mismo resultado en todos los dispositivos.

const REF := 1000.0 ## puntaje de un teléfono de gama media (referencia a calibrar, ver spec 002)

## Puntaje total: pesa sobre todo la CPU, porque el trabajo extra del anfitrión es CPU.
static func score(cpu: float, cores: int, ram_mb: int) -> int:
	var core_f := clampf(cores / 8.0, 0.4, 1.25)
	var ram_f := clampf(ram_mb / 6000.0, 0.4, 1.3)
	return int(round(clampf(cpu, 50.0, 6000.0) * (0.7 + 0.2 * core_f + 0.1 * ram_f)))

## Cuántos bots puede simular este teléfono sin perder fluidez.
static func bot_budget(s: int) -> int:
	return clampi(int(s / 110.0), 1, 16)

static func host_params(s: int, ram_mb: int) -> Dictionary:
	var players := clampi(int(3 + s / 170.0), 2, 16)
	if ram_mb > 0 and ram_mb < 3000:
		players = mini(players, 6)
	var fighters := clampi(int(6 + s / 90.0), 6, 32)
	return {
		"max_players": players,
		"combatants": maxi(fighters - fighters % 2, players),
		"snapshot_hz": 30 if s >= 1800 else (20 if s >= 600 else 15),
	}

## Bots = lo que falta para llenar, sin pasar la suma de presupuestos del grupo.
static func bot_count(combatants: int, humans: int, budgets: Array) -> int:
	var total := 0
	for b in budgets:
		total += int(b)
	return clampi(combatants - humans, 0, total)

## Reparte bots en proporción al presupuesto. El anfitrión ya arbitra: pesa la mitad.
static func assign_bots(n: int, budgets: Dictionary, host_id: int) -> Dictionary:
	var out := {}
	var ids := budgets.keys()
	ids.sort()
	for id in ids:
		out[id] = 0
	for _i in n:
		var best = null
		var best_load := INF
		for id in ids:
			if int(out[id]) >= int(budgets[id]):
				continue # nadie simula más de lo que puede
			var w := maxf(0.5, float(budgets[id]) * (0.5 if id == host_id and ids.size() > 1 else 1.0))
			var l := (int(out[id]) + 1) / w
			if l < best_load:
				best_load = l
				best = id
		if best != null:
			out[best] += 1
	return out

static func graphics_tier(s: int, ram_mb: int) -> int:
	var t := 3 if s >= 1800 else (2 if s >= 900 else (1 if s >= 450 else 0))
	return mini(t, 1) if ram_mb > 0 and ram_mb < 3000 else t
