extends Node
## Rauchtest der Oberfläche mit echtem Autoload.
## Start: godot --headless --path . res://tests/ui_smoke.tscn
## Klickt sich durch Regionen, baut, baut aus, reißt ab, nimmt Kredit, speichert und lädt.

var ui: Control
var fails: Array[String] = []


func _ready() -> void:
	ui = load("res://src/ui/main.tscn").instantiate()
	add_child(ui)
	await get_tree().process_frame
	var sim = Game.sim
	check(tr("BLD_COAL_MINE") != "BLD_COAL_MINE", "Übersetzungen geladen")
	for rid in sim.state.region_ids:
		ui._select(rid)
	ui._select("koeln")
	var t0: float = sim.state.treasury
	ui._command({"type": "loan", "amount": 10000.0})
	check(is_equal_approx(sim.state.debt, 10000.0), "Kredit aufgenommen")
	check(is_equal_approx(sim.state.treasury, t0 + 10000.0), "Kredit in der Kasse")
	# billigsten erlaubten Betrieb bauen
	var cheapest := ""
	for bid in sim.data.building_ids():
		if sim.can_build("koeln", bid) and (cheapest == "" or sim.build_cost(bid) < sim.build_cost(cheapest)):
			cheapest = bid
	check(cheapest != "", "In Köln ist etwas baubar")
	if cheapest != "":
		var n0: int = sim.family_buildings().size()
		ui._command({"type": "build", "region": "koeln", "building": cheapest})
		check(sim.family_buildings().size() == n0 + 1, "Familienbetrieb gebaut (%s)" % cheapest)
	for i in 30:
		sim.tick()
		Game.week_passed.emit()
	check(sim.last_family_income != 0.0, "Familie hat Einkommen oder Kosten")
	ui._command({"type": "repay", "amount": 10000.0})
	check(Game.save_game("ui_smoke"), "Speichern")
	var debt: float = sim.state.debt
	sim.tick()
	check(Game.load_game("ui_smoke"), "Laden")
	check(is_equal_approx(Game.sim.state.debt, debt), "Kredit nach Laden gleich")
	var fam: Array = sim.family_buildings()
	if not fam.is_empty():
		ui._command({"type": "close", "region": fam[0]["region"], "index": fam[0]["index"]})
		check(sim.family_buildings().size() == fam.size() - 1 or fam[0]["b"]["level"] > 1, "Abriss")
	# Ereignis mit Wahl: 1842 Dombau
	while not (Game.sim.state.year == 1842 and Game.sim.state.week >= 37):
		Game.sim.tick()
	Game.week_passed.emit()
	check(not Game.sim.state.pending.is_empty(), "Dombau-Entscheidung offen")
	check(ui._dialog != null, "Dialog wird gezeigt")
	var pr: float = Game.sim.state.prestige
	ui._command({"type": "event_choice", "id": "dom_1842", "choice": 0})
	check(Game.sim.state.prestige > pr, "Spende bringt Ansehen")
	check(Game.sim.state.pending.is_empty(), "Entscheidung erledigt")
	# Stiftung bauen
	Game.sim.state.treasury += 50000.0
	ui._select("duisburg")
	ui._command({"type": "landmark", "id": "volksschule", "region": "duisburg"})
	check(Game.sim.landmark_state("volksschule", "duisburg") == "building", "Volksschule im Bau")
	for i in 31:
		Game.sim.tick()
	check(Game.sim.landmark_state("volksschule", "duisburg") == "done", "Volksschule fertig")
	check(float(Game.sim.state.regions["duisburg"].get("productivity", 1.0)) > 1.0, "Schule hebt Leistung")
	check(ui._overlay != null, "Startbildschirm da")
	ui._close_overlay()
	ui._show_summary()
	check(ui._overlay != null and Game.sim.ranking().size() >= 5, "Bilanz mit Rangliste")
	ui._close_overlay()
	ui._select("koeln")
	ui._toggle_politics()
	check(ui._politics != null, "Politik-Fenster offen")
	Game.sim.state.prestige += 50.0
	var opts := []
	for law in Game.sim.data.laws:
		for o in law["options"]:
			if Game.sim.can_lobby(law["id"], o["id"]):
				opts.append([law["id"], o["id"]])
	if not opts.is_empty():
		ui._command({"type": "lobby", "law": opts[0][0], "option": opts[0][1]})
		check(Game.sim.state.laws[opts[0][0]] == opts[0][1], "Gesetz geändert")
	ui._toggle_politics()
	# KI-Fenster und eine erfundene KI-Antwort (ohne Ollama)
	ui._show_ki()
	check(ui._overlay != null and ui._ki_status != null, "KI-Fenster offen")
	var np: int = Game.sim.state.pending.size()
	ui._ki.handle_content('{"title":"Test","text":"Ein Test.","choices":[{"label":"A","effects":[{"kind":"treasury","value":-100}]},{"label":"B","effects":[]}]}')
	await get_tree().process_frame
	check(Game.sim.state.pending.size() == np + 1, "KI-Ereignis als Entscheidung")
	ui._ki.handle_content("Unsinn")
	check(ui._dialog != null, "KI-Dialog wird gezeigt")
	ui._toggle_language_test()
	await get_tree().process_frame
	if fails.is_empty():
		print("UI-RAUCHTEST BESTANDEN")
	else:
		for f in fails:
			printerr("FEHLER: ", f)
	get_tree().quit(0 if fails.is_empty() else 1)


func check(cond: bool, msg: String) -> void:
	if not cond:
		fails.append(msg)
