extends RefCounted
## Der komplette Spielzustand als reine Daten.
## Alles, was gespeichert oder später im Mehrspieler synchronisiert werden muss, steht hier.

const WEEKS_PER_YEAR := 52

var year: int = 1836
var week: int = 1
var treasury: float = 0.0
## Kredite der Familie (Zins siehe Simulation.INTEREST)
var debt: float = 0.0
var techs: Array = []
## region_id -> {pop, river, fertility{}, deposits{}, buildings[{type, stage, level, owner}], water_fill, food_fill}
var regions: Dictionary = {}
var region_ids: Array = []
var prices: Dictionary = {}
var supply: Dictionary = {}
var demand: Dictionary = {}
## Firmen als KI-Investoren: id -> {name, region, cash, focus[]}
var companies: Dictionary = {}
var company_ids: Array = []
## Kapital der vielen kleinen Besitzer (Handwerk, Bauern), das sie wieder anlegen
var private_capital: float = 0.0
var imports: Dictionary = {}
## Preisniveau des Warenkorbs (1,0 = Grundpreise), bestimmt die Löhne
var price_index: float = 1.0
## offene Baustellen: Gut -> noch benötigte Menge
var construction: Dictionary = {}
var exports: Dictionary = {}
## Ansehen der Familie (Spenden, Ereignisse); später für Aufstieg und Heirat
var prestige: float = 0.0
## Ereignisse: erledigt, aktive Wirkungen, offene Entscheidungen, Nachrichten
var events_done: Array = []
var effects: Array = []
var pending: Array = []
## Von der KI geschriebene Ereignisse: id -> Ereignis (wie in history_1836.json)
var ai_events: Dictionary = {}
var news: Array = []
## Familie des Spielers (siehe dynasty.gd) und Familiennachrichten
var family: Dictionary = {}
var family_news: Array = []
## Wahrzeichen und Stiftungen: [{id, region, weeks_left, done}]
var landmarks: Array = []
## Gesetze: law_id -> option_id
var laws: Dictionary = {}


func setup_from_start(data, start: Dictionary, map: Dictionary) -> void:
	year = int(start["year"])
	week = 1
	treasury = float(start.get("treasury", 0))
	family = start.get("family", {}).duplicate(true)
	for law in data.laws:
		laws[law["id"]] = law["start"]
	techs = start.get("techs", []).duplicate()
	for r in map["regions"]:
		var id: String = r["id"]
		region_ids.append(id)
		regions[id] = {
			"pop": float(r["pop"]),
			"pos": r.get("pos", [0.5, 0.5]),
			"river": bool(r.get("river", false)),
			"fertility": r.get("fertility", {}).duplicate(),
			"deposits": r.get("deposits", {}).duplicate(),
			"bonus": r.get("bonus", {}).duplicate(),
			"hub": float(r.get("hub", 0.0)),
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
	for c in start.get("companies", []):
		company_ids.append(c["id"])
		companies[c["id"]] = {"name": c["name"], "region": c["region"], "cash": float(c["cash"]), "focus": c["focus"].duplicate(), "favours": c.get("favours", []).duplicate(), "debt": 0.0, "founded": int(c.get("founded", 0)), "founding": c.get("founding", []).duplicate(), "started": not c.has("founding")}
		for own in c.get("owns", []):
			var found := false
			for b in regions[own[0]]["buildings"]:
				if b["type"] == own[1] and b["owner"] == "others":
					if b["level"] > 1:
						b["level"] -= 1
						regions[own[0]]["buildings"].append({"type": own[1], "stage": b["stage"], "level": 1, "owner": c["id"]})
					else:
						b["owner"] = c["id"]
					found = true
					break
			if not found:
				regions[own[0]]["buildings"].append({"type": own[1], "stage": 0, "level": 1, "owner": c["id"]})
	for g in data.good_ids:
		prices[g] = data.base_price(g)
		imports[g] = 0.0
		exports[g] = 0.0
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
		"version": 2,
		"year": year, "week": week, "treasury": treasury, "debt": debt, "prestige": prestige, "events_done": events_done, "effects": effects, "pending": pending, "ai_events": ai_events, "news": news, "family": family, "family_news": family_news, "landmarks": landmarks, "laws": laws, "techs": techs,
		"companies": companies, "company_ids": company_ids, "private_capital": private_capital, "price_index": price_index, "construction": construction,
		"regions": regions, "region_ids": region_ids,
		"prices": prices, "supply": supply, "demand": demand,
	}


func from_dict(d: Dictionary) -> void:
	year = int(d["year"])
	week = int(d["week"])
	treasury = float(d["treasury"])
	debt = float(d.get("debt", 0.0))
	prestige = float(d.get("prestige", 0.0))
	events_done = d.get("events_done", [])
	effects = d.get("effects", [])
	pending = d.get("pending", [])
	ai_events = d.get("ai_events", {})
	news = d.get("news", [])
	family = d.get("family", {})
	family_news = d.get("family_news", [])
	landmarks = d.get("landmarks", [])
	laws = d.get("laws", {})
	techs = d["techs"]
	regions = d["regions"]
	region_ids = d["region_ids"]
	prices = d["prices"]
	supply = d["supply"]
	demand = d["demand"]
	companies = d.get("companies", {})
	company_ids = d.get("company_ids", [])
	private_capital = float(d.get("private_capital", 0.0))
	price_index = float(d.get("price_index", 1.0))
	construction = d.get("construction", {})
	# JSON macht aus ganzen Zahlen floats: zurückwandeln
	for id in region_ids:
		for b in regions[id]["buildings"]:
			b["stage"] = int(b["stage"])
			b["level"] = int(b["level"])
