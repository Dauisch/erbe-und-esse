extends Control
## Phase-0/1-Oberfläche: Datum, Tempo, Markt und Regionen als Tabellen.
## Noch ohne Karte und Stadtansicht. Wird in Phase 2 durch die echte Ansicht ersetzt.

const PAPER := Color("efe4cc")
const INK := Color("2b2118")
const RED := Color("8c2d1f")

var _date: Label
var _money: Label
var _pop: Label
var _market: GridContainer
var _regions: GridContainer
var _speed_buttons: Array[Button] = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = PAPER
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 12)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)
	margin.add_child(root)
	root.add_child(_top_bar())
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 24)
	root.add_child(cols)
	_regions = _table(cols, "UI_REGIONS", 4)
	_market = _table(cols, "UI_MARKET", 4)
	Game.week_passed.connect(_refresh)
	Game.speed_changed.connect(_on_speed)
	_on_speed(Game.speed)
	_refresh()


func _top_bar() -> Control:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	var title := _label(tr("GAME_TITLE"), 30, RED)
	bar.add_child(title)
	_date = _label("", 22)
	_money = _label("", 18)
	_pop = _label("", 18)
	for l in [_date, _money, _pop]:
		l.custom_minimum_size.x = 180
		bar.add_child(l)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(spacer)
	for i in range(Game.SECONDS_PER_WEEK.size()):
		var b := _button(tr("UI_PAUSE") if i == 0 else "▶".repeat(i))
		b.pressed.connect(Game.set_speed.bind(i))
		_speed_buttons.append(b)
		bar.add_child(b)
	var lang := _button(tr("UI_LANGUAGE"))
	lang.pressed.connect(_toggle_language)
	bar.add_child(lang)
	return bar


func _table(parent: Control, title_key: String, columns: int) -> GridContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(box)
	box.add_child(_label(tr(title_key), 22, RED))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 24)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	return grid


func _refresh() -> void:
	var s = Game.sim.state
	_date.text = s.date_text()
	_money.text = "%s: %d" % [tr("UI_TREASURY"), int(s.treasury)]
	_pop.text = "%s: %d" % [tr("UI_POPULATION"), int(s.total_population())]
	_clear(_market)
	for h in ["UI_GOOD", "UI_PRICE", "UI_SUPPLY", "UI_DEMAND"]:
		_market.add_child(_label(tr(h), 16, RED))
	for g in Game.sim.data.good_ids:
		var base: float = Game.sim.data.base_price(g)
		var price: float = s.prices[g]
		var col := INK
		if price > base * 1.2:
			col = RED
		elif price < base * 0.8:
			col = Color("3d6b35")
		_market.add_child(_label(tr("GOOD_" + g.to_upper()), 16))
		_market.add_child(_label("%.1f" % price, 16, col))
		_market.add_child(_label("%.0f" % s.supply[g], 16))
		_market.add_child(_label("%.0f" % s.demand[g], 16))
	_clear(_regions)
	for h in ["", "UI_POPULATION", "Nahrung", "Wasser"]:
		_regions.add_child(_label(tr(h) if h.begins_with("UI_") else h, 16, RED))
	for rid in s.region_ids:
		var r: Dictionary = s.regions[rid]
		_regions.add_child(_label(tr("REGION_" + rid.to_upper()), 16))
		_regions.add_child(_label("%d" % int(r["pop"]), 16))
		_regions.add_child(_label("%d %%" % int(r["food_fill"] * 100), 16))
		_regions.add_child(_label("%d %%" % int(r["water_fill"] * 100), 16))


func _on_speed(speed: int) -> void:
	for i in _speed_buttons.size():
		_speed_buttons[i].modulate = Color.WHITE if i == speed else Color(1, 1, 1, 0.55)


func _toggle_language() -> void:
	TranslationServer.set_locale("en" if TranslationServer.get_locale().begins_with("de") else "de")
	get_tree().reload_current_scene()


func _clear(node: Node) -> void:
	for c in node.get_children():
		c.queue_free()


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
	b.add_theme_font_size_override("font_size", 18)
	return b
