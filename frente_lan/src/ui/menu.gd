class_name Menu
extends Control
## Menú y sala de espera.

signal quit_lobby
var _name: LineEdit
var _play: Button
var _info: Label
var _list: VBoxContainer
var _status: Label
var _box: VBoxContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.085, 0.10)
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(PRESET_FULL_RECT)
	add_child(cc)
	_box = VBoxContainer.new()
	_box.custom_minimum_size = Vector2(640, 0)
	_box.add_theme_constant_override("separation", 14)
	cc.add_child(_box)
	_label("FRENTE LAN", 60, Color(0.96, 0.66, 0.28))
	_info = _label("", 17, Color(0.72, 0.78, 0.84))
	_name = LineEdit.new()
	_name.max_length = 16
	_name.placeholder_text = "Tu nombre"
	_name.add_theme_font_size_override("font_size", 24)
	_name.custom_minimum_size.y = 56
	_name.text = _load_name()
	_box.add_child(_name)
	_list = VBoxContainer.new()
	_box.add_child(_list)
	_status = _label("", 18, Color(0.85, 0.88, 0.92))
	_play = Button.new()
	_play.add_theme_font_size_override("font_size", 28)
	_play.custom_minimum_size.y = 76
	_play.pressed.connect(_on_play)
	_box.add_child(_play)
	_label("v%s · Soldado: Microsoft Rocketbox (MIT) · Texturas y cielos: Poly Haven (CC0) · Motor: Godot" % ProjectSettings.get_setting("application/config/version"), 13, Color(0.5, 0.55, 0.6))
	Net.phase_changed.connect(func(_p): refresh())
	Net.lobby_changed.connect(refresh)
	refresh()

func _label(t: String, fs: int, c: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", c)
	_box.add_child(l)
	return l

func _load_name() -> String:
	var f := ConfigFile.new()
	return f.get_value("jugador", "nombre", "Jugador %d" % randi_range(10, 99)) if f.load("user://ajustes.cfg") == OK else "Jugador %d" % randi_range(10, 99)

func _on_play() -> void:
	if Net.phase == "menu":
		Net.my_name = _name.text.strip_edges() if _name.text.strip_edges() != "" else "Jugador"
		var f := ConfigFile.new()
		f.set_value("jugador", "nombre", Net.my_name)
		f.save("user://ajustes.cfg")
		if not Net.enter_lobby():
			_status.text = "No se pudo abrir la red local. Revisá los permisos de la app."
	else:
		Net.begin()

func refresh() -> void:
	var p := Net.profile
	_info.text = "Este teléfono: %d puntos · como anfitrión: hasta %d jugadores, %d combatientes" % [p.score,
		Capacity.host_params(p.score, p.ram_mb).max_players, Capacity.host_params(p.score, p.ram_mb).combatants]
	_name.visible = Net.phase == "menu"
	_play.disabled = Net.phase in ["starting", "joining"]
	_play.text = {"menu": "BUSCAR PARTIDA", "lobby": "EMPEZAR", "starting": "ELIGIENDO ANFITRIÓN…", "joining": "CONECTANDO…"}.get(Net.phase, "")
	for c in _list.get_children():
		c.queue_free()
	if Net.phase == "menu":
		_status.text = "Conectá todos los teléfonos a la misma Wi-Fi o al hotspot de uno de ellos."
		return
	var cands := Net.candidates()
	var win := Election.pick(cands)
	cands.sort_custom(Election.better)
	for d in cands:
		var l := Label.new()
		l.text = "%s %s%s   %d pts%s" % ["★" if d.id == win.id else "•", d.name, " (vos)" if d.id == Net.my_uid else "", d.score, "   anfitrión" if d.id == win.id else ""]
		l.add_theme_font_size_override("font_size", 22)
		_list.add_child(l)
	_status.text = "%d teléfono(s) en la sala. El más potente será el anfitrión; los lugares libres se llenan con bots." % cands.size()
