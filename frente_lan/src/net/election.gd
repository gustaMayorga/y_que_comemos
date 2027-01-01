class_name Election
## Todos aplican la misma regla a la misma lista => todos eligen al mismo anfitrión.

static func better(a: Dictionary, b: Dictionary) -> bool:
	if int(a.score) != int(b.score):
		return int(a.score) > int(b.score)
	return str(a.id) < str(b.id) # desempate estable

static func pick(devices: Array) -> Dictionary:
	var best := {}
	for d in devices:
		if best.is_empty() or better(d, best):
			best = d
	return best
