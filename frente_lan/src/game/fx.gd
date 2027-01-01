class_name Fx
extends Node3D
## Efectos visuales y sonido sintetizado en el propio teléfono.

static var _snd := {}
var cam: Camera3D
var _pool: Array[AudioStreamPlayer3D] = []
var _pi := 0
var _live := 0

func _ready() -> void:
	if _snd.is_empty():
		var spec := {"rifle": [0.20, 0.45, 26.0], "smg": [0.13, 0.6, 34.0], "shotgun": [0.36, 0.3, 14.0], "sniper": [0.55, 0.35, 9.0], "pistol": [0.16, 0.5, 30.0],
			"rocket": [0.7, 0.12, 5.0], "mg": [0.16, 0.35, 26.0], "cannon": [0.9, 0.1, 6.0], "pod": [0.5, 0.15, 8.0], "bomb": [0.2, 0.06, 20.0], "boom": [1.5, 0.07, 3.4]}
		for k in spec:
			_snd[k] = _synth(spec[k][0], spec[k][1], spec[k][2])
	for i in 14:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 14.0
		p.max_distance = 260.0
		add_child(p)
		_pool.append(p)

## Ruido filtrado con caída exponencial + golpe grave.
static func _synth(dur: float, lp: float, decay: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(dur * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var y := 0.0
	for i in n:
		var t := float(i) / rate
		y += (randf_range(-1, 1) - y) * lp
		var v := (y * 1.6 / sqrt(lp) * 0.6 + sin(TAU * 62.0 * t * exp(-t * 4)) * 0.5) * exp(-t * decay)
		data.encode_s16(i * 2, int(clampf(v, -1, 1) * 30000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w

func _play(k: String, p: Vector3, db := 0.0) -> void:
	if cam == null or cam.global_position.distance_to(p) > 240.0:
		return
	var a := _pool[_pi]
	_pi = (_pi + 1) % _pool.size()
	a.stream = _snd[k]
	a.position = p
	a.volume_db = db
	a.pitch_scale = randf_range(0.93, 1.07)
	a.play()

func _flash(mesh: Mesh, m: Material, p: Vector3, life: float) -> MeshInstance3D:
	var n := Look.part(self, mesh, m, p)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_live += 1
	get_tree().create_timer(life).timeout.connect(func():
		_live -= 1
		n.queue_free())
	return n

func shot(k: String, from: Vector3, to: Vector3, own: bool) -> void:
	_play(k, from, -4.0 if own else 0.0)
	if _live > 90:
		return
	var glow := Look.mat(Color(1.0, 0.80, 0.42), 0.5, 0.0, 5.0)
	_flash(Look.ball(0.09, 6), glow, from, 0.04)
	var len := from.distance_to(to)
	if len > 4.0:
		var seg := minf(len * 0.6, 14.0)
		var d := (to - from) / len
		var n := _flash(Look.box(Vector3(0.025, 0.025, 1)), glow, from + d * (seg * 0.5 + minf(3.0, len * 0.3)), 0.05)
		if absf(d.y) < 0.99:
			n.look_at(n.position + d)
		n.scale.z = seg

func spark(p: Vector3, nrm: Vector3, flesh: bool) -> void:
	if _live > 90:
		return
	var c := Color(0.95, 0.35, 0.2) if flesh else Color(0.72, 0.66, 0.55)
	for i in 3:
		var n := _flash(Look.box(Vector3.ONE * 0.06), Look.mat(c), p, 0.25)
		n.create_tween().tween_property(n, "position", p + nrm * 0.5 + Vector3(randf_range(-0.4, 0.4), randf_range(-0.1, 0.5), randf_range(-0.4, 0.4)), 0.25)

func boom(p: Vector3, r: float) -> void:
	_play("boom", p, 6.0)
	var fire := StandardMaterial3D.new()
	fire.albedo_color = Color(1.0, 0.55, 0.15, 0.95)
	fire.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var b := _flash(Look.ball(1.0, 14), fire, p, 0.45)
	b.scale = Vector3.ONE * 0.3
	var tw := b.create_tween().set_parallel()
	tw.tween_property(b, "scale", Vector3.ONE * r * 0.62, 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(fire, "albedo_color", Color(0.5, 0.12, 0.03, 0.0), 0.42)
	for i in 6:
		var smoke := StandardMaterial3D.new()
		smoke.albedo_color = Color(0.17, 0.16, 0.15, 0.75)
		smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smoke.roughness = 1.0
		var s := _flash(Look.ball(0.8, 8), smoke, p + Vector3(randf_range(-1, 1), randf_range(0, 1), randf_range(-1, 1)), 1.8)
		var t2 := s.create_tween().set_parallel()
		t2.tween_property(s, "position", s.position + Vector3(randf_range(-1, 1) * r * 0.5, randf_range(1.5, 4.5), randf_range(-1, 1) * r * 0.5), 1.8).set_ease(Tween.EASE_OUT)
		t2.tween_property(s, "scale", Vector3.ONE * randf_range(1.5, 2.8), 1.8)
		t2.tween_property(smoke, "albedo_color:a", 0.0, 1.8)
