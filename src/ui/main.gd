extends Control
## Spielbare Wirtschafts-Oberfläche (Ende Phase 1): Regionen wählen, Betriebe bauen,
## ausbauen und abreißen, Kredit aufnehmen, Markt beobachten, speichern und laden.
## Große Knöpfe für das iPad. Wird in Phase 2 um Karte und Stadtansicht ergänzt.

const PAPER := Color("efe4cc")
const PAPER_DARK := Color("e2d3b2")
const INK := Color("2b2118")
const RED := Color("8c2d1f")
const GREEN := Color("3d6b35")
const LOAN_STEP := 10000.0
const Dynasty := preload("res://src/sim/dynasty.gd")

var _date: Label
var _money: Label
var _income: Label
var _debt: Label
var _pop: Label
var _status: Label
var _region_list: VBoxContainer
var _map: Control
var _region_head: Label
var _region_info: Label
var _buildings: GridContainer
var _build_list: GridContainer
var _landmarks: GridContainer
var _market: GridContainer
var _family: VBoxContainer
var _speed_buttons: Array[Button] = []
var _news: VBoxContainer
var _fam: VBoxContainer
var _fam_title: Label
var _prestige: Label
var _dialog: PanelContainer
var _dialog_id := ""
var _politics: PanelContainer
var _overlay: Control
const LlmClient := preload("res://src/ai/llm_client.gd")
var _ki: Node
var _ki_weeks := 0
var _ki_status: Label
var _selected := "koeln"


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = PAPER
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)
	root.add_child(_top_bar())
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 18)
	root.add_child(cols)
	# links: Regionen
	var left := _column(cols, tr("UI_REGIONS"), 230)
	_map = load("res://src/ui/region_map.gd").new()
	_map.region_selected.connect(_select)
	left.add_child(_map)
	_region_list = VBoxContainer.new()
	left.add_child(_region_list)
	# Mitte: gewählte Region
	var mid := _column(cols, "", 0)
	mid.get_parent().get_parent().size_flags_stretch_ratio = 2.2
	var head := HBoxContainer.new()
	mid.add_child(head)
	_region_head = _label("", 26, RED)
	_region_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_region_head)
	var city_btn := _small_button(tr("UI_VIEW_CITY"))
	city_btn.pressed.connect(_open_city)
	head.add_child(city_btn)
	_region_info = _label("", 15)
	_region_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mid.add_child(_region_info)
	mid.add_child(_label(tr("UI_BUILDINGS"), 20, RED))
	_buildings = _grid(mid, 7)
	mid.add_child(_label(tr("UI_BUILD"), 20, RED))
	_build_list = _grid(mid, 5)
	mid.add_child(_label(tr("UI_LANDMARKS"), 20, RED))
	_landmarks = _grid(mid, 4)
	# rechts: Familie, Firmen, Markt
	var right := _column(cols, tr("UI_NEWS"), 380)
	_news = VBoxContainer.new()
	right.add_child(_news)
	_fam_title = _label("", 20, RED)
	right.add_child(_fam_title)
	_fam = VBoxContainer.new()
	right.add_child(_fam)
	right.add_child(_label(tr("UI_YOUR_BUSINESSES"), 20, RED))
	_family = VBoxContainer.new()
	right.add_child(_family)
	right.add_child(_label(tr("UI_MARKET"), 20, RED))
	_market = _grid(right, 3)
	Game.week_passed.connect(_refresh)
	_ki = LlmClient.new()
	add_child(_ki)
	_ki.event_ready.connect(_on_ki_event)
	_ki.failed.connect(_on_ki_failed)
	Game.week_passed.connect(_ki_tick)
	Game.speed_changed.connect(_on_speed)
	_on_speed(Game.speed)
	_refresh()
	if not Game.started:
		_show_intro()


