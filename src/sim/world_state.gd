extends RefCounted
## Der komplette Spielzustand als reine Daten.
## Alles, was gespeichert oder später im Mehrspieler synchronisiert werden muss, steht hier.

const WEEKS_PER_YEAR := 52

var year: int = 1836
var week: int = 1
var treasury: float = 0.0
var techs: Array = []
## region_id -> {pop, river, fertility{}, deposits{}, buildings[{type, stage, level, owner}], water_fill, food_fill}
var regions: Dictionary = {}
var region_ids: Array = []
var prices: Dictionary = {}
var supply: Dictionary = {}
var demand: Dictionary = {}


func setup_from_start(data, start: Dictionary, map: Dictionary) -> void:
	year = int(start["year"])
	week = 1
	treasury = float(start.get("treasury", 0))
	techs = start.get("techs", []).duplicate()
	for r in map["regions"]:
		var id: String = r["id"]
		region_ids.append(id)
		regions[id] = {
			"pop": float(r["pop"]),
			"river": bool(r.get("river", false)),
			"fertility": r.get("fertility", {}).duplicate(),
			"deposits": r.get("deposits", {}).duplicate(),
			"buildings": [],
			"water_fill": 1.0,
			"food_fill": 1.0,
		}
		for entry in start["buildings"].get(id, []):
			regions[id]["buildings"].append({
				"type": entry[0],
				"stage": int(entry[1]),
				"level": int(entry[2]),
				"owner": entry[3] if entry.size() > 3 else "others",
			})
	for g in data.good_ids:
		prices[g] = data.base_price(g)
		supply[g] = 0.0
		demand[g] = 0.0


func total_population() -> float:
	var sum := 0.0
	for id in region_ids:
		sum += regions[id]["pop"]
	return sum


func date_text() -> String:
	return "%d, %s %d" % [year, tr("UI_WEEK"), week]


func to_dict() -> Dictionary:
	return {
		"version": 1,
		"year": year, "week": week, "treasury": treasury, "techs": techs,
		"regions": regions, "region_ids": region_ids,
		"prices": prices, "supply": supply, "demand": demand,
	}


func from_dict(d: Dictionary) -> void:
	year = int(d["year"])
	week = int(d["week"])
	treasury = float(d["treasury"])
	techs = d["techs"]
	regions = d["regions"]
	region_ids = d["region_ids"]
	prices = d["prices"]
	supply = d["supply"]
	demand = d["demand"]
	# JSON macht aus ganzen Zahlen floats: zurückwandeln
	for id in region_ids:
		for b in regions[id]["buildings"]:
			b["stage"] = int(b["stage"])
			b["level"] = int(b["level"])
