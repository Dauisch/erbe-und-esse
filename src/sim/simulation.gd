extends RefCounted
## Wirtschaftssimulation, ein Schritt = eine Woche.
## Deterministisch: gleiche Daten + gleiche Befehle = gleiches Ergebnis.
## Spieleraktionen laufen nur über apply_command(), damit Speichern, Wiederholen
## und später Mehrspieler möglich bleiben.

const GameData := preload("res://src/sim/game_data.gd")
const WorldState := preload("res://src/sim/world_state.gd")

const WORKFORCE_SHARE := 0.45     # Anteil der Einwohner, die arbeiten
const WAGE := 1.5                 # Taler pro Arbeiter und Woche
const PRICE_MIN := 0.25           # Preis mindestens 25 % vom Grundpreis
const PRICE_MAX := 1.75           # Preis höchstens 175 % vom Grundpreis
const PRICE_SPEED := 0.2          # wie schnell sich Preise anpassen
const BUILD_COST := 1000.0
const UPGRADE_COST := 2500.0
const GROWTH_GOOD := 0.00019      # ca. 1 % pro Jahr bei voller Versorgung
const GROWTH_WORST := -0.002      # Hunger: ca. -10 % pro Jahr

var data: GameData
var state: WorldState
var last_family_income: float = 0.0


func _init(p_data: GameData, p_state: WorldState) -> void:
	data = p_data
	state = p_state


static func new_game(start_path: String) -> RefCounted:
	var d := GameData.new()
	if not d.load_core():
		return null
	var start: Dictionary = GameData.read_json(start_path)
	var map: Dictionary = GameData.read_json(start["map"])
	var s := WorldState.new()
	s.setup_from_start(d, start, map)
	return load("res://src/sim/simulation.gd").new(d, s)


# ---------------------------------------------------------------- Befehle

func apply_command(cmd: Dictionary) -> bool:
	match cmd.get("type", ""):
		"build":
			return _cmd_build(cmd["region"], cmd["building"])
		"upgrade":
			return _cmd_upgrade(cmd["region"], int(cmd["index"]))
		"add_tech":
			if not state.techs.has(cmd["tech"]):
				state.techs.append(cmd["tech"])
			return true
	push_warning("Unbekannter Befehl: %s" % cmd)
	return false


func can_build(region_id: String, building_id: String) -> bool:
	if not state.regions.has(region_id) or not data.buildings.has(building_id):
		return false
	var def: Dictionary = data.buildings[building_id]
	var r: Dictionary = state.regions[region_id]
	if def.has("deposit") and float(r["deposits"].get(def["deposit"], 0)) <= 0.0:
		return false
	if def.get("requires", "") == "river" and not r["river"]:
		return false
	return state.treasury >= BUILD_COST


func _cmd_build(region_id: String, building_id: String) -> bool:
	if not can_build(region_id, building_id):
		return false
	state.treasury -= BUILD_COST
	for b in state.regions[region_id]["buildings"]:
		if b["type"] == building_id and b["stage"] == 0 and b["owner"] == "family":
			b["level"] += 1
			return true
	state.regions[region_id]["buildings"].append({"type": building_id, "stage": 0, "level": 1, "owner": "family"})
	return true


func _cmd_upgrade(region_id: String, index: int) -> bool:
	var list: Array = state.regions[region_id]["buildings"]
	if index < 0 or index >= list.size():
		return false
	var b: Dictionary = list[index]
	var stages: Array = data.buildings[b["type"]]["stages"]
	if b["stage"] + 1 >= stages.size():
		return false
	var tech: Variant = stages[b["stage"] + 1]["tech"]
	if tech != null and not state.techs.has(tech):
		return false
	var cost: float = UPGRADE_COST * b["level"]
	if b["owner"] == "family":
		if state.treasury < cost:
			return false
		state.treasury -= cost
	b["stage"] += 1
	return true


# ---------------------------------------------------------------- Woche