func _top_bar() -> Control:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 7)
	bar.add_child(_label(tr("GAME_TITLE"), 22, RED))
	_date = _label("", 18)
	_money = _label("", 15)
	_income = _label("", 15)
	_debt = _label("", 15)
	_pop = _label("", 15)
	_prestige = _label("", 15)
	for l in [_date, _money, _income, _debt, _prestige, _pop]:
		bar.add_child(l)
	_status = _label("", 15, GREEN)
	bar.add_child(_status)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(spacer)
	for i in range(Game.SECONDS_PER_WEEK.size()):
		var b := _button("❚❚" if i == 0 else "▶%d" % i)
		b.custom_minimum_size.x = 44
		b.add_theme_font_size_override("font_size", 15)
		b.pressed.connect(Game.set_speed.bind(i))
		_speed_buttons.append(b)
		bar.add_child(b)
	var pol := _small_button(tr("UI_POLITICS"))
	pol.pressed.connect(_toggle_politics)
	bar.add_child(pol)
	var ki := _small_button(tr("UI_AI"))
	ki.pressed.connect(_show_ki)
	bar.add_child(ki)
	var save := _small_button(tr("UI_SAVE"))
	save.pressed.connect(func(): _flash(tr("UI_SAVED") if Game.save_game(Game.MANUAL) else "Fehler"))
	bar.add_child(save)
	var load_b := _small_button(tr("UI_LOAD"))
	load_b.pressed.connect(func(): _flash(tr("UI_LOADED") if Game.load_game(Game.MANUAL) else "Fehler"))
	bar.add_child(load_b)
	var lang := _small_button(tr("UI_LANGUAGE"))
	lang.pressed.connect(_toggle_language)
	bar.add_child(lang)
	return bar


func _column(parent: Control, title: String, min_w: int) -> VBoxContainer:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PAPER_DARK
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", sb)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL if min_w == 0 else Control.SIZE_FILL
	panel.custom_minimum_size.x = min_w
	parent.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	scroll.add_child(box)
	if title != "":
		box.add_child(_label(title, 20, RED))
	return box


func _grid(parent: Control, columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 4)
	parent.add_child(grid)
	return grid


# ---------------------------------------------------------------- Anzeige

func _refresh() -> void:
	var sim = Game.sim
	var s = sim.state
	_date.text = s.date_text()
	_money.text = "%s: %s" % [tr("UI_TREASURY"), _num(s.treasury)]
	_income.text = "%s: %s" % [tr("UI_INCOME"), _num(sim.last_family_income)]
	_income.add_theme_color_override("font_color", GREEN if sim.last_family_income >= 0.0 else RED)
	_debt.text = "%s: %s" % [tr("UI_DEBT"), _num(s.debt)]
	_pop.text = "%s: %s" % [tr("UI_POPULATION"), _num(s.total_population())]
	_prestige.text = "%s: %d" % [tr("UI_PRESTIGE"), int(s.prestige)]
	_refresh_news()
	_refresh_dynasty()
	_check_dialog()
	if s.year >= Game.END_YEAR and not Game.summary_shown and _overlay == null:
		_show_summary()
	_refresh_regions()
	_refresh_region()
	_refresh_landmarks()
	_refresh_family()
	_refresh_market()


func _lang() -> String:
	return "en" if TranslationServer.get_locale().begins_with("en") else "de"


func _refresh_news() -> void:
	_clear(_news)
	var s = Game.sim.state
	if s.news.is_empty():
		_news.add_child(_label(tr("UI_NONE"), 15))
	for i in range(s.news.size() - 1, maxi(-1, s.news.size() - 4), -1):
		var n: Dictionary = s.news[i]
		var ev: Dictionary = Game.sim.event(n["id"])
		if ev.is_empty():
			continue
		_news.add_child(_label("%d: %s" % [int(n["year"]), ev["title"][_lang()]], 16, RED))
		var t := _label(ev["text"][_lang()], 14)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_news.add_child(t)


