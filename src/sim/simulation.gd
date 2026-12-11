extends RefCounted
## Wirtschaftssimulation, ein Schritt = eine Woche.
## Deterministisch: gleiche Daten + gleiche Befehle = gleiches Ergebnis.
## Spieleraktionen laufen nur über apply_command(), damit Speichern, Wiederholen
## und später Mehrspieler möglich bleiben.

const GameData := preload("res://src/sim/game_data.gd")
const WorldState := preload("res://src/sim/world_state.gd")
const Dynasty := preload("res://src/sim/dynasty.gd")

const WORKFORCE_SHARE := 0.45     # Anteil der Einwohner, die arbeiten
const WAGE := 1.5                 # Taler pro Arbeiter und Woche
const PRICE_MIN := 0.25           # Preis mindestens 25 % vom Grundpreis
const PRICE_MAX := 1.75           # Preis höchstens 175 % vom Grundpreis
const PRICE_SPEED := 0.2          # wie schnell sich Preise anpassen
const BUILD_COST := 1000.0
const UPGRADE_COST := 2500.0
const GROWTH_GOOD := 0.00019      # ca. 1 % pro Jahr bei voller Versorgung
const GROWTH_WORST := -0.002      # Hunger: ca. -10 % pro Jahr
const COST_WEEKS := 90.0          # Baukosten = so viele Wochen Umsatz bei Grundpreisen
const PAYOUT := 0.003              # Anteil der Firmenkasse, der pro Woche an die Eigentümer geht
const MAX_BUILDS := 3             # Neubauten je Investor und Monat
const MIN_PRICE_TO_BUILD := 0.95  # neu gebaut wird nur, wenn das Gut nicht schon im Überfluss da ist
const SERVICE_SHARE := 0.08       # Dienstleistungs-Stellen je Einwohner (Handwerk, Handel, Dienstboten)
const FAVOUR_BONUS := 1.6         # Firmen bauen bevorzugt ihre Spezialität
const HOME_BONUS := 1.2           # Firmen bauen lieber in ihrer Heimatregion
const CLUSTER_PER_LEVEL := 0.02  # je Ebene gleicher Art in der Region
const CLUSTER_MAX := 0.6
const CAPITAL_CAP := 900000.0     # mehr legen kleine Besitzer nicht an
const IMPORT_SHARE := 0.6         # Anteil einer Lücke, den Händler von außen decken
const EXPORT_SHARE := 0.6         # Anteil eines Überschusses, der nach außen verkauft wird
const RURAL_INFLOW := 0.015 / 52.0 # Landflucht: Zuzug vom Land pro Woche (Anteil der Stadtbevölkerung)
const FARM_PULL_CUT := 0.6         # Hofarbeit zieht kaum Zuwanderer an
const MOVE_RATE := 0.006 / 52.0   # Umzug aus Städten mit wenig Arbeit in Städte mit viel Arbeit
const OTHERS_REINVEST := 0.8      # Anteil der Gewinne kleiner Besitzer, der neu investiert wird
const MIN_ROI := 0.08             # KI baut nur, wenn sich der Bau in 4 Jahren bezahlt macht
const LAND_PER_POINT := 1.5         # Ebenen je Punkt Fruchtbarkeit
const SEAM_PER_POINT := 6         # Ebenen je Punkt Lagerstätte (Zechen und Gruben)
const RIVER_SLOTS := 8.0          # Ebenen je Betrieb, der einen Fluss braucht (Fischerei)
## Baustoffe je 1000 Taler Baukosten (über 26 Wochen verteilt) und je neuem Einwohner (Wohnungsbau)
const BUILD_MATERIALS := {"bricks": 12.0, "planks": 8.0, "stone": 4.0, "tools": 0.5}
const HOUSING_MATERIALS := {"bricks": 1.2, "planks": 0.8, "stone": 0.3}
const BUILD_WEEKS := 26.0
const INTEREST := 0.05            # Zins pro Jahr auf Kredite der Familie
const LOAN_BASE := 30000.0        # Kreditrahmen ohne Sicherheiten
const LOAN_COLLATERAL := 0.3      # zusätzlich je Taler Wert der eigenen Betriebe
const SCRAP_VALUE := 0.25
const COMPANY_LOAN_BASE := 60000.0  # Kreditrahmen einer Firma ohne Sicherheiten
const COMPANY_REPAY := 0.1          # Anteil der Kasse, mit dem Firmen pro Woche tilgen
const CASH_SOFT_CAP := 1000000.0    # darüber schütten Firmen mehr aus (sonst horten sie)
const EXTRA_PAYOUT := 0.05         # Anteil der Baukosten, den man beim Abriss zurückbekommt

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
	if start.has("events"):
		d.load_events(start["events"])
	var s := WorldState.new()
	s.setup_from_start(d, start, map)
	return load("res://src/sim/simulation.gd").new(d, s)


# ---------------------------------------------------------------- Befehle

func apply_command(cmd: Dictionary) -> bool:
	match cmd.get("type", ""):
		"build":
			return _cmd_build(cmd["region"], cmd["building"], cmd.get("pos", []), float(cmd.get("land", 0.0)), float(cmd.get("site", 1.0)))
		"upgrade":
			return _cmd_upgrade(cmd["region"], int(cmd["index"]))
		"close":
			return _cmd_close(cmd["region"], int(cmd["index"]))
		"loan":
			return _cmd_loan(float(cmd["amount"]))
		"repay":
			return _cmd_repay(float(cmd["amount"]))
		"road":
			return _cmd_road(String(cmd["region"]), cmd["pts"])
		"clear":
			return _cmd_clear(String(cmd["region"]), cmd["pos"], String(cmd.get("deal", "pay")))
		"landmark":
			return _cmd_landmark(String(cmd["id"]), String(cmd["region"]))
		"lobby":
			return _cmd_lobby(String(cmd["law"]), String(cmd["option"]))
		"ai_event":
			return add_ai_event(cmd["event"])
		"event_choice":
			return _cmd_event_choice(String(cmd["id"]), int(cmd["choice"]))
		"add_tech":
			if not state.techs.has(cmd["tech"]):
				state.techs.append(cmd["tech"])
			return true
	push_warning("Unbekannter Befehl: %s" % cmd)
	return false


