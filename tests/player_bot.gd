extends SceneTree
## Einfacher Spieler-Bot: baut jeden Monat den Betrieb mit der besten Rendite, leiht Geld,
## wenn sich der Bau lohnt, und baut eigene Betriebe aus. Zeigt, ob das Spielziel erreichbar ist.
## Start: godot --headless --path . --script res://tests/player_bot.gd

const Simulation := preload("res://src/sim/simulation.gd")
const MIN_ROI := 0.3
const VERBOSE := false


func _init() -> void:
	var sim = Simulation.new_game("res://data/start/1836.json")
	while sim.state.year < 1880:
		if sim.state.week % 4 == 1:
			_play(sim)
		sim.tick()
		if sim.state.week == 1 and sim.state.year % 5 == 0:
			print("%d  Reinvermögen %9d  Kasse %8d  Kredit %7d  Betriebe %3d  Ansehen %d" % [sim.state.year, sim.net_worth(), sim.state.treasury, sim.state.debt, sim.family_buildings().size(), sim.state.prestige])
	for rid in sim.state.region_ids:
		for b in sim.state.regions[rid]["buildings"]:
			if b["owner"] == "family":
				print("  %s %s Ebenen %d Stufe %d Gewinn/Woche %d" % [rid, b["type"], b["level"], b["stage"], sim.expected_profit(rid, b["type"], b["stage"]) * b["level"]])
	var rank: Array = sim.ranking()
	for i in rank.size():
		var e: Dictionary = rank[i]
		var nm: String = "FAMILIE" if e["id"] == "family" else String(sim.state.companies[e["id"]]["name"])
		print("%d. %-36s %10d" % [i + 1, nm, e["worth"]])
	quit(0)


func _play(sim) -> void:
	for _n in 3:
		var best := 0.0
		var pick := []
		for rid in sim.state.region_ids:
			for bid in sim.data.buildings:
				if not sim.allowed_here(rid, bid) or not sim.has_room(rid, bid):
					continue
				var roi: float = sim.expected_profit(rid, bid, 0) * 52.0 / sim.build_cost(bid)
				if roi > best:
					best = roi
					pick = [rid, bid]
		if pick.is_empty() or best < MIN_ROI:
			break
		var cost: float = sim.build_cost(pick[1])
		if sim.state.treasury < cost:
			var need: float = cost - sim.state.treasury
			if sim.state.debt + need > sim.max_debt():
				break
			sim.apply_command({"type": "loan", "amount": ceilf(need / 1000.0) * 1000.0})
		if VERBOSE:
			print("    %d %s %s ROI %.2f" % [sim.state.year, pick[0], pick[1], best])
		if not sim.apply_command({"type": "build", "region": pick[0], "building": pick[1]}):
			break
	# Ausbauen, wenn es sich in 4 Jahren bezahlt
	for rid in sim.state.region_ids:
		var list: Array = sim.state.regions[rid]["buildings"]
		for i in list.size():
			var b: Dictionary = list[i]
			if b["owner"] != "family" or not sim.can_upgrade(rid, i):
				continue
			var gain: float = (sim.expected_profit(rid, b["type"], b["stage"] + 1) - sim.expected_profit(rid, b["type"], b["stage"])) * b["level"] * 52.0
			if gain >= sim.upgrade_cost(b) * 0.25:
				sim.apply_command({"type": "upgrade", "region": rid, "index": i})
	# Schulden tilgen, wenn viel Geld da ist
	if sim.state.debt > 0.0 and sim.state.treasury > 60000.0:
		sim.apply_command({"type": "repay", "amount": minf(sim.state.debt, sim.state.treasury - 40000.0)})