func _refresh_dynasty() -> void:
	_clear(_fam)
	var s = Game.sim.state
	var fam: Dictionary = s.family
	if fam.is_empty():
		_fam_title.text = ""
		return
	_fam_title.text = "%s %s" % [tr("UI_FAMILY"), fam["name"]]
	var h: Dictionary = Dynasty.head(fam)
	if not h.is_empty():
		_fam.add_child(_label("%s: %s (%d %s)" % [tr("UI_FAMILY_HEAD"), h["first"], Dynasty.age(h, s.year), tr("UI_AGE")], 15))
		var tl := []
		for t in h["traits"]:
			tl.append(tr("TRAIT_" + String(t).to_upper()))
		var tlab := _label("   " + ", ".join(tl), 14, GREEN)
		tlab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tlab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_fam.add_child(tlab)
	var e: Dictionary = Dynasty.heir(fam)
	if not e.is_empty():
		_fam.add_child(_label("%s: %s (%d %s)" % [tr("UI_HEIR"), e["first"], Dynasty.age(e, s.year), tr("UI_AGE")], 15))
	var kids := 0
	for m in fam["members"]:
		if m.get("alive", true) and m.get("parent", "") != "":
			kids += 1
	_fam.add_child(_label("%s: %d" % [tr("UI_CHILDREN"), kids], 15))
	_fam.add_child(_label("%s: %s" % [tr("UI_HOUSEHOLD"), _num(Game.sim.last_family_spending)], 15))
	for i in range(s.family_news.size() - 1, maxi(-1, s.family_news.size() - 3), -1):
		var n: Dictionary = s.family_news[i]
		var txt := ""
		match String(n["key"]):
			"death":
				txt = tr("FAM_DEATH") % [n["name"], int(n["age"])]
			"succession":
				txt = tr("FAM_SUCCESSION") % [n["name"], int(n["age"])]
			"marriage":
				txt = tr("FAM_MARRIAGE") % [n["name"], n["other"]]
			"birth":
				txt = tr("FAM_BIRTH") % [n["name"], n["parent"]]
			"promise":
				txt = tr("FAM_PROMISE") % tr("REGION_" + String(n["name"]).to_upper())
			"extinct":
				txt = tr("FAM_EXTINCT") % [n["name"]]
			"landmark":
				txt = tr("FAM_LANDMARK") % [tr("LM_" + String(n["name"]).to_upper())]
		var l := _label("%d: %s" % [int(n["year"]), txt], 14)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_fam.add_child(l)


## Offene Entscheidung: Spiel anhalten und fragen
func _check_dialog() -> void:
	var s = Game.sim.state
	if _dialog != null and (s.pending.is_empty() or s.pending[0]["id"] != _dialog_id):
		_dialog.queue_free()
		_dialog = null
		_dialog_id = ""
	if s.pending.is_empty() or _dialog != null:
		return
	_dialog_id = s.pending[0]["id"]
	var ev: Dictionary = Game.sim.event(_dialog_id)
	Game.set_speed(0)
	_dialog = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PAPER
	sb.border_color = RED
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(24)
	_dialog.add_theme_stylebox_override("panel", sb)
	_dialog.custom_minimum_size = Vector2(620, 0)
	_dialog.set_anchors_preset(Control.PRESET_CENTER)
	add_child(_dialog)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	_dialog.add_child(box)
	box.add_child(_label("%d · %s" % [Game.sim.state.year, ev["title"][_lang()]], 26, RED))
	var t := _label(ev["text"][_lang()], 17)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = 570
	box.add_child(t)
	var choices: Array = ev.get("choices", [])
	for i in choices.size():
		var b := _button(choices[i]["label"][_lang()])
		b.pressed.connect(_command.bind({"type": "event_choice", "id": _dialog_id, "choice": i}))
		box.add_child(b)
	_dialog.position = (get_viewport_rect().size - Vector2(620, 320)) / 2