func can_build(region_id: String, building_id: String) -> bool:
	if not state.regions.has(region_id) or not data.buildings.has(building_id):
		return false
	if data.buildings[building_id].get("public", false) or not tech_ready(building_id):
		return false
	var def: Dictionary = data.buildings[building_id]
	var r: Dictionary = state.regions[region_id]
	if def.has("deposit") and float(r["deposits"].get(def["deposit"], 0)) <= 0.0:
		return false
	if def.get("requires", "") == "river" and not r["river"]:
		return false
	if not _has_room(region_id, building_id):
		return false
	return state.treasury >= build_cost(building_id)


## Darf der Betrieb hier überhaupt stehen (Lagerstätte, Fluss)? Platz und Geld zählen nicht.
func allowed_here(region_id: String, building_id: String) -> bool:
	var def: Dictionary = data.buildings[building_id]
	var r: Dictionary = state.regions[region_id]
	if def.get("public", false) or not tech_ready(building_id):
		return false
	if def.has("deposit") and float(r["deposits"].get(def["deposit"], 0)) <= 0.0:
		return false
	if def.get("requires", "") == "river" and not r["river"]:
		return false
	return true


## Ist die erste Stufe schon erfunden? (Farbenfabrik erst ab 1863)
func tech_ready(building_id: String) -> bool:
	var t: Variant = data.buildings[building_id]["stages"][0]["tech"]
	return t == null or state.techs.has(t)


func has_room(region_id: String, building_id: String) -> bool:
	return _has_room(region_id, building_id)


func best_stage(building_id: String) -> int:
	return _best_stage(building_id)


func can_upgrade(region_id: String, index: int) -> bool:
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
	return b["owner"] != "family" or state.treasury >= upgrade_cost(b)


func build_cost(building_id: String) -> float:
	var stage: Dictionary = data.buildings[building_id]["stages"][0]
	var revenue := 0.0
	for g in stage["outputs"]:
		if not data.is_local(g):
			revenue += float(stage["outputs"][g]) * data.base_price(g)
	return maxf(BUILD_COST, revenue * COST_WEEKS)


func upgrade_cost(b: Dictionary) -> float:
	var c: float = build_cost(b["type"]) * 0.8 * b["level"]
	if b["owner"] == "family" and has_trait("gebildet"):
		c *= 0.9
	return c


## Eigenschaft des Familienoberhaupts
func has_trait(t: String) -> bool:
	return not state.family.is_empty() and Dynasty.head_has(state.family, t)


func family_interest() -> float:
	return INTEREST - (0.01 if has_trait("sparsam") else 0.0)


func _family_year() -> void:
	if state.family.is_empty():
		return
	if has_trait("ehrgeizig"):
		state.prestige += 1.0
	for n in Dynasty.year_passes(state.family, state.year):
		n["year"] = state.year
		state.family_news.append(n)
	while state.family_news.size() > 20:
		state.family_news.pop_front()


## Fruchtbarkeit und Lagerstätten begrenzen, wie viele Ebenen eine Region tragen kann.
func _has_room(region_id: String, building_id: String) -> bool:
	var def: Dictionary = data.buildings[building_id]
	var key := ""
	var cap := 0.0
	var r: Dictionary = state.regions[region_id]
	if def.has("fertility"):
		key = "f:" + def["fertility"]
		cap = float(r["fertility"].get(def["fertility"], 0)) * LAND_PER_POINT
	elif def.has("deposit"):
		key = "d:" + def["deposit"]
		cap = float(r["deposits"].get(def["deposit"], 0)) * SEAM_PER_POINT
	elif def.get("requires", "") == "river":
		key = "river:" + building_id
		cap = RIVER_SLOTS
	else:
		return true
	var used := 0
	for b in r["buildings"]:
		var d2: Dictionary = data.buildings[b["type"]]
		var k2: String = ("f:" + d2["fertility"]) if d2.has("fertility") else (("d:" + d2["deposit"]) if d2.has("deposit") else ("river:" + b["type"]))
		if k2 == key:
			used += b["level"]
	return used < cap


## pos: Grundstück in der Stadtansicht [x, z] (leer = irgendwo in der Region).
## land: Lage 0 (Stadtrand) bis 1 (Marktplatz); Boden in der Mitte ist teurer.
## site: Standortvorteil (1,0 normal, bis 1,2 am Fluss und an der Bahn: billigerer Transport)
func _cmd_build(region_id: String, building_id: String, pos: Array = [], land: float = 0.0, site: float = 1.0) -> bool:
	var cost := build_cost(building_id) + plot_cost(building_id, land)
	if not can_build(region_id, building_id) or state.treasury < cost:
		return false
	state.treasury -= cost
	_add_level(region_id, building_id, "family")
	# Standortvorteil als Mittel über alle Ebenen des Betriebs
	for b in state.regions[region_id]["buildings"]:
		if b["type"] == building_id and b["owner"] == "family" and b["stage"] == _best_stage(building_id):
			var n: int = b["level"]
			b["site"] = (float(b.get("site", 1.0)) * (n - 1) + clampf(site, 1.0, SITE_MAX)) / n
	if pos.size() == 2:
		var r: Dictionary = state.regions[region_id]
		if not r.has("plots"):
			r["plots"] = []
		r["plots"].append({"type": building_id, "x": float(pos[0]), "z": float(pos[1]), "year": state.year})
	return true


## Abriss eines Wohnhauses, um Platz zu schaffen. Mit den Bewohnern wird verhandelt:
## "pay" = Entschädigung zahlen, "promise" = neues Haus versprechen (später bezahlt, Ansehen kommt zurück),
## "force" = ohne Einigung räumen (kostet viel Ansehen).
func _cmd_clear(region_id: String, pos: Array, deal: String) -> bool:
	if not state.regions.has(region_id) or pos.size() != 2:
		return false
	var c: Dictionary = clear_terms(deal)
	if state.treasury < float(c["cost"]):
		return false
	state.treasury -= float(c["cost"])
	state.prestige = maxf(0.0, state.prestige + float(c["prestige"]))
	var r: Dictionary = state.regions[region_id]
	if not r.has("cleared"):
		r["cleared"] = []
	r["cleared"].append([float(pos[0]), float(pos[1])])
	if deal == "promise":
		if not r.has("promises"):
			r["promises"] = []
		r["promises"].append({"due": state.year * 52 + state.week + 52})
	return true


