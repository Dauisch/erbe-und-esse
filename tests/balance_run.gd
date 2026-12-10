extends SceneTree
## Balance-Testlauf 1836 bis 1880 ohne Spieler. Schreibt docs/balance/*.csv
## Start: godot --headless --path . --script res://tests/balance_run.gd

const Simulation := preload("res://src/sim/simulation.gd")
const GOODS := ["grain", "bread", "coal", "iron", "tools", "planks", "cloth", "clothes", "bricks"]


func _init() -> void:
	var sim = Simulation.new_game("res://data/start/1836.json")
	var map: Dictionary = sim.data.read_json("res://data/maps/rhein_ruhr.json")
	var pop_csv := "year," + ",".join(sim.state.region_ids) + ",total\n"
	var price_csv := "year," + ",".join(GOODS) + "\n"
	var build_csv := "year,levels_total,coal_mine,ironworks,weaver,grain_farm,private_capital\n"
	while sim.state.year <= 1880:
		if sim.state.week == 1:
			var y: int = sim.state.year
			var row := [str(y)]
			for rid in sim.state.region_ids:
				row.append(str(int(sim.state.regions[rid]["pop"])))
			row.append(str(int(sim.state.total_population())))
			pop_csv += ",".join(row) + "\n"
			var prow := [str(y)]
			for g in GOODS:
				prow.append("%.3f" % (sim.state.prices[g] / sim.data.base_price(g)))
			price_csv += ",".join(prow) + "\n"
			var lv := {"all": 0, "coal_mine": 0, "ironworks": 0, "weaver": 0, "grain_farm": 0}
			for rid in sim.state.region_ids:
				for b in sim.state.regions[rid]["buildings"]:
					lv["all"] += b["level"]
					if lv.has(b["type"]):
						lv[b["type"]] += b["level"]
			build_csv += "%d,%d,%d,%d,%d,%d,%d\n" % [y, lv["all"], lv["coal_mine"], lv["ironworks"], lv["weaver"], lv["grain_farm"], sim.state.private_capital]
		sim.tick()
	_write("res://docs/balance/einwohner.csv", pop_csv)
	_write("res://docs/balance/preise.csv", price_csv)
	_write("res://docs/balance/betriebe.csv", build_csv)
	print("Ziel 1880 vs. Simulation:")
	for r in map["regions"]:
		if r.has("pop_1880"):
			print("  %-12s %7d -> Sim %7d, echt %7d" % [r["id"], r["pop"], sim.state.regions[r["id"]]["pop"], r["pop_1880"]])
	for cid in sim.state.company_ids:
		var c: Dictionary = sim.state.companies[cid]
		var lv := 0
		for rid in sim.state.region_ids:
			for b in sim.state.regions[rid]["buildings"]:
				if b["owner"] == cid:
					lv += b["level"]
		print("  Firma %-28s Kasse %9d, Ebenen %d" % [c["name"], c["cash"], lv])
	quit(0)


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