## Abgedunkelter Hintergrund mit Karte in der Mitte (Start und Bilanz)
func _make_overlay(width: float) -> VBoxContainer:
	if _overlay != null:
		_overlay.queue_free()
	_overlay = ColorRect.new()
	(_overlay as ColorRect).color = Color(0.1, 0.07, 0.05, 0.55)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PAPER
	sb.border_color = RED
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(28)
	card.add_theme_stylebox_override("panel", sb)
	card.custom_minimum_size = Vector2(width, 0)
	center.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	card.add_child(box)
	return box


## KI-Ereignisse: Einstellungen und Testknopf
func _show_ki() -> void:
	var box := _make_overlay(640)
	box.add_child(_label(tr("UI_AI_TITLE"), 26, RED))
	box.add_child(_wrap(tr("UI_AI_HINT"), 15))
	var url := LineEdit.new()
	url.text = _ki.url
	url.custom_minimum_size = Vector2(580, 40)
	box.add_child(_label(tr("UI_AI_URL"), 15, RED))
	box.add_child(url)
	var model := LineEdit.new()
	model.text = _ki.model
	model.custom_minimum_size = Vector2(580, 40)
	box.add_child(_label(tr("UI_AI_MODEL"), 15, RED))
	box.add_child(model)
	var auto := CheckBox.new()
	auto.text = tr("UI_AI_AUTO")
	auto.button_pressed = _ki.auto
	auto.add_theme_font_size_override("font_size", 16)
	box.add_child(auto)
	var keep := func():
		_ki.url = url.text.strip_edges()
		_ki.model = model.text.strip_edges()
		_ki.auto = auto.button_pressed
		_ki.save_settings()
	_ki_status = _wrap(tr("UI_AI_WAIT") if _ki.busy else "", 15, GREEN)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var test := _button(tr("UI_AI_TEST"))
	test.pressed.connect(func():
		keep.call()
		_ki_request())
	row.add_child(test)
	var close := _button(tr("UI_CLOSE_PANEL"))
	close.pressed.connect(func():
		keep.call()
		_close_overlay())
	row.add_child(close)
	box.add_child(_ki_status)


func _ki_request() -> void:
	if _ki.request_event(Game.sim):
		_ki_set_status(tr("UI_AI_WAIT"), GREEN)


func _ki_set_status(text: String, col: Color) -> void:
	if _ki_status != null and is_instance_valid(_ki_status):
		_ki_status.text = text
		_ki_status.add_theme_color_override("font_color", col)


func _ki_tick() -> void:
	_ki_weeks += 1
	if _ki.auto and not _ki.busy and _ki_weeks >= _ki.every_weeks and Game.sim.state.pending.is_empty():
		_ki_weeks = 0
		_ki.request_event(Game.sim)


func _on_ki_event(ev: Dictionary) -> void:
	_ki_weeks = 0
	if Game.sim.apply_command({"type": "ai_event", "event": ev}):
		_ki_set_status(tr("UI_AI_DONE"), GREEN)
		if _overlay != null and _ki_status != null and is_instance_valid(_ki_status) and _ki_status.is_inside_tree():
			_close_overlay()
		_refresh()


func _on_ki_failed(reason: String) -> void:
	_ki_set_status(reason, RED)
	_flash(reason, RED)


func _close_overlay() -> void:
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null


func _wrap(text: String, size: int, color: Color = INK) -> Label:
	var l := _label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _show_intro() -> void:
	Game.set_speed(0)
	var box := _make_overlay(720)
	box.add_child(_label(tr("GAME_TITLE"), 44, RED))
	box.add_child(_label(tr("UI_INTRO_SUB"), 22))
	box.add_child(_wrap(tr("UI_INTRO_TEXT"), 18))
	box.add_child(_wrap(tr("UI_INTRO_TIPS"), 16, GREEN))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var new_b := _button(tr("UI_NEW_GAME"))
	new_b.pressed.connect(func():
		Game.started = true
		_close_overlay())
	row.add_child(new_b)
	var load_b := _button(tr("UI_CONTINUE"))
	load_b.disabled = Game.newest_save() == ""
	load_b.pressed.connect(func():
		Game.started = true
		Game.load_game(Game.newest_save())
		_close_overlay()
		_refresh())
	row.add_child(load_b)
	var lang := _button(tr("UI_LANGUAGE"))
	lang.pressed.connect(_toggle_language)
	row.add_child(lang)


