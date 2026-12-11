extends SceneTree
## Tests ohne Grafik. Start: godot --headless --path . --script res://tests/run_tests.gd

const Simulation := preload("res://src/sim/simulation.gd")
const SaveSystem := preload("res://src/sim/save_system.gd")
const START := "res://data/start/1836.json"

var failures: Array[String] = []


func _init() -> void:
	if Simulation.new_game(START) == null:
		printerr("FEHLER: Simulation startet nicht")
		quit(1)
		return
	test_data_loads()
	test_35_years_stable()
	test_commands()
	test_determinism()
	test_save_roundtrip()
	test_dynasty()
	if failures.is_empty():
		print("ALLE TESTS BESTANDEN")
		quit(0)
	else:
		for f in failures:
			printerr("FEHLER: ", f)
		quit(1)


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)


func test_data_loads() -> void:
	var sim = Simulation.new_game(START)
	check(sim != null, "Spiel startet")
	check(sim.data.errors.is_empty(), "Daten fehlerfrei: %s" % [sim.data.errors])
	check(sim.state.region_ids.size() == 12, "12 Regionen geladen")


func test_35_years_stable() -> void:
	var sim = Simulation.new_game(START)
	var pop0: float = sim.state.total_population()
	for i in 35 * 52:
		sim.tick()
	var s = sim.state
	check(s.year == 1871, "Jahr nach 35 Jahren ist 1871 (ist %d)" % s.year)
	for g in sim.data.good_ids:
		var p: float = s.prices[g]
		var base: float = sim.data.base_price(g)
		check(not is_nan(p), "Preis %s ist eine Zahl" % g)
		check(p >= base * 0.25 - 0.01 and p <= base * 1.75 + 0.01, "Preis %s in Grenzen (%.1f)" % [g, p])
	var pop1: float = s.total_population()
	check(pop1 > pop0 * 1.3 and pop1 < pop0 * 4.0, "Bevölkerung wächst plausibel (historisch etwa x2,4): %d -> %d" % [pop0, pop1])
	check(s.techs.has("coke_blast"), "Techniken verbreiten sich bis 1871")
	print("1836 -> 1871: Einwohner %d -> %d, Vermögen %d" % [pop0, pop1, s.treasury])
	var line := ""
	for g in ["grain", "bread", "coal", "tools", "planks", "clothes"]:
		line += "%s %.1f/%.0f  " % [g, s.prices[g], sim.data.base_price(g)]
	print("Preise (aktuell/Grund): ", line)


func test_commands() -> void:
	var sim = Simulation.new_game(START)
	sim.state.treasury = 200000.0
	var money: float = sim.state.treasury
	check(sim.apply_command({"type": "build", "region": "essen", "building": "coal_mine"}), "Zeche in Essen baubar")
	check(sim.state.treasury == money - sim.build_cost("coal_mine"), "Bau kostet Geld")
	check(not sim.apply_command({"type": "build", "region": "koeln", "building": "coal_mine"}), "Keine Zeche ohne Kohle (Köln)")
	check(not sim.apply_command({"type": "build", "region": "essen", "building": "fishery"}), "Keine Fischerei ohne Fluss (Essen)")
	var idx: int = sim.state.regions["essen"]["buildings"].size() - 1
	sim.state.treasury = 100000.0
	check(not sim.apply_command({"type": "upgrade", "region": "essen", "index": idx}), "Upgrade ohne Technik verboten")
	sim.apply_command({"type": "add_tech", "tech": "steam_pump"})
	check(sim.apply_command({"type": "upgrade", "region": "essen", "index": idx}), "Upgrade mit Technik erlaubt")


func test_determinism() -> void:
	var a = Simulation.new_game(START)
	var b = Simulation.new_game(START)
	for i in 300:
		a.tick()
		b.tick()
	check(JSON.stringify(a.state.to_dict()) == JSON.stringify(b.state.to_dict()), "Simulation ist deterministisch")


func test_save_roundtrip() -> void:
	var a = Simulation.new_game(START)
	for i in 60:
		a.tick()
	check(SaveSystem.save(a.state, "test_slot"), "Speichern klappt")
	var b = Simulation.new_game(START)
	check(SaveSystem.load_into(b.state, "test_slot"), "Laden klappt")
	for i in 10:
		a.tick()
		b.tick()
	check(absf(a.state.total_population() - b.state.total_population()) < 0.5, "Geladenes Spiel läuft gleich weiter")


func test_dynasty() -> void:
	var sim = Simulation.new_game(START)
	check(sim.state.family["head"] == "wilhelm", "Familie startet mit Oberhaupt")
	for i in 44 * 52:
		sim.tick()
	var fam: Dictionary = sim.state.family
	var alive := 0
	for m in fam["members"]:
		if m.get("alive", true):
			alive += 1
	check(fam["head"] != "", "Familie hat 1880 noch ein Oberhaupt")
	check(fam["members"].size() > 5, "Familie bekommt Kinder oder Partner (%d Personen)" % fam["members"].size())
	print("Familie 1880: Oberhaupt %s, %d Personen, davon %d am Leben, Ansehen %d" % [fam["head"], fam["members"].size(), alive, sim.state.prestige])
	var sim2 = Simulation.new_game(START)
	for i in 44 * 52:
		sim2.tick()
	check(sim2.state.family["head"] == fam["head"] and sim2.state.family["members"].size() == fam["members"].size(), "Familie deterministisch")
