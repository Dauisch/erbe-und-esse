extends Node
## Globaler Zugang zum laufenden Spiel. Steuert die Zeit (pausierbare Echtzeit).
## Die Grafik liest nur aus Game.sim.state und schickt Aktionen über Game.command().

signal week_passed
signal speed_changed(speed: int)

const Simulation := preload("res://src/sim/simulation.gd")
const SaveSystem := preload("res://src/sim/save_system.gd")
const START_1836 := "res://data/start/1836.json"
## Sekunden echter Zeit pro Spielwoche je Tempostufe (0 = Pause).
## Stufe 2: 1 Spieljahr ≈ 4 Minuten.
const SECONDS_PER_WEEK := [0.0, 9.0, 4.6, 1.5, 0.3]

var sim: RefCounted
## Region, deren Stadtansicht geöffnet wird
var city_region := "koeln"
var speed: int = 0
## Startbildschirm schon gesehen, Bilanz schon gezeigt
var started := false
var summary_shown := false
const END_YEAR := 1880
var _acc: float = 0.0


func _ready() -> void:
	TranslationServer.set_locale("de")  # Standard Deutsch, umschaltbar in der Oberfläche
	new_game()


func new_game() -> void:
	sim = Simulation.new_game(START_1836)
	if sim == null:
		push_error("Spiel konnte nicht gestartet werden")
	set_speed(0)


func set_speed(s: int) -> void:
	speed = clampi(s, 0, SECONDS_PER_WEEK.size() - 1)
	_acc = 0.0
	speed_changed.emit(speed)


func command(cmd: Dictionary) -> bool:
	return sim.apply_command(cmd)


const MANUAL := "spielstand"


func has_save(slot: String = "autosave") -> bool:
	return FileAccess.file_exists("%s/%s.json" % [SaveSystem.SAVE_DIR, slot])


## Neuester Spielstand: eigener (Speichern-Knopf) oder automatischer (Jahreswechsel)
func newest_save() -> String:
	var best := ""
	var t := -1
	for slot in [MANUAL, "autosave"]:
		if has_save(slot):
			var m := FileAccess.get_modified_time("%s/%s.json" % [SaveSystem.SAVE_DIR, slot])
			if int(m) > t:
				t = int(m)
				best = slot
	return best


func save_game(slot: String = "autosave") -> bool:
	return SaveSystem.save(sim.state, slot)


func load_game(slot: String = "autosave") -> bool:
	var ok := SaveSystem.load_into(sim.state, slot)
	if ok:
		week_passed.emit()
	return ok


func _process(delta: float) -> void:
	if sim == null or speed == 0:
		return
	_acc += delta
	var step: float = SECONDS_PER_WEEK[speed]
	while _acc >= step:
		_acc -= step
		var y: int = sim.state.year
		sim.tick()
		# jedes neue Jahr automatisch speichern (iPad-Apps werden oft einfach geschlossen)
		if sim.state.year != y:
			save_game()
		week_passed.emit()