func _show_summary() -> void:
	Game.summary_shown = true
	Game.set_speed(0)
	var sim = Game.sim
	var box := _make_overlay(640)
	box.add_child(_label(tr("UI_SUMMARY"), 34, RED))
	box.add_child(_label(tr("UI_YOUR_FAMILY") % sim.state.family.get("name", ""), 20))
	box.add_child(_label("%s: %s" % [tr("UI_NET_WORTH"), _num(sim.net_worth())], 18))
	box.add_child(_label("%s: %d" % [tr("UI_PRESTIGE"), int(sim.state.prestige)], 18))
	var rank: Array = sim.ranking()
	var pos := 0
	for i in rank.size():
		if rank[i]["id"] == "family":
			pos = i + 1
	box.add_child(_label(tr("UI_RANK") % [pos, rank.size()], 20, GREEN if pos <= 3 else INK))
	box.add_child(_label(tr("UI_RANKING"), 20, RED))
	var grid := _grid(box, 2)
	for e in rank:
		var nm: String = (tr("UI_YOUR_FAMILY") % sim.state.family.get("name", "")) if e["id"] == "family" else String(sim.state.companies[e["id"]]["name"])
		grid.add_child(_label(nm, 16, GREEN if e["id"] == "family" else INK))
		grid.add_child(_label(_num(e["worth"]), 16))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var on := _button(tr("UI_PLAY_ON"))
	on.pressed.connect(_close_overlay)
	row.add_child(on)
	var new_b := _button(tr("UI_NEW_GAME"))
	new_b.pressed.connect(func():
		Game.new_game()
		Game.summary_shown = false
		_close_overlay()
		_refresh())
	row.add_child(new_b)


func _toggle_politics() -> void:
	if _politics != null:
		_politics.queue_free()
		_politics = null
		return
	_politics = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PAPER
	sb.border_color = RED
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(20)
	_politics.add_theme_stylebox_override("panel", sb)
	_politics.position = Vector2(260, 80)
	_politics.custom_minimum_size = Vector2(1080, 0)
	add_child(_politics)
	_fill_politics()


func _fill_politics() -> void:
	if _politics == null:
		return
	for c in _politics.get_children():
		_politics.remove_child(c)
		c.queue_free()
	var sim = Game.sim
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_politics.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var t := _label(tr("UI_POLITICS"), 26, RED)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var close := _small_button(tr("UI_CLOSE_PANEL"))
	close.pressed.connect(_toggle_politics)
	head.add_child(close)
	box.add_child(_label(tr("UI_GROUPS"), 20, RED))
	var gs: Dictionary = sim.group_strength()
	var gl := []
	for k in gs:
		gl.append("%s %d %%" % [tr("GROUP_" + String(k).to_upper()), int(gs[k] * 100)])
	box.add_child(_label("%s: %s" % [tr("UI_STRENGTH"), "   ".join(gl)], 16))
	box.add_child(_label(tr("UI_LAWS"), 20, RED))
	var grid := _grid(box, 4)
	for law in sim.data.laws:
		var cur: String = sim.state.laws.get(law["id"], law["start"])
		for i in law["options"].size():
			var o: Dictionary = law["options"][i]
			grid.add_child(_label(tr("LAW_" + String(law["id"]).to_upper()) if i == 0 else "", 16, RED))
			grid.add_child(_label(tr("OPT_" + String(o["id"]).to_upper()), 16, GREEN if o["id"] == cur else INK))
			grid.add_child(_label("%s %d %%" % [tr("UI_SUPPORT"), int(sim.law_support(law["id"], o["id"]) * 100)], 15))
			if o["id"] == cur:
				grid.add_child(_label(tr("UI_CURRENT"), 15, GREEN))
			else:
				var b := _small_button(tr("UI_LOBBY"))
				b.disabled = not sim.can_lobby(law["id"], o["id"])
				b.pressed.connect(func(): _command({"type": "lobby", "law": law["id"], "option": o["id"]}); _fill_politics())
				grid.add_child(b)


