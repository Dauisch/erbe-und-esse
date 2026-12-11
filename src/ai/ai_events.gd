extends RefCounted
## KI-Ereignisse: Anfrage an ein lokales Sprachmodell bauen und die Antwort prüfen.
## Die KI darf nur erlaubte Wirkungen in festen Grenzen vorschlagen.

## Erlaubte Wirkungen: kind -> [min, max]
const LIMITS := {
	"treasury": [-20000.0, 20000.0],
	"prestige": [-6.0, 6.0],
	"demand": [-0.3, 0.5],
	"harvest": [0.6, 1.3],
	"export": [0.6, 1.4],
	"invest": [0.5, 1.5],
	"growth": [-0.01, 0.01],
}
const TIMED := ["demand", "harvest", "export", "invest", "growth"]


static func messages(sim) -> Array:
	var s = sim.state
	var regions := []
	for rid in s.region_ids:
		regions.append("%s: %d Einwohner" % [rid, int(s.regions[rid]["pop"])])
	var prices := []
	for g in ["grain", "bread", "coal", "iron", "steel", "cloth", "machines"]:
		if s.prices.has(g):
			prices.append("%s %.1f" % [g, float(s.prices[g])])
	var recent := []
	for n in s.news.slice(maxi(0, s.news.size() - 6)):
		var ev: Dictionary = sim.event(n["id"])
		if not ev.is_empty():
			recent.append(String(ev["title"].get("de", "")))
	var goods := []
	for g in sim.data.goods:
		goods.append(g)
	var system := """Du schreibst Ereignisse für ein historisches Wirtschaftsspiel im Rheinland und Ruhrgebiet (Preußen).
Das Ereignis muss zum Jahr passen und historisch glaubwürdig sein. Keine echten Privatpersonen als Hauptfiguren, erfundene Namen sind ok.
Antworte NUR mit einem JSON-Objekt, ohne weiteren Text:
{"title": "kurzer Titel", "text": "2 bis 4 einfache Sätze", "choices": [{"label": "Wahl 1", "effects": [...]}, {"label": "Wahl 2", "effects": [...]}]}
2 oder 3 Wahlmöglichkeiten. Jede Wahl hat eine Liste von Wirkungen. Erlaubte Wirkungen:
{"kind":"treasury","value":Zahl}  Geld der Familie in Taler, -20000 bis 20000
{"kind":"prestige","value":Zahl}  Ansehen, -6 bis 6
{"kind":"demand","good":"WARE","value":Zahl,"weeks":Zahl}  Zusatznachfrage, -0.3 bis 0.5
{"kind":"harvest","value":Faktor,"weeks":Zahl}  Ernte, 0.6 bis 1.3
{"kind":"export","good":"WARE","value":Faktor,"weeks":Zahl}  Ausfuhr, 0.6 bis 1.4
{"kind":"invest","value":Faktor,"weeks":Zahl}  Investitionslust, 0.5 bis 1.5
{"kind":"growth","value":Zahl,"weeks":Zahl}  Bevölkerungswachstum pro Jahr, -0.01 bis 0.01
weeks: 4 bis 260. Erlaubte Waren: %s.
Mindestens eine Wahl soll etwas kosten oder ein Risiko haben.""" % ", ".join(goods)
	var user := """Jahr %d, Woche %d. Familie %s, Sitz %s.
Geld %d Taler, Schulden %d, Ansehen %.0f.
Orte: %s.
Preise: %s.
Letzte Ereignisse: %s.
Schreib ein neues, anderes Ereignis auf Deutsch.""" % [s.year, s.week, s.family.get("name", "?"), s.family.get("seat", "?"), int(s.treasury), int(s.debt), s.prestige, "; ".join(regions), ", ".join(prices), "; ".join(recent) if not recent.is_empty() else "keine"]
	return [{"role": "system", "content": system}, {"role": "user", "content": user}]


## Antwort des Modells (Text) -> geprüftes Ereignis im Spielformat, oder {} wenn unbrauchbar
static func parse(content: String, goods: Dictionary) -> Dictionary:
	var txt := content
	# Qwen3 denkt manchmal laut: <think>...</think> entfernen
	var think_end := txt.find("</think>")
	if think_end >= 0:
		txt = txt.substr(think_end + 8)
	var a := txt.find("{")
	var b := txt.rfind("}")
	if a < 0 or b <= a:
		return {}
	var raw = JSON.parse_string(txt.substr(a, b - a + 1))
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var title := String(raw.get("title", "")).strip_edges().left(80)
	var text := String(raw.get("text", "")).strip_edges().left(600)
	if title == "" or text == "" or typeof(raw.get("choices")) != TYPE_ARRAY:
		return {}
	var choices := []
	for c in raw["choices"]:
		if typeof(c) != TYPE_DICTIONARY:
			continue
		var label := String(c.get("label", "")).strip_edges().left(90)
		if label == "":
			continue
		choices.append({"label": {"de": label, "en": label}, "effects": clean_effects(c.get("effects", []), goods)})
		if choices.size() == 3:
			break
	if choices.size() < 2:
		return {}
	return {"title": {"de": title, "en": title}, "text": {"de": text, "en": text}, "choices": choices, "ai": true}


static func clean_effects(list, goods: Dictionary) -> Array:
	var out := []
	if typeof(list) != TYPE_ARRAY:
		return out
	for e in list:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var kind := String(e.get("kind", ""))
		if not LIMITS.has(kind):
			continue
		var v = e.get("value", 0)
		if typeof(v) != TYPE_FLOAT and typeof(v) != TYPE_INT:
			continue
		var lim: Array = LIMITS[kind]
		var c := {"kind": kind, "value": clampf(float(v), lim[0], lim[1])}
		if kind == "demand" or (kind == "export" and e.has("good")):
			var g := String(e.get("good", ""))
			if not goods.has(g):
				continue
			c["good"] = g
		if TIMED.has(kind):
			c["weeks"] = clampi(int(e.get("weeks", 26)), 4, 260)
		out.append(c)
		if out.size() == 4:
			break
	return out
