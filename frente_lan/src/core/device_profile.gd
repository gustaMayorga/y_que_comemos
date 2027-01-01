class_name DeviceProfile
## Mide el teléfono real (no confía en el nombre del modelo). Tarda ~0,2 s.

static func measure() -> Dictionary:
	var best := INF
	for _i in 5:
		best = minf(best, _work())
	# 1000 puntos = 24 ms para la carga de trabajo (estimación de gama media)
	var cpu := 1000.0 * 24000.0 / maxf(best, 1.0)
	var ram := int(OS.get_memory_info().get("physical", 0) / 1048576)
	if ram <= 0:
		ram = 4000 # algunos sistemas no lo informan
	var cores := OS.get_processor_count()
	return {
		"cpu": int(cpu), "cores": cores, "ram_mb": ram,
		"gpu": RenderingServer.get_video_adapter_name(),
		"model": OS.get_model_name(), "os": OS.get_name(),
		"score": Capacity.score(cpu, cores, ram),
	}

## Mezcla parecida a la del juego: vectores, diccionarios y llamadas.
static func _work() -> float:
	var t0 := Time.get_ticks_usec()
	var v := Vector3(1, 2, 3)
	var d := {}
	for i in 60000:
		v = (v + Vector3(0.1, 0.2, 0.3)).normalized() * 3.0
		if i % 8 == 0:
			d[i % 64] = v.x
	return float(Time.get_ticks_usec() - t0)