func _refresh_regions() -> void:
	_map.selected = _selected
	_map.queue_redraw()
	_clear(_region_list)
	var s = Game.sim.state
	for rid in s.region_ids:
		var r: Dictionary = s.regions[rid]
		var b := _button("%s  %s" % [tr("REGION_" + rid.to_upper()), _num(r["pop"])])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggle_mode = true
		b.button_pressed = rid == _selected
		b.pressed.connect(_select.bind(rid))
		_region_list.add_child(b)


func _refresh_region() -> void:
	var sim = Game.sim
	var s = sim.state
	var r: Dictionary = s.regions[_selected]
	_region_head.text = "%s  ·  %s %s" % [tr("REGION_" + _selected.to_upper()), _num(r["pop"]), tr("UI_POPULATION")]
	var dep := []
	for k in r["deposits"]:
		dep.append("%s %d" % [tr("GOOD_" + String(k).to_upper()), int(r["deposits"][k])])
	var fert := []
	for k in r["fertility"]:
		fert.append("%s %d" % [tr("SOIL_" + String(k).to_upper()), int(r["fertility"][k])])
	_region_info.text = "%s %d %%   %s %d %%   %s %d %%%s\n%s: %s\n%s: %s" % [
		tr("UI_EMPLOYMENT"), int(float(r.get("employment", 1.0)) * 100),
		tr("UI_FOOD"), int(float(r.get("food_fill", 1.0)) * 100),
		tr("UI_WATER"), int(float(r.get("water_fill", 1.0)) * 100),
		("   " + tr("UI_RIVER")) if r["river"] else "",
		tr("UI_DEPOSITS"), ", ".join(dep) if not dep.is_empty() else tr("UI_NONE"),
		tr("UI_FERTILITY"), ", ".join(fert)]
	# bestehende Betriebe
	_clear(_buildings)
	for h in ["", "UI_STAGE", "UI_LEVELS", "UI_OWNER", "UI_PROFIT", "", ""]:
		_buildings.add_child(_head(h))
	var list: Array = r["buildings"]
	for i in list.size():
		var b: Dictionary = list[i]
		var stage: Dictionary = sim.data.buildings[b["type"]]["stages"][b["stage"]]
		var profit: float = sim.expected_profit(_selected, b["type"], b["stage"])
		var mine: bool = b["owner"] == "family"
		_buildings.add_child(_label(tr("BLD_" + String(b["type"]).to_upper()), 15, RED if mine else INK))
		_buildings.add_child(_label(tr("STAGE_" + String(stage["id"]).to_upper()), 15))
		_buildings.add_child(_label(str(b["level"]), 15))
		_buildings.add_child(_label(_owner_name(b["owner"]), 15))
		_buildings.add_child(_label(_num(profit * b["level"]), 15, GREEN if profit >= 0.0 else RED))
		if mine:
			var up := _small_button(tr("UI_UPGRADE"))
			var can_up: bool = sim.can_upgrade(_selected, i)
			up.disabled = not can_up
			if can_up:
				up.tooltip_text = "%s %s" % [tr("UI_COST"), _num(sim.upgrade_cost(b))]
			up.pressed.connect(_command.bind({"type": "upgrade", "region": _selected, "index": i}))
			_buildings.add_child(up)
			var cl := _small_button(tr("UI_CLOSE"))
			cl.pressed.connect(_command.bind({"type": "close", "region": _selected, "index": i}))
			_buildings.add_child(cl)
		else:
			_buildings.add_child(Control.new())
			_buildings.add_child(Control.new())
	# neu bauen
	_clear(_build_list)
	for h in ["", "UI_COST", "UI_PROFIT", "UI_RETURN", ""]:
		_build_list.add_child(_head(h))
	for bid in sim.data.building_ids():
		if not sim.allowed_here(_selected, bid):
			continue
		var cost: float = sim.build_cost(bid)
		var st: int = sim.best_stage(bid)
		var p: float = sim.expected_profit(_selected, bid, st)
		_build_list.add_child(_label(tr("BLD_" + bid.to_upper()), 15))
		_build_list.add_child(_label(_num(cost), 15))
		_build_list.add_child(_label(_num(p), 15, GREEN if p >= 0.0 else RED))
		_build_list.add_child(_label("%d %%" % int(p * 52.0 / cost * 100.0), 15, GREEN if p > 0.0 else RED))
		var btn := _small_button(tr("UI_BUILD"))
		btn.disabled = not sim.can_build(_selected, bid)
		if btn.disabled:
			btn.text = tr("UI_TOO_EXPENSIVE") if sim.has_room(_selected, bid) else tr("UI_NO_ROOM")
		btn.pressed.connect(_command.bind({"type": "build", "region": _selected, "building": bid}))
		_build_list.add_child(btn)


