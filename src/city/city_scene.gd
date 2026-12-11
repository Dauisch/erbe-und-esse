extends Control
## Stadtansicht: 3D mit wählbarem Pixel-Filter und drehbarer Kamera.
## Maus: links ziehen = drehen/kippen, rechts ziehen = verschieben, Rad = Zoom.
## Touch: ein Finger = drehen/kippen, zwei Finger = Zoom und verschieben. Antippen zeigt das Gebäude.

const CityLayout := preload("res://src/city/city_layout.gd")
const CityView := preload("res://src/city/city_view.gd")
## Besonderheiten je Stadt (später in die Kartendaten)
const CITY_OPTS := {"koeln": {"cathedral": true, "bridge_town": true}}
## Bauweise je Landschaft: Bergisches Land mit Schieferhäusern, Westfalen mit Backstein
const STYLE := {"elberfeld": "bergisch", "siegen": "bergisch", "muenster": "westfaelisch", "soest": "westfaelisch", "dortmund": "westfaelisch", "bochum": "westfaelisch", "essen": "westfaelisch"}
## Befestigung um 1836: Mauer stand noch, schon geschleift (Promenade) oder offene Stadt
const WALL := {"muenster": "promenade", "duesseldorf": "promenade", "bonn": "promenade", "elberfeld": "none", "bochum": "none"}
const INDUSTRY := ["weaver", "ironworks", "steelworks", "machine_works", "chemical_works", "dyehouse", "sawmill", "brickworks"]
const PAPER := Color("efe4cc")
const INK := Color("2b2118")
const RED := Color("8c2d1f")

var region := "koeln"
var year := 1836
var view_pop := 3000
var pixel := 1

var _svc: SubViewportContainer
var _vp: SubViewport
var _world: Node3D
var _cam: Camera3D
var _view: Node3D
var _title: Label
var _info: Label
var _target := Vector3(-4, 0, 0)
var _yaw := 0.6
var _pitch := 0.75
var _dist := 150.0
var _touches := {}
var _press_pos := Vector2.ZERO
var _moved := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if Engine.has_singleton("Game") or get_node_or_null("/root/Game") != null:
		var g = get_node("/root/Game")
		region = g.city_region
		var r: Dictionary = g.sim.state.regions[region]
		year = 1880 if g.sim.state.year >= 1870 else 1836
		view_pop = clampi(int(r["pop"] / 8.0), 800, 16000)
	_svc = SubViewportContainer.new()
	_svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_svc.stretch = true
	_svc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_svc)
	_vp = SubViewport.new()
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.positional_shadow_atlas_size = 2048
	_svc.add_child(_vp)
	_world = Node3D.new()
	_vp.add_child(_world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("a9c6d8")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("d8d4c8")
	env.environment.ambient_light_energy = 0.35
	env.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment.tonemap_exposure = 1.0
	_world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 0.75
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 400
	_world.add_child(sun)
	_cam = Camera3D.new()
	_cam.fov = 40
	_cam.far = 2000
	_world.add_child(_cam)
	_build_ui()
	_rebuild()


func _build_ui() -> void:
	var bar := HBoxContainer.new()
	bar.position = Vector2(16, 12)
	bar.add_theme_constant_override("separation", 10)
	add_child(bar)
	var back := _button("← " + tr("UI_BACK"))
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://src/ui/main.tscn"))
	bar.add_child(back)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 24)
	_title.add_theme_color_override("font_color", INK)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _paper())
	panel.add_child(_title)
	bar.add_child(panel)
	for y in [1836, 1880]:
		var b := _button(str(y))
		b.pressed.connect(func(): year = y; _rebuild())
		bar.add_child(b)
	bar.add_child(_button_label(tr("UI_PIXEL")))
	for p in [1, 2, 3, 4]:
		var b := _button(str(p))
		b.pressed.connect(func(): pixel = p; _svc.stretch_shrink = p)
		bar.add_child(b)
	var ip := PanelContainer.new()
	ip.add_theme_stylebox_override("panel", _paper())
	ip.position = Vector2(16, 80)
	ip.custom_minimum_size = Vector2(380, 0)
	add_child(ip)
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.add_theme_color_override("font_color", INK)
	_info.add_theme_font_size_override("font_size", 16)
	ip.add_child(_info)


func _rebuild() -> void:
	if _view != null:
		_view.queue_free()
	var layout = CityLayout.build(year, view_pop, city_opts())
	_view = CityView.new()
	_view.style = STYLE.get(region, "")
	_view.build(layout)
	_world.add_child(_view)
	_title.text = "%s %d · %d %s" % [tr("REGION_" + region.to_upper()), year, layout.count, tr("UI_HOUSES")]
	_info.text = tr("UI_CITY_HELP")
	_update_cam()


