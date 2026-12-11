extends Node
## Langer Rauchtest: spielt mit der echten Oberfläche bis 1881, beantwortet Ereignisse,
## öffnet Politik und Stadtansicht zwischendurch. Fängt Laufzeitfehler, die nur spät auftreten.
## Start: godot --headless --path . res://tests/long_smoke.tscn

var ui: Control
var fails: Array[String] = []


func _ready() -> void:
	ui = load("res://src/ui/main.tscn").instantiate()
	add_child(ui)
	await get_tree().process_frame
	ui._close_overlay()
	Game.started = true
	var sim = Game.sim
	var i := 0
	while sim.state.year < 1881:
		sim.tick()
		i += 1
		if not sim.state.pending.is_empty():
			ui._refresh()
			ui._command({"type": "event_choice", "id": sim.state.pending[0]["id"], "choice": i % 2})
		if i % 26 == 0:
			ui._refresh()
			ui._select(sim.state.region_ids[i / 26 % sim.state.region_ids.size()])
		if i % 260 == 0:
			ui._toggle_politics()
			ui._toggle_politics()
	ui._refresh()
	check(Game.summary_shown, "Bilanz 1880 erschienen")
	check(sim.state.family["members"].size() > 5, "Familie gewachsen")
	var city = load("res://src/city/city_scene.tscn").instantiate()
	add_child(city)
	await get_tree().process_frame
	check(city._view != null and city._view.part_count() > 100, "Stadt 1880 gebaut")
	print("LANGER RAUCHTEST BESTANDEN" if fails.is_empty() else "FEHLER: " + ", ".join(fails))
	get_tree().quit(0 if fails.is_empty() else 1)


func check(ok: bool, what: String) -> void:
	if not ok:
		fails.append(what)