func _refresh_landmarks() -> void:
	_clear(_landmarks)
	var sim = Game.sim
	for id in sim.data.landmarks:
		var def: Dictionary = sim.data.landmarks[id]
		if def.has("region") and def["region"] != _selected:
			continue
		var st: String = sim.landmark_state(id, _selected)
		_landmarks.add_child(_label(tr("LM_" + id.to_upper()), 15, RED if st == "done" else INK))
		var d := _label(tr("LMD_" + id.to_upper()), 13)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size.x = 300
		_landmarks.add_child(d)
		var cost: float = float(def.get("donation", def.get("cost", 0)))
		_landmarks.add_child(_label(_num(cost), 15))
		if st == "done" and not def.has("historical"):
			_landmarks.add_child(_label(tr("UI_DONE"), 15, GREEN))
		elif st == "building" and not def.has("historical"):
			_landmarks.add_child(_label(tr("UI_IN_PROGRESS"), 15))
		else:
			var b := _small_button(tr("UI_DONATE") if def.has("historical") else tr("UI_BUILD"))
			b.disabled = not sim.can_landmark(id, _selected)
			b.pressed.connect(_command.bind({"type": "landmark", "id": id, "region": _selected}))
			_landmarks.add_child(b)


func _refresh_family() -> void:
	_clear(_family)
	var sim = Game.sim
	var s = sim.state
	var mine: Array = sim.family_buildings()
	if mine.is_empty():
		_family.add_child(_label(tr("UI_NONE"), 15))
	for e in mine:
		var b: Dictionary = e["b"]
		_family.add_child(_label("%s, %s ×%d: %s" % [tr("BLD_" + String(b["type"]).to_upper()), tr("REGION_" + String(e["region"]).to_upper()), b["level"], _num(e["profit"])], 15, GREEN if e["profit"] >= 0.0 else RED))
	var row := HBoxContainer.new()
	var loan := _small_button(tr("UI_LOAN"))
	loan.disabled = s.debt + LOAN_STEP > sim.max_debt()
	loan.pressed.connect(_command.bind({"type": "loan", "amount": LOAN_STEP}))
	row.add_child(loan)
	var repay := _small_button(tr("UI_REPAY"))
	repay.disabled = s.debt <= 0.0 or s.treasury < minf(LOAN_STEP, s.debt)
	repay.pressed.connect(_command.bind({"type": "repay", "amount": LOAN_STEP}))
	row.add_child(repay)
	_family.add_child(row)
	_family.add_child(_label(tr("UI_COMPANIES"), 20, RED))
	for cid in s.company_ids:
		var c: Dictionary = s.companies[cid]
		_family.add_child(_label("%s: %s %s" % [c["name"], tr("UI_CASH"), _num(c["cash"])], 14))


