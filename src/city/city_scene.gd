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
var _build_mode := false
var _build_btn: Button
var _road_btn: Button
var _road_mode := false
var _road_pts: Array = []    # Vector2: Start, Ende, Kurvenpunkt
var _road_marks: Node3D
var _menu: PanelContainer
var _layout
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
	if get_node_or_null("/root/Game") != null:
		_build_btn = _button(tr("UI_CITY_BUILD"))
		_build_btn.toggle_mode = true
		_build_btn.toggled.connect(func(on: bool):
			_build_mode = on
			if on and _road_btn.button_pressed:
				_road_btn.button_pressed = false
			_close_menu()
			_info.text = tr("UI_CITY_BUILD_HELP") if on else tr("UI_CITY_HELP"))
		bar.add_child(_build_btn)
		_road_btn = _button(tr("UI_CITY_ROAD"))
		_road_btn.toggle_mode = true
		_road_btn.toggled.connect(func(on: bool):
			_road_mode = on
			if on and _build_btn.button_pressed:
				_build_btn.button_pressed = false
			_road_reset()
			_info.text = tr("UI_ROAD_HELP") if on else tr("UI_CITY_HELP"))
		bar.add_child(_road_btn)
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
	_layout = layout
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
	var plots := []
	for pl in g.sim.family_plots(region):
		plots.append({"type": pl["type"], "x": pl["x"], "z": pl["z"], "cat": g.sim.data.buildings[pl["type"]]["category"]})
	o["plots"] = plots
	o["cleared"] = g.sim.state.regions[region].get("cleared", [])
	var roads := []
	for rd in g.sim.state.regions[region].get("roads", []):
		roads.append(rd["pts"])
	o["roads"] = roads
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
const SOUNDS := {"bauplatz": "hammer", "sawmill": "saege", "factory": "hammer", "engine_works": "hammer", "mine": "hammer", "dom": "glocke", "church": "glocke", "townhall": "glocke",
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
	_close_menu()
	if _road_mode:
		_road_tap(hit, pos)
		return
	var info: Array = _view.info_at(hit)
	if _build_mode and (info.is_empty() or _view.last_key == "bauplatz"):
		_open_menu(hit, pos)
		return
	if _build_mode and _view.last_key in HOUSE_KINDS:
		_open_clear_menu(hit, pos)
		return
	_info.text = tr("UI_CITY_HELP") if info.is_empty() else "%s\n%s\n\n%s" % info
	if not info.is_empty():
		_play_sound(_view.last_key)


## Lage des Grundstücks: 1 am Marktplatz, 0 am Stadtrand
func land_value(hit: Vector3) -> float:
	if _layout == null:
		return 0.0
	var d := Vector2(hit.x, hit.z).distance_to(_layout.M)
	return clampf(1.0 - d / maxf(1.0, _layout.Rr), 0.0, 1.0)


## Standortvorteil: am Fluss (Schiffe) und an der Bahn je +10 % mehr Ertrag
func site_value(hit: Vector3) -> Dictionary:
	var out := {"river": false, "rail": false, "factor": 1.0}
	if _layout == null:
		return out
	out["river"] = hit.z < -23.0 + 16.0
	for sp in _layout.specials:
		if sp.type == "rail" and absf(hit.z - sp.z) < 14.0:
			out["rail"] = true
	out["factor"] = 1.0 + (0.1 if out["river"] else 0.0) + (0.1 if out["rail"] else 0.0)
	return out


const HOUSE_KINDS := ["timber", "burgher", "brick", "grunder", "shop", "villa", "tenement"]


## Abriss: mit den Bewohnern verhandeln (Entschädigung, neues Haus versprechen, räumen)
func _open_clear_menu(hit: Vector3, screen: Vector2) -> void:
	var g = get_node_or_null("/root/Game")
	if g == null:
		return
	var sim = g.sim
	_menu = PanelContainer.new()
	_menu.add_theme_stylebox_override("panel", _paper())
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_menu.add_child(box)
	var head := Label.new()
	head.text = tr("UI_CLEAR_HEAD")
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.custom_minimum_size = Vector2(360, 0)
	head.add_theme_color_override("font_color", RED)
	head.add_theme_font_size_override("font_size", 17)
	box.add_child(head)
	for deal in ["pay", "promise", "force"]:
		var t: Dictionary = sim.clear_terms(deal)
		var b := Button.new()
		b.text = tr("UI_CLEAR_" + deal.to_upper()) % [_num(float(t["cost"])), int(t["prestige"])]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(360, 48)
		b.add_theme_font_size_override("font_size", 15)
		b.disabled = sim.state.treasury < float(t["cost"])
		b.pressed.connect(func(): _clear_here(deal, hit))
		box.add_child(b)
	add_child(_menu)
	var vs := get_viewport_rect().size
	_menu.position = Vector2(clampf(screen.x + 12, 0, vs.x - 400), clampf(screen.y - 40, 70, vs.y - 260))


func _clear_here(deal: String, hit: Vector3) -> void:
	var g = get_node("/root/Game")
	var ok: bool = g.command({"type": "clear", "region": region, "pos": [hit.x, hit.z], "deal": deal})
	_close_menu()
	if ok:
		_play_sound("factory")
		_rebuild()
		_info.text = tr("UI_CLEARED")


func _close_menu() -> void:
	if _menu != null:
		_menu.queue_free()
		_menu = null


## Liste der Betriebe, die man auf diesem Grundstück bauen kann (mit Bodenpreis)
func _open_menu(hit: Vector3, screen: Vector2) -> void:
	var g = get_node_or_null("/root/Game")
	if g == null:
		return
	var sim = g.sim
	var land := land_value(hit)
	_menu = PanelContainer.new()
	_menu.add_theme_stylebox_override("panel", _paper())
	var outer := VBoxContainer.new()
	_menu.add_child(outer)
	var head := Label.new()
	var site := site_value(hit)
	head.text = "%s %d %%" % [tr("UI_LAND"), roundi(land * 100)]
	if site["river"]:
		head.text += "\n" + tr("UI_SITE_RIVER")
	if site["rail"]:
		head.text += "\n" + tr("UI_SITE_RAIL")
	head.add_theme_color_override("font_color", RED)
	head.add_theme_font_size_override("font_size", 17)
	outer.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(340, minf(460.0, get_viewport_rect().size.y - 200.0))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	scroll.add_child(box)
	var n := 0
	# beste Rendite zuerst
	var rows := []
	for bid in sim.data.building_ids():
		if not sim.allowed_here(region, bid) or not sim.has_room(region, bid):
			continue
		var c: float = sim.build_cost(bid) + sim.plot_cost(bid, land)
		rows.append([bid, c, sim.expected_profit(region, bid, sim.best_stage(bid)) * float(site["factor"]) * 52.0 / maxf(1.0, c)])
	rows.sort_custom(func(a, b): return a[2] > b[2])
	for row in rows:
		var bid: String = row[0]
		var cost: float = row[1]
		var roi: float = row[2]
		var b := Button.new()
		b.text = "%s   %s   %d %%" % [tr("BLD_" + bid.to_upper()), _num(cost), roundi(roi * 100)]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(320, 40)
		b.add_theme_font_size_override("font_size", 15)
		b.disabled = sim.state.treasury < cost
		b.pressed.connect(func(): _build_here(bid, hit, land))
		box.add_child(b)
		n += 1
	if n == 0:
		var l := Label.new()
		l.text = tr("UI_NOTHING_TO_BUILD")
		l.add_theme_color_override("font_color", INK)
		box.add_child(l)
	add_child(_menu)
	var vs := get_viewport_rect().size
	_menu.position = Vector2(clampf(screen.x + 12, 0, vs.x - 380), clampf(screen.y - 40, 70, maxf(70.0, vs.y - 560.0)))


func _build_here(bid: String, hit: Vector3, land: float) -> void:
	var g = get_node("/root/Game")
	var ok: bool = g.command({"type": "build", "region": region, "building": bid, "pos": [hit.x, hit.z], "land": land, "site": site_value(hit)["factor"]})
	_close_menu()
	if ok:
		_play_sound("sawmill")
		_rebuild()
		_info.text = tr("UI_BUILT") % tr("BLD_" + bid.to_upper())


# ---------------------------------------------------------------- Straßen ziehen

## 1. Tipp Anfang, 2. Tipp Ende, 3. Tipp: wohin die Kurve geht (oder gleich gerade bauen)
func _road_tap(hit: Vector3, screen: Vector2) -> void:
	var p := Vector2(hit.x, hit.z)
	if _road_pts.size() >= 3:
		_road_pts[2] = p
	else:
		_road_pts.append(p)
	_road_draw()
	match _road_pts.size():
		1:
			_info.text = tr("UI_ROAD_END")
		2:
			_info.text = tr("UI_ROAD_BEND")
			_road_menu(screen)
		3:
			_info.text = tr("UI_ROAD_ADJUST")
			_road_menu(screen)


## Kontrollpunkt so, dass die Kurve durch den getippten Punkt läuft
func road_pts() -> Array:
	var a: Vector2 = _road_pts[0]
	var b: Vector2 = _road_pts[1]
	var c: Vector2 = (a + b) / 2.0
	if _road_pts.size() >= 3:
		c = _road_pts[2] * 2.0 - (a + b) / 2.0
	return [a.x, a.y, c.x, c.y, b.x, b.y]


func _road_menu(screen: Vector2) -> void:
	var g = get_node_or_null("/root/Game")
	if g == null:
		return
	var pts := road_pts()
	var m: float = g.sim.road_length(pts)
	var cost: float = g.sim.road_cost(pts)
	_menu = PanelContainer.new()
	_menu.add_theme_stylebox_override("panel", _paper())
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_menu.add_child(box)
	var head := Label.new()
	head.text = tr("UI_ROAD_COST") % [roundi(m), _num(cost)]
	head.add_theme_color_override("font_color", RED)
	head.add_theme_font_size_override("font_size", 17)
	box.add_child(head)
	var why := Label.new()
	why.text = tr("UI_ROAD_WHY")
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	why.custom_minimum_size.x = 320
	why.add_theme_color_override("font_color", INK)
	why.add_theme_font_size_override("font_size", 14)
	box.add_child(why)
	var ok := _button(tr("UI_ROAD_BUILD_CURVE") if _road_pts.size() >= 3 else tr("UI_ROAD_BUILD_STRAIGHT"))
	ok.disabled = g.sim.state.treasury < cost or m < 8.0 or m > g.sim.ROAD_MAX
	if m > g.sim.ROAD_MAX:
		why.text = tr("UI_ROAD_TOO_LONG")
	ok.pressed.connect(_road_build)
	box.add_child(ok)
	var again := _button(tr("UI_ROAD_AGAIN"))
	again.pressed.connect(func():
		_close_menu()
		_road_reset()
		_info.text = tr("UI_ROAD_HELP"))
	box.add_child(again)
	add_child(_menu)
	var vs := get_viewport_rect().size
	_menu.position = Vector2(clampf(screen.x + 16, 0, vs.x - 360), clampf(screen.y - 40, 70, maxf(70.0, vs.y - 260.0)))


func _road_build() -> void:
	var g = get_node("/root/Game")
	var ok: bool = g.command({"type": "road", "region": region, "pts": road_pts()})
	_close_menu()
	if ok:
		_play_sound("factory")
		_road_reset()
		_rebuild()
		_info.text = tr("UI_ROAD_DONE")


func _road_reset() -> void:
	_road_pts = []
	_road_draw()


## Vorschau: rote Pflöcke und die geplante Linie
func _road_draw() -> void:
	if _road_marks != null:
		_road_marks.queue_free()
		_road_marks = null
	if _road_pts.is_empty():
		return
	_road_marks = Node3D.new()
	_world.add_child(_road_marks)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = RED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for p in _road_pts:
		var post := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.6
		cm.bottom_radius = 0.6
		cm.height = 4.0
		cm.material = mat
		post.mesh = cm
		post.position = Vector3(p.x, 2.0, p.y)
		_road_marks.add_child(post)
	if _road_pts.size() < 2:
		return
	var pts := road_pts()
	var prev: Vector2 = _road_marks_point(pts, 0.0)
	for k in range(1, 25):
		var q: Vector2 = _road_marks_point(pts, k / 24.0)
		var seg := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(prev.distance_to(q) + 0.3, 0.3, 3.4)
		bm.material = mat
		seg.mesh = bm
		seg.position = Vector3((prev.x + q.x) / 2.0, 0.2, (prev.y + q.y) / 2.0)
		seg.rotation.y = -atan2(q.y - prev.y, q.x - prev.x)
		_road_marks.add_child(seg)
		prev = q


## Für den Rauchtest: Tipps auf Bodenpunkte
func _tap_road_test(hits: Array) -> void:
	for h in hits:
		_close_menu()
		_road_tap(h, Vector2(400, 300))


func _road_marks_point(pts: Array, u: float) -> Vector2:
	var a := Vector2(pts[0], pts[1])
	var c := Vector2(pts[2], pts[3])
	var b := Vector2(pts[4], pts[5])
	return a.lerp(c, u).lerp(c.lerp(b, u), u)


func _num(v: float) -> String:
	var s := str(roundi(v))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out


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
	if args.size() > 5 and String(args[5]) == "bauen":
		var g = get_node("/root/Game")
		g.sim.state.treasury = 500000.0
		_build_btn.button_pressed = true
		_build_here("brickworks", Vector3(30, 0, 25), land_value(Vector3(30, 0, 25)))
		_build_here("sawmill", Vector3(-62, 0, 58), land_value(Vector3(-62, 0, 58)))
		_open_menu(Vector3(30, 0, -16), Vector2(900, 380))
	if args.size() > 5 and String(args[5]) == "strasse":
		var g = get_node("/root/Game")
		g.sim.state.treasury = 500000.0
		_road_btn.button_pressed = true
		_tap_road_test([Vector3(60, 0, 20), Vector3(110, 0, 75), Vector3(100, 0, 25)])
		_road_build()
		_tap_road_test([Vector3(-50, 0, 45), Vector3(-100, 0, 90)])
		_close_menu()
		_road_tap(Vector3(-90, 0, 50), Vector2(1000, 420))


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
