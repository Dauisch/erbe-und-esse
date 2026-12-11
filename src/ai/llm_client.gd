extends Node
## Verbindung zu einem lokalen Sprachmodell (Ollama oder anderes, OpenAI-kompatibel).
## Einstellungen liegen in user://ki.cfg.

signal event_ready(ev: Dictionary)
signal failed(reason: String)

const AiEvents := preload("res://src/ai/ai_events.gd")
const CFG := "user://ki.cfg"

var url := "http://localhost:11434/v1"
var model := "qwen3.8:27b"
## Automatisch etwa alle `every_weeks` Wochen ein KI-Ereignis
var auto := false
var every_weeks := 26
var busy := false
var _http: HTTPRequest
var _body: Dictionary = {}
var _retried := false


func _ready() -> void:
	load_settings()
	_http = HTTPRequest.new()
	_http.timeout = 300.0
	add_child(_http)
	_http.request_completed.connect(_on_done)


func load_settings() -> void:
	var c := ConfigFile.new()
	if c.load(CFG) == OK:
		url = String(c.get_value("ki", "url", url))
		model = String(c.get_value("ki", "model", model))
		auto = bool(c.get_value("ki", "auto", auto))
		every_weeks = int(c.get_value("ki", "every_weeks", every_weeks))


func save_settings() -> void:
	var c := ConfigFile.new()
	c.set_value("ki", "url", url)
	c.set_value("ki", "model", model)
	c.set_value("ki", "auto", auto)
	c.set_value("ki", "every_weeks", every_weeks)
	c.save(CFG)


func request_event(sim) -> bool:
	if busy:
		return false
	var body := {
		"model": model,
		"messages": AiEvents.messages(sim),
		"temperature": 0.8,
		"stream": false,
		"response_format": {"type": "json_object"},
		"reasoning_effort": "none",
	}
	_body = body
	_retried = false
	return _send()


func _send() -> bool:
	var err := _http.request(url.trim_suffix("/") + "/chat/completions", ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(_body))
	if err != OK:
		failed.emit("Keine Verbindung (%d)" % err)
		return false
	busy = true
	return true


func _on_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	busy = false
	if result != HTTPRequest.RESULT_SUCCESS:
		failed.emit("Keine Antwort von %s. Läuft Ollama? (Fehler %d)" % [url, result])
		return
	if code == 400 and not _retried:
		# ältere Ollama-Versionen kennen nicht alle Felder: einfacher nochmal
		_retried = true
		_body.erase("reasoning_effort")
		_body.erase("response_format")
		_send()
		busy = true
		return
	if code != 200:
		failed.emit("Ollama meldet Fehler %d: %s" % [code, body.get_string_from_utf8().left(200)])
		return
	var d = JSON.parse_string(body.get_string_from_utf8())
	var content := ""
	if typeof(d) == TYPE_DICTIONARY and d.has("choices") and not d["choices"].is_empty():
		content = String(d["choices"][0].get("message", {}).get("content", ""))
	handle_content(content)


## Auch für Tests: Text des Modells verarbeiten
func handle_content(content: String) -> void:
	var ev: Dictionary = AiEvents.parse(content, Game.sim.data.goods if Game.sim else {})
	if ev.is_empty():
		failed.emit("Antwort war kein brauchbares Ereignis: " + content.left(160))
		return
	event_ready.emit(ev)
