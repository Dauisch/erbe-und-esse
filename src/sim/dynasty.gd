extends RefCounted
## Die Familie des Spielers: Oberhaupt, Erbe, Kinder, Eigenschaften.
## Deterministisch: Zufall kommt aus einem Hash von Jahr und Person, nicht aus einem Zufallsgenerator.

const TRAITS := ["geschaeftssinn", "sparsam", "ehrgeizig", "gebildet", "robust", "kraenklich"]
const FIRST_M := ["Wilhelm", "Friedrich", "Carl", "August", "Heinrich", "Hermann", "Ernst", "Otto", "Gustav", "Hugo", "Emil", "Paul"]
const FIRST_F := ["Johanna", "Luise", "Wilhelmine", "Auguste", "Helene", "Bertha", "Emma", "Clara", "Mathilde", "Sophie", "Anna", "Elise"]


## Zahl zwischen 0 und 1, fest für Jahr, Person und Zweck
static func roll(year: int, who: String, what: String) -> float:
	return float(absi(hash("%d|%s|%s" % [year, who, what])) % 100000) / 100000.0


static func age(m: Dictionary, year: int) -> int:
	return year - int(m["born"])


static func find(fam: Dictionary, id: String) -> Dictionary:
	for m in fam["members"]:
		if m["id"] == id:
			return m
	return {}


static func head(fam: Dictionary) -> Dictionary:
	return find(fam, fam.get("head", ""))


static func head_has(fam: Dictionary, t: String) -> bool:
	var h := head(fam)
	return not h.is_empty() and h["traits"].has(t)


## Erbe: zuerst die Kinder des Oberhaupts (Söhne vor Töchtern, ältere zuerst),
## dann andere Blutsverwandte, zuletzt der Ehepartner
static func heir(fam: Dictionary) -> Dictionary:
	var h := head(fam)
	var hid: String = h.get("id", "")
	for own_children in [true, false]:
		for want_son in [true, false]:
			var best := {}
			for m in fam["members"]:
				if not m.get("alive", true) or m["id"] == hid or m.get("parent", "") == "":
					continue
				if own_children and m["parent"] != hid:
					continue
				if want_son and m["sex"] != "m":
					continue
				if best.is_empty() or int(m["born"]) < int(best["born"]):
					best = m
			if not best.is_empty():
				return best
	if not h.is_empty() and h.get("spouse", "") != "":
		var sp := find(fam, h["spouse"])
		if sp.get("alive", true):
			return sp
	return {}


static func death_chance(m: Dictionary, year: int) -> float:
	var a := age(m, year)
	var p := 0.008 if a < 40 else (0.02 if a < 55 else (0.045 if a < 65 else (0.09 if a < 75 else 0.18)))
	if m["traits"].has("robust"):
		p *= 0.6
	if m["traits"].has("kraenklich"):
		p *= 2.0
	return p


## Ein Jahr vergeht: Tod, Erbfolge, Heirat, Geburten. Gibt Nachrichten zurück [{key, name, ...}].
static func year_passes(fam: Dictionary, year: int) -> Array:
	var news := []
	var members: Array = fam["members"]
	for m in members.duplicate():
		if not m.get("alive", true):
			continue
		if roll(year, m["id"], "death") < death_chance(m, year):
			m["alive"] = false
			m["died"] = year
			news.append({"key": "death", "name": m["first"], "age": age(m, year)})
			if m["id"] == fam["head"]:
				var h := heir(fam)
				if h.is_empty():
					fam["head"] = ""
					news.append({"key": "extinct", "name": fam["name"]})
				else:
					fam["head"] = h["id"]
					news.append({"key": "succession", "name": h["first"], "age": age(h, year)})
	for m in members.duplicate():
		if not m.get("alive", true):
			continue
		var a := age(m, year)
		# Heirat mit Mitte zwanzig (eingeheiratete Partner bringen eigene Eigenschaften mit)
		if m.get("parent", "") != "" and m.get("spouse", "") == "" and a >= 24 and a <= 35 and roll(year, m["id"], "marry") < 0.35:
			var sp := {"id": "%s_sp" % m["id"], "first": _pick(FIRST_F if m["sex"] == "m" else FIRST_M, year, m["id"]),
				"born": year - a + int(roll(year, m["id"], "spage") * 6) - 2, "sex": "f" if m["sex"] == "m" else "m",
				"traits": [TRAITS[int(roll(year, m["id"], "sptrait") * TRAITS.size())]], "spouse": m["id"], "married_in": true}
			m["spouse"] = sp["id"]
			members.append(sp)
			news.append({"key": "marriage", "name": m["first"], "other": sp["first"]})
		# Kinder: nur Paare, bei denen die Frau unter 42 ist; Kinder der Hauptlinie zählen zur Familie
		if m["sex"] == "f" and m.get("spouse", "") != "" and a >= 18 and a < 42:
			var father := find(fam, m["spouse"])
			var mainline: bool = not father.is_empty() and not father.get("married_in", false)
			if mainline and roll(year, m["id"], "child") < 0.25:
				var sex := "m" if roll(year, m["id"], "sex") < 0.5 else "f"
				var child_traits := []
				for t in father.get("traits", []) + m["traits"]:
					if roll(year, m["id"] + t, "inherit") < 0.35 and not child_traits.has(t):
						child_traits.append(t)
				if child_traits.is_empty():
					child_traits.append(TRAITS[int(roll(year, m["id"], "trait") * TRAITS.size())])
				var c := {"id": "%s_%d" % [m["id"], year], "first": _pick(FIRST_M if sex == "m" else FIRST_F, year, m["id"]),
					"born": year, "sex": sex, "traits": child_traits, "parent": father.get("id", m["id"])}
				members.append(c)
				news.append({"key": "birth", "name": c["first"], "parent": father.get("first", m["first"])})
	return news


static func _pick(list: Array, year: int, who: String) -> String:
	return list[int(roll(year, who, "name") * list.size()) % list.size()]