func _refresh_market() -> void:
	_clear(_market)
	var sim = Game.sim
	var s = sim.state
	for h in ["UI_GOOD", "UI_PRICE", ""]:
		_market.add_child(_label(tr(h) if h != "" else "%", 14, RED))
	for g in sim.data.good_ids:
		var base: float = sim.data.base_price(g)
		var price: float = s.prices[g]
		var col := INK
		if price > base * 1.2:
			col = RED
		elif price < base * 0.8:
			col = GREEN
		_market.add_child(_label(tr("GOOD_" + g.to_upper()), 14))
		_market.add_child(_label("%.1f" % price, 14, col))
		_market.add_child(_label("%d" % int(price / base * 100.0), 14, col))


# ---------------------------------------------------------------- Aktionen

func _open_city() -> void:
	Game.city_region = _selected
	Game.set_speed(0)
	get_tree().change_scene_to_file("res://src/city/city_scene.tscn")


func _select(rid: String) -> void:
	_selected = rid
	_refresh()


func _command(cmd: Dictionary) -> void:
	if not Game.command(cmd):
		_flash("✗", RED)
	_refresh()


func _flash(text: String, col: Color = GREEN) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", col)
	get_tree().create_timer(2.0).timeout.connect(func(): if is_instance_valid(_status): _status.text = "")
	_refresh()


func _owner_name(owner: String) -> String:
	if owner == "family":
		return tr("UI_FAMILY")
	if owner == "others":
		return tr("UI_OTHERS")
	if owner == "city":
		return tr("UI_CITY")
	if Game.sim.state.companies.has(owner):
		return Game.sim.state.companies[owner]["name"]
	return owner


func _on_speed(speed: int) -> void:
	for i in _speed_buttons.size():
		_speed_buttons[i].modulate = Color.WHITE if i == speed else Color(1, 1, 1, 0.55)


func _toggle_language() -> void:
	TranslationServer.set_locale("en" if TranslationServer.get_locale().begins_with("de") else "de")
	get_tree().reload_current_scene()


# ---------------------------------------------------------------- Bausteine

func _clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


func _num(v: float) -> String:
	var n := int(round(v))
	var neg := n < 0
	var t := str(absi(n))
	var out := ""
	while t.length() > 3:
		out = "." + t.substr(t.length() - 3) + out
		t = t.substr(0, t.length() - 3)
	return ("-" if neg else "") + t + out


## Spaltenkopf mit Erklärung beim Darüberfahren (Schlüssel + "_TIP")
func _head(key: String) -> Label:
	var l := _label(tr(key) if key != "" else "", 14, RED)
	if key != "" and tr(key + "_TIP") != key + "_TIP":
		l.tooltip_text = tr(key + "_TIP")
		l.mouse_filter = Control.MOUSE_FILTER_STOP
	return l


func _label(text: String, size: int, color: Color = INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(56, 48)
	b.add_theme_font_size_override("font_size", 17)
	return b


func _small_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(64, 44)
	b.add_theme_font_size_override("font_size", 15)
	return b


## Für den Rauchtest: Sprache wechseln, ohne die Szene neu zu laden
func _toggle_language_test() -> void:
	TranslationServer.set_locale("en")
	_refresh()
	TranslationServer.set_locale("de")
	_refresh()


## Für Bildschirmfotos: so viele Wochen vorspulen
func screenshot_setup(args: Array) -> void:
	if args.size() > 0:
		for i in int(args[0]):
			Game.sim.tick()
	if args.size() > 1:
		_selected = String(args[1])
	Game.started = true
	_close_overlay()
	if args.size() > 2 and String(args[2]) == "intro":
		Game.started = false
		_show_intro()
	if args.size() > 2 and String(args[2]) == "bilanz":
		_show_summary()
	_refresh()
	if args.size() > 2 and String(args[2]) == "politik":
		_toggle_politics()
