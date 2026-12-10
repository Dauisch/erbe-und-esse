extends Control
## Kleine Atlas-Karte der Regionen: Kreise nach Einwohnern, Farbe nach Beschäftigung.
## Antippen wählt eine Region. Rhein, Ruhr und Wupper als Linien.

signal region_selected(rid: String)

const INK := Color("2b2118")
const RED := Color("8c2d1f")
const WATER := Color("5d8aa8")
## Flussläufe in Kartenkoordinaten (0..1)
const RHINE := [Vector2(0.52, 1.0), Vector2(0.48, 0.92), Vector2(0.42, 0.78), Vector2(0.4, 0.66), Vector2(0.38, 0.58), Vector2(0.33, 0.42), Vector2(0.3, 0.3), Vector2(0.24, 0.12), Vector2(0.2, 0.0)]
const RUHR := [Vector2(0.33, 0.42), Vector2(0.45, 0.47), Vector2(0.55, 0.46), Vector2(0.68, 0.45), Vector2(0.8, 0.48), Vector2(0.92, 0.5)]
const WUPPER := [Vector2(0.4, 0.68), Vector2(0.5, 0.64), Vector2(0.58, 0.6), Vector2(0.64, 0.62)]

var selected := ""


func _ready() -> void:
	custom_minimum_size = Vector2(210, 280)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _pos(p: Vector2) -> Vector2:
	var pad := 14.0
	return Vector2(pad + p.x * (size.x - 2 * pad), pad + p.y * (size.y - 2 * pad))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("e9dcbc"))
	draw_rect(Rect2(Vector2.ZERO, size), Color("b8a684"), false, 2.0)
	for river in [[RHINE, 4.0], [RUHR, 2.0], [WUPPER, 1.5]]:
		var pts := PackedVector2Array()
		for p in river[0]:
			pts.append(_pos(p))
		draw_polyline(pts, WATER, river[1], true)
	var s = Game.sim.state
	var font := get_theme_default_font()
	var taken: Array[Rect2] = []
	for rid in s.region_ids:
		var r0: Dictionary = s.regions[rid]
		var c0 := _pos(_rpos(r0))
		var rr := clampf(sqrt(r0["pop"]) / 28.0, 4.0, 16.0)
		taken.append(Rect2(c0 - Vector2(rr, rr), Vector2(rr, rr) * 2))
	for rid in s.region_ids:
		var r: Dictionary = s.regions[rid]
		var p := _pos(_rpos(r))
		var rad := clampf(sqrt(r["pop"]) / 28.0, 4.0, 16.0)
		var emp := float(r.get("employment", 1.0))
		var col := Color("3d6b35").lerp(RED, clampf((1.0 - emp) * 4.0, 0.0, 1.0))
		draw_circle(p, rad, col)
		if rid == selected:
			draw_arc(p, rad + 3, 0, TAU, 24, INK, 2.0)
		var name := tr("REGION_" + rid.to_upper())
		var ts := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
		## Beschriftung dorthin, wo sie nichts überdeckt: rechts, links, oben, unten
		var tries: Array[Vector2] = [Vector2(rad + 2, -ts.y / 2), Vector2(-rad - 2 - ts.x, -ts.y / 2), Vector2(-ts.x / 2, -rad - 3 - ts.y), Vector2(-ts.x / 2, rad + 3), Vector2(rad, -rad - ts.y), Vector2(rad, rad), Vector2(-rad - ts.x, -rad - ts.y), Vector2(-rad - ts.x, rad)]
		## die Stelle mit der kleinsten Überdeckung
		var at := tries[0]
		var best_cost := INF
		var me: int = s.region_ids.find(rid)
		for t in tries:
			var box := Rect2(p + t, ts)
			var cost := 0.0 if Rect2(Vector2.ZERO, size).encloses(box) else 1000.0
			for oi in taken.size():
				if oi != me and taken[oi].intersects(box):
					cost += taken[oi].intersection(box).get_area()
			if cost < best_cost - 0.5:
				best_cost = cost
				at = t
		taken.append(Rect2(p + at, ts))
		draw_string(font, p + at + Vector2(0, ts.y * 0.75), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, INK)


func _gui_input(e: InputEvent) -> void:
	var pressed: bool = (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed)
	if not pressed:
		return
	var s = Game.sim.state
	var best := ""
	var bd := 30.0
	for rid in s.region_ids:
		var r: Dictionary = s.regions[rid]
		var d: float = _pos(_rpos(r)).distance_to(e.position)
		if d < bd:
			bd = d
			best = rid
	if best != "":
		region_selected.emit(best)


func _rpos(r: Dictionary) -> Vector2:
	var p: Array = r.get("pos", [0.5, 0.5])
	return Vector2(p[0], p[1])