## Eigene Straße (Start, Kurvenpunkt, Ende in Metern der Stadtansicht). Der Bürgermeister baut sie,
## die Familie zahlt. Neue Straßen locken Zuzug: je 100 m +0,08 % Wachstum im Jahr, höchstens +0,4 %.
func _cmd_road(region_id: String, pts: Array) -> bool:
	if not state.regions.has(region_id) or pts.size() != 6:
		return false
	var m := road_length(pts)
	if m < 8.0 or m > ROAD_MAX:
		return false
	var cost := road_cost(pts)
	if state.treasury < cost:
		return false
	state.treasury -= cost
	var r: Dictionary = state.regions[region_id]
	if not r.has("roads"):
		r["roads"] = []
	var p := []
	for v in pts:
		p.append(snappedf(float(v), 0.1))
	r["roads"].append({"pts": p, "year": state.year})
	r["road_m"] = float(r.get("road_m", 0.0)) + m
	return true


static func road_point(pts: Array, u: float) -> Vector2:
	var a := Vector2(float(pts[0]), float(pts[1]))
	var c := Vector2(float(pts[2]), float(pts[3]))
	var b := Vector2(float(pts[4]), float(pts[5]))
	return a.lerp(c, u).lerp(c.lerp(b, u), u)


static func road_length(pts: Array) -> float:
	var m := 0.0
	var prev := road_point(pts, 0.0)
	for k in range(1, 21):
		var q := road_point(pts, k / 20.0)
		m += prev.distance_to(q)
		prev = q
	return m


func road_cost(pts: Array) -> float:
	return ceilf(road_length(pts) * ROAD_PRICE)


## Kosten und Ansehen je Verhandlungsergebnis
func clear_terms(deal: String) -> Dictionary:
	match deal:
		"pay":
			return {"cost": CLEAR_PAY, "prestige": 0.0}
		"promise":
			return {"cost": CLEAR_PAY * 0.4, "prestige": -1.0, "later": CLEAR_PAY * 0.8, "back": 2.0}
		_:
			return {"cost": 0.0, "prestige": -4.0}


## Versprochene Häuser nach einem Jahr bauen: kostet den Rest, bringt Ansehen zurück
func _check_promises() -> void:
	var now: int = state.year * 52 + state.week
	for rid in state.region_ids:
		var r: Dictionary = state.regions[rid]
		var list: Array = r.get("promises", [])
		for i in range(list.size() - 1, -1, -1):
			if int(list[i]["due"]) <= now:
				var t: Dictionary = clear_terms("promise")
				state.treasury -= float(t["later"])
				state.prestige += float(t["back"])
				state.family_news.append({"key": "promise", "name": rid, "year": state.year})
				list.remove_at(i)


## Bodenpreis: am Stadtrand nichts extra, am Marktplatz die Hälfte der Baukosten dazu
func plot_cost(building_id: String, land: float) -> float:
	return build_cost(building_id) * LAND_PRICE * clampf(land, 0.0, 1.0)


## Eigene Grundstücke in der Stadt, nur solange die Familie dort noch so einen Betrieb hat
func family_plots(region_id: String) -> Array:
	var r: Dictionary = state.regions[region_id]
	var owned := {}
	for b in r["buildings"]:
		if b["owner"] == "family":
			owned[b["type"]] = int(owned.get(b["type"], 0)) + int(b["level"])
	var out := []
	for p in r.get("plots", []):
		if int(owned.get(p["type"], 0)) > 0:
			owned[p["type"]] = int(owned[p["type"]]) - 1
			out.append(p)
	return out


func _order_materials(per_unit: Dictionary, units: float) -> void:
	for g in per_unit:
		state.construction[g] = float(state.construction.get(g, 0.0)) + float(per_unit[g]) * units


func _add_level(region_id: String, building_id: String, owner: String) -> void:
	_order_materials(BUILD_MATERIALS, build_cost(building_id) / 1000.0)
	var stage := _best_stage(building_id)
	for b in state.regions[region_id]["buildings"]:
		if b["type"] == building_id and b["stage"] == stage and b["owner"] == owner:
			b["level"] += 1
			return
	state.regions[region_id]["buildings"].append({"type": building_id, "stage": stage, "level": 1, "owner": owner})


## Höchste Stufe, deren Technik bekannt ist
func _best_stage(building_id: String) -> int:
	var stages: Array = data.buildings[building_id]["stages"]
	var best := 0
	for i in stages.size():
		var t: Variant = stages[i]["tech"]
		if t == null or state.techs.has(t):
			best = i
	return best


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
	var cost: float = upgrade_cost(b)
	if b["owner"] == "family":
		if state.treasury < cost:
			return false
		state.treasury -= cost
	b["stage"] += 1
	return true


func _cmd_close(region_id: String, index: int) -> bool:
	if not state.regions.has(region_id):
		return false
	var list: Array = state.regions[region_id]["buildings"]
	if index < 0 or index >= list.size() or list[index]["owner"] != "family":
		return false
	var b: Dictionary = list[index]
	state.treasury += build_cost(b["type"]) * SCRAP_VALUE
	b["level"] -= 1
	if b["level"] <= 0:
		list.remove_at(index)
	return true


## Wert aller Betriebe der Familie (Baukosten je Ebene)
func family_assets() -> float:
	var v := 0.0
	for rid in state.region_ids:
		for b in state.regions[rid]["buildings"]:
			if b["owner"] == "family":
				v += build_cost(b["type"]) * b["level"]
	return v


