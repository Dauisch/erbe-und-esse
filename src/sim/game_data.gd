extends RefCounted
## Lädt alle Spieldaten (Güter, Betriebe, Bedarf, Karte, Startzustand) aus JSON.
## Reine Daten, keine Grafik. Neue Inhalte = neue Einträge in data/, kein neuer Code.

const GOODS_PATH := "res://data/core/goods.json"
const BUILDINGS_PATH := "res://data/core/buildings.json"
const NEEDS_PATH := "res://data/core/needs.json"
const TECHS_PATH := "res://data/core/techs.json"

var goods: Dictionary = {}        # id -> {category, base_price, local}
var good_ids: Array[String] = []  # feste Reihenfolge (wichtig für Determinismus)
var buildings: Dictionary = {}    # id -> {category, stages[], fertility?, deposit?, requires?}
var basket: Array = []            # [{good, tier, amount}]
var techs: Array = []             # [{id, year, unlocks[]}] nach Jahr sortiert
var errors: Array[String] = []
var events: Array = []
var landmarks: Dictionary = {}
var laws: Array = []               # Gesetze mit Optionen (data/core/laws.json)
var groups: Array = []     # id -> Definition aus data/core/landmarks.json            # historische Ereignisse [{id, year, week, title{}, text{}, effects[], choices[]}]


static func read_json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Datei fehlt: %s" % path)
		return null
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed == null:
		push_error("JSON-Fehler in %s" % path)
	return parsed


func load_core() -> bool:
	var g: Variant = read_json(GOODS_PATH)
	var b: Variant = read_json(BUILDINGS_PATH)
	var n: Variant = read_json(NEEDS_PATH)
	if g == null or b == null or n == null:
		errors.append("Kerndaten konnten nicht geladen werden")
		return false
	for item in g["goods"]:
		goods[item["id"]] = item
		good_ids.append(item["id"])
	for item in b["buildings"]:
		buildings[item["id"]] = item
	basket = n["basket"]
	var lm: Variant = read_json("res://data/core/landmarks.json")
	if lm is Dictionary:
		for x in lm["landmarks"]:
			landmarks[x["id"]] = x
	var lw: Variant = read_json("res://data/core/laws.json")
	if lw is Dictionary:
		laws = lw["laws"]
		groups = lw["groups"]
	var t: Variant = read_json(TECHS_PATH)
	if t != null:
		techs = t["techs"]
	_validate()
	return errors.is_empty()


func _validate() -> void:
	for bid in buildings:
		for stage in buildings[bid]["stages"]:
			for key in ["inputs", "outputs"]:
				for good in stage[key]:
					if not goods.has(good):
						errors.append("%s/%s nutzt unbekanntes Gut '%s'" % [bid, stage["id"], good])
	for need in basket:
		if not goods.has(need["good"]):
			errors.append("Bedarf nutzt unbekanntes Gut '%s'" % need["good"])
	for e in errors:
		push_error(e)


func base_price(good: String) -> float:
	return float(goods[good]["base_price"])


func is_local(good: String) -> bool:
	return bool(goods[good].get("local", false))


## Betriebs-ids in Dateireihenfolge (Dictionary behält die Einfügereihenfolge)
func building_ids() -> Array:
	return buildings.keys()


func load_events(path: String) -> void:
	var e: Variant = read_json(path)
	if e is Dictionary:
		events = e.get("events", [])
	else:
		errors.append("Ereignisse fehlen: " + path)


func event(id: String) -> Dictionary:
	for e in events:
		if e["id"] == id:
			return e
	return {}