## Was die Stadt zeigt, folgt der Wirtschaft der Region: Zechen, Fabriken, Bahn, Fluss
func city_opts() -> Dictionary:
	var o: Dictionary = CITY_OPTS.get(region, {}).duplicate()
	o["cathedral"] = o.get("cathedral", false)
	o["wall"] = WALL.get(region, "wall")
	# jede Stadt bekommt ihren eigenen Grundriss (Köln bleibt wie im Probebild)
	o["seed"] = 0 if region == "koeln" else absi(hash(region)) % 100000
	var g = get_node_or_null("/root/Game")
	if g == null:
		return o
	var r: Dictionary = g.sim.state.regions[region]
	o["river"] = "big" if r["river"] else "small"
	var mines := 0
	var ind := 0
	for b in r["buildings"]:
		if b["type"] == "coal_mine" or b["type"] == "iron_mine":
			mines += b["level"]
		elif b["type"] in INDUSTRY:
			ind += b["level"]
	o["mine"] = mines > 0
	o["factories"] = clampi(ind / 25, 0, 4) if year >= 1880 else clampi(ind / 40, 0, 2)
	o["rail"] = year >= 1880 or g.sim.state.techs.has("railway")
	var lms := []
	for l in g.sim.state.landmarks:
		if l["done"] and l["region"] == region:
			lms.append(l["id"])
	o["landmarks"] = lms
	return o


func _update_cam() -> void:
	_pitch = clampf(_pitch, 0.15, 1.45)
	_dist = clampf(_dist, 20.0, 420.0)
	var off := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch)) * _dist
	_cam.position = _target + off
	_cam.look_at(_target, Vector3.UP)


func _gui_input(e: InputEvent) -> void:
	pass


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_dist *= 0.9
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_dist *= 1.1
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_press_pos = e.position
				_moved = 0.0
			elif _moved < 8.0:
				_tap(e.position)
		_update_cam()
	elif e is InputEventMouseMotion and _touches.is_empty():
		if e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_rotate(e.relative)
		elif e.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
			_pan(e.relative)
	elif e is InputEventScreenTouch:
		if e.pressed:
			_touches[e.index] = e.position
		else:
			_touches.erase(e.index)
	elif e is InputEventScreenDrag:
		if _touches.size() >= 2 and _touches.has(e.index):
			var other := -1
			for k in _touches:
				if k != e.index:
					other = k
					break
			var before: float = (_touches[e.index] as Vector2).distance_to(_touches[other])
			_touches[e.index] = e.position
			var after: float = (e.position as Vector2).distance_to(_touches[other])
			if after > 1.0:
				_dist *= before / after
			_pan(e.relative * 0.5)
		elif _touches.has(e.index):
			_touches[e.index] = e.position
		_update_cam()


func _rotate(rel: Vector2) -> void:
	_moved += rel.length()
	_yaw -= rel.x * 0.006
	_pitch += rel.y * 0.004
	_update_cam()


func _pan(rel: Vector2) -> void:
	_moved += rel.length()
	var k := _dist * 0.0016
	var right := Vector3(cos(_yaw), 0, -sin(_yaw))
	var fwd := Vector3(sin(_yaw), 0, cos(_yaw))
	_target -= (right * rel.x + fwd * rel.y) * k
	_update_cam()


## Geräusch je Gebäudetyp (selbst erzeugt mit tools/make_sounds.py)
const SOUNDS := {"sawmill": "saege", "factory": "hammer", "engine_works": "hammer", "mine": "hammer", "dom": "glocke", "church": "glocke", "townhall": "glocke",
	"fountain": "wasser", "watertower": "wasser", "harbour": "wasser", "well": "wasser", "station": "pfeife", "rail": "pfeife", "gasworks": "pfeife"}
var _player: AudioStreamPlayer


func _play_sound(key: String) -> void:
	var name: String = SOUNDS.get(key, "tuer")
	var path := "res://assets/sounds/%s.wav" % name
	if not ResourceLoader.exists(path):
		return
	if _player == null:
		_player = AudioStreamPlayer.new()
		_player.volume_db = -6.0
		add_child(_player)
	_player.stream = load(path)
	_player.play()


func _tap(pos: Vector2) -> void:
	var p := pos / float(_svc.stretch_shrink)
	var from := _cam.project_ray_origin(p)
	var dir := _cam.project_ray_normal(p)
	if absf(dir.y) < 0.001:
		return
	var hit := from + dir * (-from.y / dir.y)
	var info: Array = _view.info_at(hit)
	_info.text = tr("UI_CITY_HELP") if info.is_empty() else "%s\n%s\n\n%s" % info
	if not info.is_empty():
		_play_sound(_view.last_key)


## Für Bildschirmfotos: Jahr, Einwohner, Kamera setzen
func screenshot_setup(args: Array) -> void:
	if args.size() > 0:
		year = int(args[0])
	if args.size() > 1:
		view_pop = int(args[1])
	if args.size() > 2:
		_dist = float(args[2])
	if args.size() > 3:
		_pitch = float(args[3])
	if args.size() > 4:
		region = String(args[4])
	_rebuild()


func _paper() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = PAPER
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	return sb


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(56, 48)
	b.add_theme_font_size_override("font_size", 17)
	return b


func _button_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", INK)
	l.add_theme_font_size_override("font_size", 17)
	return l