## Gründung: die Firma baut ihr erstes Werk (aus Kasse und Kredit), z. B. Hoesch 1871 in Dortmund
func _found_company(cid: String) -> void:
	var c: Dictionary = state.companies[cid]
	c["started"] = true
	for e in c.get("founding", []):
		for i in int(e[2]):
			var cost := build_cost(e[1])
			_add_level(e[0], e[1], cid)
			if c["cash"] >= cost:
				c["cash"] -= cost
			else:
				c["debt"] = float(c.get("debt", 0.0)) + cost - c["cash"]
				c["cash"] = 0.0


## Reinvermögen: Kasse plus Betriebe minus Schulden
func net_worth() -> float:
	return state.treasury + family_assets() - state.debt


func company_worth(cid: String) -> float:
	var c: Dictionary = state.companies[cid]
	return float(c["cash"]) + company_assets(cid) - float(c.get("debt", 0.0))


## Rangliste der Familie und aller gegründeten Firmen nach Reinvermögen, größte zuerst
func ranking() -> Array:
	var list := [{"id": "family", "worth": net_worth()}]
	for cid in state.companies:
		if state.companies[cid].get("started", true):
			list.append({"id": cid, "worth": company_worth(cid)})
	list.sort_custom(func(a, b): return a["worth"] > b["worth"])
	return list


func company_assets(cid: String) -> float:
	var v := 0.0
	for rid in state.region_ids:
		for b in state.regions[rid]["buildings"]:
			if b["owner"] == cid:
				v += build_cost(b["type"]) * b["level"]
	return v


func max_debt() -> float:
	return LOAN_BASE + family_assets() * LOAN_COLLATERAL


func _cmd_loan(amount: float) -> bool:
	if amount <= 0.0 or state.debt + amount > max_debt() + 0.01:
		return false
	state.debt += amount
	state.treasury += amount
	return true


func _cmd_repay(amount: float) -> bool:
	amount = minf(amount, state.debt)
	if amount <= 0.0 or state.treasury < amount:
		return false
	state.debt -= amount
	state.treasury -= amount
	return true


## Gebäude der Familie mit Gewinn pro Woche, für die Oberfläche
func family_buildings() -> Array:
	var out := []
	for rid in state.region_ids:
		var list: Array = state.regions[rid]["buildings"]
		for i in list.size():
			var b: Dictionary = list[i]
			if b["owner"] == "family":
				out.append({"region": rid, "index": i, "b": b, "profit": expected_profit(rid, b["type"], b["stage"]) * b["level"]})
	return out


# ---------------------------------------------------------------- Wahrzeichen

## Stand eines Wahrzeichens in einer Region: "" (keins), "building", "done"
func landmark_state(id: String, region_id: String) -> String:
	var def: Dictionary = data.landmarks.get(id, {})
	if def.has("historical"):
		var h: Dictionary = def["historical"]
		return "done" if state.year >= int(h["to"]) else ("building" if state.year >= int(h["from"]) else "")
	for l in state.landmarks:
		if l["id"] == id and (l["region"] == region_id or def.get("once", false)):
			return "done" if l["done"] else "building"
	return ""


func can_landmark(id: String, region_id: String) -> bool:
	var def: Dictionary = data.landmarks.get(id, {})
	if def.is_empty():
		return false
	if def.has("historical"):
		return def.get("region", "") == region_id and landmark_state(id, region_id) == "building" and state.treasury >= float(def["donation"])
	return landmark_state(id, region_id) == "" and state.treasury >= float(def["cost"])


func _cmd_landmark(id: String, region_id: String) -> bool:
	if not can_landmark(id, region_id):
		return false
	var def: Dictionary = data.landmarks[id]
	if def.has("historical"):
		state.treasury -= float(def["donation"])
		state.prestige += float(def["prestige_per_donation"])
		return true
	state.treasury -= float(def["cost"])
	_order_materials(BUILD_MATERIALS, float(def["cost"]) / 1000.0)
	state.landmarks.append({"id": id, "region": region_id, "weeks_left": int(def["weeks"]), "done": false})
	return true


func _build_landmarks() -> void:
	for l in state.landmarks:
		if l["done"]:
			continue
		l["weeks_left"] = int(l["weeks_left"]) - 1
		if l["weeks_left"] > 0:
			continue
		l["done"] = true
		var eff: Dictionary = data.landmarks[l["id"]].get("effects", {})
		var r: Dictionary = state.regions[l["region"]]
		state.prestige += float(eff.get("prestige", 0.0))
		r["growth_bonus"] = float(r.get("growth_bonus", 0.0)) + float(eff.get("growth", 0.0))
		r["productivity"] = float(r.get("productivity", 1.0)) * float(eff.get("productivity", 1.0))
		state.family_news.append({"key": "landmark", "name": l["id"], "year": state.year})


# ---------------------------------------------------------------- Politik

func _law_effects() -> Array:
	var out := []
	for law in data.laws:
		var cur: String = state.laws.get(law["id"], law["start"])
		for o in law["options"]:
			if o["id"] == cur:
				out.append(o["effects"])
	return out


func law_factor(key: String) -> float:
	var f := 1.0
	for e in _law_effects():
		f *= float(e.get(key, 1.0))
	return f


func law_sum(key: String) -> float:
	var v := 0.0
	for e in _law_effects():
		v += float(e.get(key, 0.0))
	return v


func law_import(good: String) -> float:
	var f := 1.0
	for e in _law_effects():
		if e.has("import_factor") and e.get("goods", []).has(good):
			f *= float(e["import_factor"])
	return f


func law_category(cat: String) -> float:
	var f := 1.0
	for e in _law_effects():
		if e.get("category", "") == cat:
			f *= float(e.get("productivity", 1.0))
	return f


