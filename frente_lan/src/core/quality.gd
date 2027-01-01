class_name Quality
## Busca la mejor imagen que el teléfono sostiene a los fps objetivo.
## Sube de a poco; si un nivel no se sostiene, no vuelve a intentarlo.

const MIN_SCALE := 0.55
var tier := 1
var scale := 0.85
var ceiling := 3
var _good := 0
var _bad := 0

func _init(start_tier := 1) -> void:
	tier = clampi(start_tier, 0, 3)

## Llamar una vez por segundo. Devuelve true si cambió algo.
func step(fps: float, target := 60.0) -> bool:
	if fps < target * 0.87:
		_good = 0
		_bad += 1
		if _bad < 2:
			return false
		_bad = 0
		if scale > MIN_SCALE + 0.01 and (scale > 0.75 or tier == 0):
			scale = maxf(MIN_SCALE, scale - 0.1)
			return true
		if tier > 0:
			tier -= 1
			ceiling = tier
			scale = 0.85
			return true
		return false
	_bad = 0
	if fps >= target * 0.95:
		_good += 1
		if _good >= 4:
			_good = 0
			if scale < 0.999:
				scale = minf(1.0, scale + 0.05)
				return true
			if tier < ceiling:
				tier += 1
				scale = 0.85
				return true
	else:
		_good = 0
	return false

func apply(vp: Viewport, env: Environment, sun: DirectionalLight3D) -> void:
	vp.scaling_3d_scale = scale
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][tier]
	sun.shadow_enabled = tier >= 1
	sun.directional_shadow_max_distance = [0.0, 45.0, 80.0, 130.0][tier]
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if tier >= 2 else DirectionalLight3D.SHADOW_ORTHOGONAL
	env.glow_enabled = tier >= 2
	if vp.is_inside_tree():
		vp.get_tree().call_group("detalle", "set_visible", tier >= 1)
