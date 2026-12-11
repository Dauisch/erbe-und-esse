extends SceneTree
## Tests für KI-Ereignisse ohne echtes Modell. Start: godot --headless --path . --script res://tests/ai_tests.gd

const Simulation := preload("res://src/sim/simulation.gd")
const AiEvents := preload("res://src/ai/ai_events.gd")
const START := "res://data/start/1836.json"

const GOOD := """<think>Ich überlege kurz.</think>
Hier ist das Ereignis:
{"title": "Brand in der Weberei", "text": "In einer Elberfelder Weberei bricht Feuer aus. Die Arbeiter bitten um Hilfe.",
 "choices": [
  {"label": "500 Taler spenden", "effects": [{"kind": "treasury", "value": -500}, {"kind": "prestige", "value": 99}]},
  {"label": "Nichts tun", "effects": [{"kind": "prestige", "value": -2}, {"kind": "demand", "good": "cloth", "value": 0.2, "weeks": 9999}, {"kind": "demand", "good": "gold", "value": 1}, {"kind": "hack", "value": 1}]}
 ]}"""


func _init() -> void:
	var fails := []
	var sim = Simulation.new_game(START)
	var msgs: Array = AiEvents.messages(sim)
	if msgs.size() != 2 or not String(msgs[1]["content"]).contains("1836"):
		fails.append("Anfrage ohne Spielstand")
	var ev: Dictionary = AiEvents.parse(GOOD, sim.data.goods)
	if ev.is_empty():
		fails.append("gültige Antwort nicht erkannt")
	else:
		var c0: Array = ev["choices"][0]["effects"]
		var c1: Array = ev["choices"][1]["effects"]
		if c0.size() != 2 or float(c0[1]["value"]) != 6.0:
			fails.append("Ansehen nicht begrenzt: %s" % [c0])
		if c1.size() != 2 or int(c1[1]["weeks"]) != 260:
			fails.append("falsche Wirkungen nicht entfernt: %s" % [c1])
	for bad in ["", "kein json", "{\"title\": \"x\"}", "{\"title\":\"a\",\"text\":\"b\",\"choices\":[{\"label\":\"nur eine\"}]}"]:
		if not AiEvents.parse(bad, sim.data.goods).is_empty():
			fails.append("Unsinn angenommen: " + bad)
	# ins Spiel: Nachricht, Entscheidung, Wirkung, Speichern
	var money: float = sim.state.treasury
	if not sim.apply_command({"type": "ai_event", "event": ev}):
		fails.append("KI-Ereignis nicht angenommen")
	var id: String = sim.state.pending[-1]["id"]
	if sim.event(id).is_empty() or sim.state.news[-1]["id"] != id:
		fails.append("KI-Ereignis fehlt in Nachrichten")
	var d: Dictionary = sim.state.to_dict()
	var copy = Simulation.new_game(START)
	copy.state.from_dict(JSON.parse_string(JSON.stringify(d)))
	if copy.event(id).is_empty():
		fails.append("KI-Ereignis nicht gespeichert")
	sim.apply_command({"type": "event_choice", "id": id, "choice": 0})
	if not is_equal_approx(sim.state.treasury, money - 500.0) or not sim.state.pending.filter(func(p): return p["id"] == id).is_empty():
		fails.append("Wahl wirkt nicht")
	for i in 20:
		sim.tick()
	if fails.is_empty():
		print("KI-TESTS BESTANDEN")
	for f in fails:
		printerr("FEHLER: ", f)
	quit(0 if fails.is_empty() else 1)