## Einfluss der Interessengruppen (Summe 1): nach Arbeitsplätzen, Arbeiter erst mit dem Reichstagswahlrecht 1867 stark
func group_strength() -> Dictionary:
	var ind := 0.0
	var agr := 0.0
	for rid in state.region_ids:
		for b in state.regions[rid]["buildings"]:
			var w: float = float(_stage(b)["workers"]) * b["level"]
			var cat: String = data.buildings[b["type"]]["category"]
			if cat == "agriculture":
				agr += w
			elif cat == "industry" or cat == "extraction":
				ind += w
	var tot := maxf(1.0, ind + agr)
	var g := {"industrielle": 0.2 + ind / tot, "grundbesitzer": 0.2 + agr / tot * 1.2, "arbeiter": ind / tot * (1.0 if state.year >= 1867 else 0.3)}
	var sum := 0.0
	for k in g:
		sum += g[k]
	for k in g:
		g[k] /= sum
	return g


func law_support(law_id: String, option_id: String) -> float:
	var g := group_strength()
	var v := 0.0
	for law in data.laws:
		if law["id"] != law_id:
			continue
		for o in law["options"]:
			if o["id"] == option_id:
				for k in g:
					v += g[k] * (float(o["stance"].get(k, 0.0)) + 1.0) / 2.0
	return v + minf(0.15, state.prestige / 400.0)


const LOBBY_PRESTIGE := 10.0
const SITE_MAX := 1.2             # bester Standortvorteil (Fluss + Bahn)
const ROAD_PRICE := 12.0           # Taler je Meter gepflasterter Straße
const ROAD_MAX := 260.0            # längste Straße auf einmal
const CLEAR_PAY := 2500.0          # Entschädigung für eine Familie, die ihr Haus räumt
const LAND_PRICE := 0.5            # Aufschlag für ein Grundstück am Marktplatz (Anteil der Baukosten)
const FAMILY_UPKEEP := 30.0        # Taler pro Woche für den Haushalt der Familie
const FAMILY_SPEND := 0.002        # dazu 0,2 % der Kasse pro Woche (etwa 10 % im Jahr)
var last_family_spending := 0.0
const LOBBY_COST := 5000.0


func can_lobby(law_id: String, option_id: String) -> bool:
	return state.laws.get(law_id, "") != option_id and state.prestige >= LOBBY_PRESTIGE and state.treasury >= LOBBY_COST and law_support(law_id, option_id) >= 0.5


func _cmd_lobby(law_id: String, option_id: String) -> bool:
	if not can_lobby(law_id, option_id):
		return false
	state.prestige -= LOBBY_PRESTIGE
	state.treasury -= LOBBY_COST
	state.laws[law_id] = option_id
	return true


# ---------------------------------------------------------------- Ereignisse

## Produkt aller aktiven Faktoren einer Art (harvest, export, invest); good optional
func effect_factor(kind: String, good := "") -> float:
	var f := 1.0
	for e in state.effects:
		if e["kind"] == kind and (not e.has("good") or e["good"] == good):
			f *= float(e["value"])
	return f


func effect_sum(kind: String) -> float:
	var v := 0.0
	for e in state.effects:
		if e["kind"] == kind:
			v += float(e["value"])
	return v


func _check_events() -> void:
	for ev in data.events:
		if state.events_done.has(ev["id"]) or int(ev["year"]) != state.year or int(ev["week"]) > state.week:
			continue
		state.events_done.append(ev["id"])
		_apply_effects(ev.get("effects", []))
		state.news.append({"id": ev["id"], "year": state.year, "week": state.week})
		if state.news.size() > 30:
			state.news.pop_front()
		if ev.has("choices"):
			state.pending.append({"id": ev["id"], "weeks": 8})
			return
	# ohne Wahl gilt nach 8 Wochen die erste Möglichkeit
	for i in range(state.pending.size() - 1, -1, -1):
		state.pending[i]["weeks"] = int(state.pending[i]["weeks"]) - 1
		if state.pending[i]["weeks"] <= 0:
			_cmd_event_choice(state.pending[i]["id"], 0)


func _apply_effects(list: Array) -> void:
	for e in list:
		match String(e["kind"]):
			"treasury":
				state.treasury += float(e["value"])
			"prestige":
				state.prestige += float(e["value"])
			"law":
				state.laws[e["law"]] = e["option"]
			"company_cash":
				# Staatsaufträge und Patente (z. B. Krupp 1852 und 1859)
				if state.companies.has(e["company"]):
					state.companies[e["company"]]["cash"] += float(e["value"])
			_:
				var copy: Dictionary = e.duplicate()
				copy["weeks"] = int(e.get("weeks", 1))
				state.effects.append(copy)


func _age_effects() -> void:
	for i in range(state.effects.size() - 1, -1, -1):
		state.effects[i]["weeks"] = int(state.effects[i]["weeks"]) - 1
		if state.effects[i]["weeks"] <= 0:
			state.effects.remove_at(i)


## Ereignis aus der Geschichte oder von der KI
func event(id: String) -> Dictionary:
	if state.ai_events.has(id):
		return state.ai_events[id]
	return data.event(id)


## Geprüftes KI-Ereignis (siehe ai_events.gd) als Nachricht und offene Entscheidung einreihen
func add_ai_event(ev: Dictionary) -> bool:
	if ev.get("choices", []).size() < 2:
		return false
	var id := "ki_%d_%d_%d" % [state.year, state.week, state.ai_events.size()]
	var copy: Dictionary = ev.duplicate(true)
	copy["id"] = id
	copy["year"] = state.year
	copy["week"] = state.week
	state.ai_events[id] = copy
	state.news.append({"id": id, "year": state.year, "week": state.week})
	if state.news.size() > 30:
		state.news.pop_front()
	state.pending.append({"id": id, "weeks": 8})
	return true


func _cmd_event_choice(id: String, choice: int) -> bool:
	for i in state.pending.size():
		if state.pending[i]["id"] == id:
			var ev: Dictionary = event(id)
			var choices: Array = ev.get("choices", [])
			if choice < 0 or choice >= choices.size():
				return false
			state.pending.remove_at(i)
			_apply_effects(choices[choice].get("effects", []))
			return true
	return false


# ---------------------------------------------------------------- Woche