func tick() -> void:
	var pot_supply := _zero_goods()
	var pot_demand := _zero_goods()
	var plans: Array = []  # [{region, b, stage, mult}]

	# 1. Mögliche Produktion je Betrieb (Arbeiter, Boden, Lagerstätten)
	for rid in state.region_ids:
		var r: Dictionary = state.regions[rid]
		var needed := 0.0
		for b in r["buildings"]:
			needed += float(_stage(b)["workers"]) * b["level"]
		var labor := 1.0 if needed <= 0.0 else minf(1.0, r["pop"] * WORKFORCE_SHARE / needed)
		for b in r["buildings"]:
			var def: Dictionary = data.buildings[b["type"]]
			var stage := _stage(b)
			var mult: float = labor * b["level"]
			if def.has("fertility"):
				mult *= float(r["fertility"].get(def["fertility"], 5)) / 5.0
			if def.has("deposit"):
				mult *= minf(1.0, float(r["deposits"].get(def["deposit"], 0)) / 5.0)
			plans.append({"region": rid, "b": b, "stage": stage, "mult": mult})
			for g in stage["inputs"]:
				pot_demand[g] += float(stage["inputs"][g]) * mult
			for g in stage["outputs"]:
				pot_supply[g] += float(stage["outputs"][g]) * mult

	# 2. Bedarf der Bevölkerung
	var pop_demand := _zero_goods()
	for rid in state.region_ids:
		var k: float = state.regions[rid]["pop"] / 1000.0
		for need in data.basket:
			pop_demand[need["good"]] += float(need["amount"]) * k
	for g in data.good_ids:
		pot_demand[g] += pop_demand[g]

	# 3. Wie viel Input bekommt jeder Betrieb?
	var fill := {}
	for g in data.good_ids:
		fill[g] = 1.0 if pot_demand[g] <= 0.0 else minf(1.0, pot_supply[g] / pot_demand[g])

	# 4. Tatsächliche Produktion und Gewinne
	var supply := _zero_goods()
	var demand := pop_demand.duplicate()
	var family_income := 0.0
	for p in plans:
		var stage: Dictionary = p["stage"]
		var eff: float = p["mult"]
		for g in stage["inputs"]:
			if not data.is_local(g):
				eff = minf(eff, p["mult"] * fill[g])
		var value := 0.0
		for g in stage["inputs"]:
			var q := float(stage["inputs"][g]) * eff
			demand[g] += q
			value -= q * state.prices[g]
		for g in stage["outputs"]:
			var q := float(stage["outputs"][g]) * eff
			supply[g] += q
			value += q * state.prices[g]
		value -= float(stage["workers"]) * eff * WAGE
		if p["b"]["owner"] == "family":
			family_income += value
	state.treasury += family_income
	last_family_income = family_income

	# 5. Preise (lokale Güter wie Wasser haben keinen Marktpreis)
	for g in data.good_ids:
		state.supply[g] = supply[g]
		state.demand[g] = demand[g]
		if data.is_local(g):
			continue
		var ratio := PRICE_MAX if supply[g] <= 0.0 else clampf(demand[g] / supply[g], PRICE_MIN, PRICE_MAX)
		var target := data.base_price(g) * ratio
		state.prices[g] = lerpf(state.prices[g], target, PRICE_SPEED)

	# 6. Versorgung und Wachstum je Region
	for rid in state.region_ids:
		_update_region(rid, supply, demand)

	state.week += 1
	if state.week > state.WEEKS_PER_YEAR:
		state.week = 1
		state.year += 1


func _update_region(rid: String, supply: Dictionary, demand: Dictionary) -> void:
	var r: Dictionary = state.regions[rid]
	var k: float = r["pop"] / 1000.0
	# Wasser ist lokal: nur die Brunnen der eigenen Region zählen
	var water := 0.0
	for b in r["buildings"]:
		var out: Dictionary = _stage(b)["outputs"]
		if out.has("water"):
			water += float(out["water"]) * b["level"]
	var water_need := 70.0 * k
	r["water_fill"] = 1.0 if water_need <= 0.0 else minf(1.0, water / water_need)
	# Nahrung und Grundbedarf kommen vom gemeinsamen Markt
	var tier1 := 0.0
	var count := 0
	for need in data.basket:
		if int(need["tier"]) != 1 or data.is_local(need["good"]):
			continue
		var g: String = need["good"]
		tier1 += 1.0 if demand[g] <= 0.0 else minf(1.0, supply[g] / demand[g])
		count += 1
	r["food_fill"] = tier1 / maxf(1, count)
	var basic := minf(r["food_fill"], 0.5 + 0.5 * r["water_fill"])
	var rate := GROWTH_GOOD if basic >= 0.9 else lerpf(GROWTH_WORST, GROWTH_GOOD, clampf((basic - 0.5) / 0.4, 0.0, 1.0))
	r["pop"] = maxf(100.0, r["pop"] * (1.0 + rate))


func _stage(b: Dictionary) -> Dictionary:
	return data.buildings[b["type"]]["stages"][b["stage"]]


func _zero_goods() -> Dictionary:
	var d := {}
	for g in data.good_ids:
		d[g] = 0.0
	return d