func tick() -> void:
	var pot_supply := _zero_goods()
	var pot_demand := _zero_goods()
	var plans: Array = []  # [{region, b, stage, mult}]

	# 1. Mögliche Produktion je Betrieb (Arbeiter, Boden, Lagerstätten)
	var total_pop := state.total_population()
	for rid in state.region_ids:
		var r: Dictionary = state.regions[rid]
		var needed := 0.0
		var farm := 0.0
		for b in r["buildings"]:
			var w: float = float(_stage(b)["workers"]) * b["level"]
			needed += w
			if data.buildings[b["type"]]["category"] == "agriculture":
				farm += w
		r["farm_jobs"] = farm
		var service_workers: float = r["pop"] * SERVICE_SHARE + total_pop * float(r.get("hub", 0.0))
		var free_workers: float = maxf(0.0, r["pop"] * WORKFORCE_SHARE - service_workers * 0.5)
		var labor := 1.0 if needed <= 0.0 else minf(1.0, free_workers / needed)
		# Dienstleistungen: lokaler Bedarf plus Handel und Verwaltung für das ganze Land (hub)
		r["jobs"] = needed + r["pop"] * SERVICE_SHARE + total_pop * float(r.get("hub", 0.0))
		r["labor"] = labor
		for b in r["buildings"]:
			var def: Dictionary = data.buildings[b["type"]]
			var stage := _stage(b)
			var mult: float = labor * b["level"] * float(b.get("site", 1.0))
			if def.has("fertility"):
				mult *= float(r["fertility"].get(def["fertility"], 5)) / 5.0
			if def.has("deposit"):
				mult *= minf(1.0, float(r["deposits"].get(def["deposit"], 0)) / 5.0)
			mult *= float(r.get("bonus", {}).get(b["type"], 1.0))
			if def["category"] == "agriculture":
				mult *= effect_factor("harvest")
			mult *= float(r.get("productivity", 1.0)) * law_category(def["category"])
			plans.append({"region": rid, "b": b, "stage": stage, "mult": mult})
			for g in stage["inputs"]:
				pot_demand[g] += float(stage["inputs"][g]) * mult
			for g in stage["outputs"]:
				pot_supply[g] += float(stage["outputs"][g]) * mult

	# 2. Bedarf der Bevölkerung: billige Waren werden mehr gekauft, teure weniger
	var pop_demand := _zero_goods()
	for rid in state.region_ids:
		var k: float = state.regions[rid]["pop"] / 1000.0
		for need in data.basket:
			var g: String = need["good"]
			var elastic := 1.0
			if not data.is_local(g):
				var rel: float = state.prices[g] / data.base_price(g) / state.price_index
				elastic = clampf(pow(rel, -0.3 if int(need["tier"]) == 1 else -0.8), 0.6, 2.0)
			pop_demand[g] += float(need["amount"]) * k * elastic
	# Neue Techniken schaffen Bedarf (Bahnbau: Eisen und Kohle)
	for t in data.techs:
		if t.has("demand") and state.techs.has(t["id"]):
			for g in t["demand"]:
				pop_demand[g] += float(t["demand"][g]) * state.total_population() / 1000.0
	# Ereignisse (Krieg, Dombau) schaffen zusätzlichen Bedarf
	for e in state.effects:
		if e["kind"] == "demand":
			pop_demand[e["good"]] += float(e["value"]) * total_pop / 1000.0
	# Baustellen: Betriebe und Wohnungen brauchen Ziegel, Bretter und Steine
	for g in state.construction:
		pop_demand[g] += float(state.construction[g]) / BUILD_WEEKS
	for g in data.good_ids:
		pot_demand[g] += pop_demand[g]

	# 3. Wie viel Input bekommt jeder Betrieb? Händler decken einen Teil der Lücke von außen.
	var fill := {}
	for g in data.good_ids:
		var imp := maxf(0.0, pot_demand[g] - pot_supply[g]) * IMPORT_SHARE * law_import(g)
		fill[g] = 1.0 if pot_demand[g] <= 0.0 else minf(1.0, (pot_supply[g] + imp) / pot_demand[g])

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
		value -= float(stage["workers"]) * eff * wage()
		var owner: String = p["b"]["owner"]
		if owner == "family":
			family_income += value
		elif state.companies.has(owner):
			state.companies[owner]["cash"] += value
		elif value > 0.0:
			state.private_capital += value * OTHERS_REINVEST
	if family_income > 0.0 and has_trait("geschaeftssinn"):
		family_income *= 1.1
	family_income -= state.debt * family_interest() / 52.0
	# Haushalt, Dienerschaft und Repräsentation: fester Betrag plus ein Teil des Vermögens
	last_family_spending = FAMILY_UPKEEP + maxf(0.0, state.treasury) * FAMILY_SPEND
	family_income -= last_family_spending
	state.treasury += family_income
	last_family_income = family_income
	for cid in state.company_ids:
		var c: Dictionary = state.companies[cid]
		if int(c.get("founded", 0)) > state.year:
			continue
		var debt := float(c.get("debt", 0.0))
		if debt > 0.0:
			c["cash"] -= debt * INTEREST / 52.0
			var rep_amt := minf(debt, maxf(0.0, c["cash"]) * COMPANY_REPAY)
			c["debt"] = debt - rep_amt
			c["cash"] -= rep_amt
		c["cash"] *= 1.0 - PAYOUT
		if c["cash"] > CASH_SOFT_CAP:
			c["cash"] -= (c["cash"] - CASH_SOFT_CAP) * EXTRA_PAYOUT
	state.private_capital *= 1.0 - PAYOUT

	# 5. Preise (lokale Güter wie Wasser haben keinen Marktpreis)
	for g in data.good_ids:
		state.supply[g] = supply[g]
		state.demand[g] = demand[g]
		if data.is_local(g):
			continue
		var imp := maxf(0.0, demand[g] - supply[g]) * IMPORT_SHARE * law_import(g)
		# Ausfuhr: der Weltmarkt nimmt viel ab, aber je mehr man liefert, desto weniger zahlt er
		# (weiche Grenze W = Inlandsbedarf × export_cap; bei Ausfuhr W zählt sie nur noch 69 %)
		# "world": fester Weltmarkt (Einheiten pro Woche), z. B. Teerfarben, die fast nur ins Ausland gehen
		var world: float = maxf(1.0, maxf(demand[g] * float(data.goods[g].get("export_cap", 0.15)), float(data.goods[g].get("world", 0.0))) * effect_factor("export", g))
		var exp: float = maxf(0.0, supply[g] - demand[g]) * float(data.goods[g].get("export_share", EXPORT_SHARE))
		var exp_eff: float = world * log(1.0 + exp / world)
		var ratio := PRICE_MAX if supply[g] + imp <= 0.0 else clampf((demand[g] + exp_eff) / (supply[g] + imp), PRICE_MIN, PRICE_MAX)
		state.imports[g] = imp
		state.exports[g] = exp
		var target := data.base_price(g) * ratio
		state.prices[g] = lerpf(state.prices[g], target, PRICE_SPEED)

	var idx_now := 0.0
	var idx_base := 0.0
	for need in data.basket:
		var g: String = need["good"]
		if data.is_local(g):
			continue
		idx_now += float(need["amount"]) * state.prices[g]
		idx_base += float(need["amount"]) * data.base_price(g)
	state.price_index = lerpf(state.price_index, idx_now / idx_base, 0.05)
	# Baustellen werden abgearbeitet
	for g in state.construction.keys():
		state.construction[g] *= 1.0 - 1.0 / BUILD_WEEKS

	# 6. Versorgung und Wachstum je Region
	for rid in state.region_ids:
		_update_region(rid, supply, demand)
	_migrate()

	# 7. Firmen und kleine Besitzer investieren (alle 4 Wochen)
	if state.week % 4 == 0:
		_invest()

	_age_effects()
	_check_promises()
	_build_landmarks()
	state.week += 1
	if state.week > state.WEEKS_PER_YEAR:
		state.week = 1
		state.year += 1
		_spread_techs()
		_family_year()
	_check_events()


## Neue Techniken verbreiten sich ab ihrem historischen Jahr von selbst.
func _spread_techs() -> void:
	for t in data.techs:
		if int(t["year"]) <= state.year and not state.techs.has(t["id"]):
			state.techs.append(t["id"])


## Erwarteter Gewinn pro Woche und Ebene, wenn genug Arbeiter da sind
func expected_profit(region_id: String, building_id: String, stage_i: int) -> float:
	var def: Dictionary = data.buildings[building_id]
	var r: Dictionary = state.regions[region_id]
	var stage: Dictionary = def["stages"][stage_i]
	var mult := 1.0
	if def.has("fertility"):
		mult *= float(r["fertility"].get(def["fertility"], 5)) / 5.0
	if def.has("deposit"):
		mult *= minf(1.0, float(r["deposits"].get(def["deposit"], 0)) / 5.0)
	var bonus := float(r.get("bonus", {}).get(building_id, 1.0))
	var value := 0.0
	for g in stage["outputs"]:
		if data.is_local(g):
			continue
		value += float(stage["outputs"][g]) * mult * bonus * state.prices[g]
	for g in stage["inputs"]:
		if data.is_local(g):
			continue
		value -= float(stage["inputs"][g]) * mult * state.prices[g]
	return value - float(stage["workers"]) * mult * wage()


## Löhne folgen dem Preisniveau (Warenkorb), damit Deflation nicht alle Betriebe ruiniert
func wage() -> float:
	return WAGE * state.price_index * law_factor("wage")


func _invest() -> void:
	var investors: Array = state.company_ids.duplicate()
	investors.append("others")
	state.private_capital = minf(state.private_capital, CAPITAL_CAP)
	var built_goods := {}  # pro Monat höchstens ein neuer Betrieb je Gut, damit nicht alle gleichzeitig bauen
	for inv in investors:
		if inv != "others" and int(state.companies[inv].get("founded", 0)) > state.year:
			continue
		if inv != "others" and not state.companies[inv].get("started", true):
			_found_company(inv)
		var cash: float = state.private_capital if inv == "others" else state.companies[inv]["cash"]
		# Firmen dürfen Kredit aufnehmen (Banken wie Schaaffhausen, ab 1848 Aktienbanken)
		var credit := 0.0
		if inv != "others":
			credit = maxf(0.0, COMPANY_LOAN_BASE * law_factor("loan_factor") + company_assets(inv) * LOAN_COLLATERAL - float(state.companies[inv].get("debt", 0.0)))
		cash += credit
		var min_roi := MIN_ROI / maxf(0.1, effect_factor("invest") * law_factor("invest"))
		var focus: Array = [] if inv == "others" else state.companies[inv]["focus"]
		# a) Verlustbetriebe schließen eine Ebene, gute werden modernisiert
		for rid in state.region_ids:
			var list: Array = state.regions[rid]["buildings"]
			for i in range(list.size() - 1, -1, -1):
				var lb: Dictionary = list[i]
				if lb["owner"] == inv and expected_profit(rid, lb["type"], lb["stage"]) < -0.1 * build_cost(lb["type"]) / COST_WEEKS:
					lb["level"] -= 1
					if lb["level"] <= 0:
						list.remove_at(i)
		for rid in state.region_ids:
			for b in state.regions[rid]["buildings"]:
				if b["owner"] != inv:
					continue
				var nxt: int = b["stage"] + 1
				if nxt > _best_stage(b["type"]):
					continue
				var gain: float = (expected_profit(rid, b["type"], nxt) - expected_profit(rid, b["type"], b["stage"])) * b["level"]
				var cost: float = upgrade_cost(b)
				if gain * 52.0 >= cost * min_roi and cash >= cost:
					cash -= cost
					b["stage"] = nxt
		# b) beste Neubauten: höchste Rendite, nur wo Arbeiter und Platz da sind
		for _n in MAX_BUILDS:
			var best_roi := min_roi
			var best_r := ""
			var best_b := ""
			for rid in state.region_ids:
				var r: Dictionary = state.regions[rid]
				if float(r.get("labor", 1.0)) < 0.97 or float(r.get("food_fill", 1.0)) < 0.8:
					continue
				for bid in data.buildings:
					var def: Dictionary = data.buildings[bid]
					if not focus.is_empty() and not focus.has(def["category"]):
						continue
					if def.has("deposit") and float(r["deposits"].get(def["deposit"], 0)) <= 0.0:
						continue
					if def.get("requires", "") == "river" and not r["river"]:
						continue
					# Hütten und Stahlwerke bauen Investoren nur bei Kohle oder Erz
					if def.get("site_only", false) and not _has_preferred(rid, bid):
						continue
					if not _has_room(rid, bid) or not tech_ready(bid):
						continue
					var main: String = _main_output(bid)
					if main == "" or built_goods.has(rid + main):
						continue
					if state.prices[main] < data.base_price(main) * state.price_index * MIN_PRICE_TO_BUILD:
						continue
					var roi: float = expected_profit(rid, bid, _best_stage(bid)) * 52.0 / build_cost(bid)
					# Gewerbe ohne Boden oder Lagerstätte geht dorthin, wo viele Arbeit suchen
					if not def.has("fertility") and not def.has("deposit"):
						roi *= 2.0 - minf(1.0, float(r.get("employment", 1.0)))
					roi *= _site_factor(rid, bid)
					if inv != "others" and state.companies[inv]["region"] == rid:
						roi *= HOME_BONUS
					# Spezialität der Firma (Krupp: Gussstahl, Bayer: Farben)
					if inv != "others" and state.companies[inv].get("favours", []).has(bid):
						roi *= FAVOUR_BONUS
					if roi > best_roi and cash >= build_cost(bid):
						best_roi = roi
						best_r = rid
						best_b = bid
			if best_b == "":
				break
			cash -= build_cost(best_b)
			_add_level(best_r, best_b, inv)
			built_goods[best_r + _main_output(best_b)] = true
			state.regions[best_r]["labor"] = 0.0  # erst wieder bauen, wenn Arbeiter da sind
		if inv == "others":
			state.private_capital = cash
		else:
			var c: Dictionary = state.companies[inv]
			if cash < credit:
				c["debt"] = float(c.get("debt", 0.0)) + credit - cash
				c["cash"] = 0.0
			else:
				c["cash"] = cash - credit


## Menschen ziehen dorthin, wo es im Verhältnis zur Bevölkerung viel Arbeit gibt.
func _migrate() -> void:
	var total := state.total_population()
	var weights := {}
	var wsum := 0.0
	var emp_avg := 0.0
	for rid in state.region_ids:
		var r: Dictionary = state.regions[rid]
		var emp: float = float(r.get("jobs", 0.0)) / maxf(1.0, r["pop"] * WORKFORCE_SHARE)
		r["employment"] = emp
		emp_avg += emp * r["pop"] / total
		# Zuwanderer vom Land suchen Arbeit in Gewerbe und Handel, nicht auf dem Hof
		var pull: float = (float(r.get("jobs", 0.0)) - FARM_PULL_CUT * float(r.get("farm_jobs", 0.0))) / maxf(1.0, r["pop"] * WORKFORCE_SHARE)
		var w: float = sqrt(r["pop"]) * pow(maxf(0.0, pull), 3.0) * (1.0 if float(r.get("basic", 1.0)) >= 0.85 else 0.2)
		weights[rid] = w
		wsum += w
	if wsum <= 0.0:
		return
	var inflow := total * RURAL_INFLOW
	var moved := 0.0
	for rid in state.region_ids:
		var r: Dictionary = state.regions[rid]
		if r["employment"] < emp_avg * 0.95:
			# je weniger Arbeit im Vergleich zum Durchschnitt, desto mehr ziehen weg
			var gap: float = clampf((emp_avg - r["employment"]) / emp_avg / 0.2, 0.0, 1.5)
			var m: float = r["pop"] * MOVE_RATE * gap
			r["pop"] -= m
			moved += m
	for rid in state.region_ids:
		var r: Dictionary = state.regions[rid]
		var add: float = (inflow + moved) * weights[rid] / wsum
		r["pop"] += add
		_order_materials(HOUSING_MATERIALS, add)


## Liegt eine der bevorzugten Lagerstätten (Text oder Liste) in der Region?
func _has_preferred(rid: String, bid: String) -> bool:
	var pref = data.buildings[bid].get("prefers", [])
	var list: Array = pref if pref is Array else [pref]
	for d in list:
		if float(state.regions[rid]["deposits"].get(d, 0)) > 0.0:
			return true
	return false


## Standortvorteil: Rohstoffnähe (prefers) und Ballung (gleiche Betriebe ziehen Fachkräfte und Zulieferer an).
func _site_factor(rid: String, bid: String) -> float:
	var r: Dictionary = state.regions[rid]
	var def: Dictionary = data.buildings[bid]
	var f := 1.0
	if def.has("prefers"):
		f *= 1.3 if _has_preferred(rid, bid) else 0.6
	var same := 0
	for b in r["buildings"]:
		if b["type"] == bid:
			same += b["level"]
	f *= 1.0 + minf(CLUSTER_MAX, CLUSTER_PER_LEVEL * same)
	return f


func _main_output(building_id: String) -> String:
	for g in data.buildings[building_id]["stages"][0]["outputs"]:
		if not data.is_local(g):
			return g
	return ""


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
	# Die Stadt baut selbst Brunnen und später Wasserwerke nach
	if r["water_fill"] < 0.95:
		_add_level(rid, "well", "city")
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
	rate += (effect_sum("growth") + float(r.get("growth_bonus", 0.0)) + minf(0.004, float(r.get("road_m", 0.0)) * 0.000008) + law_sum("growth")) / 52.0
	var before: float = r["pop"]
	r["pop"] = maxf(100.0, r["pop"] * (1.0 + rate))
	r["basic"] = basic
	if r["pop"] > before:
		_order_materials(HOUSING_MATERIALS, r["pop"] - before)


func _stage(b: Dictionary) -> Dictionary:
	return data.buildings[b["type"]]["stages"][b["stage"]]


func _zero_goods() -> Dictionary:
	var d := {}
	for g in data.good_ids:
		d[g] = 0.0
	return d
