extends SceneTree
## Tests für den Stadtgenerator. Start: godot --headless --path . --script res://tests/city_tests.gd

const CityLayout := preload("res://src/city/city_layout.gd")


func _init() -> void:
	var fails := []
	for c in [[1836, 1000, {}], [1836, 3000, {"river": "small", "mine": true, "factories": 2}], [1836, 8000, {}], [1880, 9000, {"river": "small", "factories": 4, "mine": true, "landmarks": ["familiensitz", "krankenhaus", "volksschule"]}], [1880, 16000, {}]]:
		var t0 := Time.get_ticks_msec()
		var city = CityLayout.build(c[0], c[1], c[2] if not c[2].is_empty() else {"bridge_town": true, "cathedral": true})
		var ms := Time.get_ticks_msec() - t0
		print("%d / %5d Einw.: %s, %d ms" % [c[0], c[1], city.stats(), ms])
		if city.conflicts != 0:
			fails.append("%d/%d: %d Überlappungen" % [c[0], c[1], city.conflicts])
		if city.housed < c[1] * 0.98:
			fails.append("%d/%d: nur %d Einwohner untergebracht" % [c[0], c[1], city.housed])
		var a = CityLayout.build(c[0], c[1], c[2] if not c[2].is_empty() else {"bridge_town": true, "cathedral": true})
		if a.houses.size() != city.houses.size() or (a.houses.size() > 0 and not is_equal_approx(a.houses[-1].x, city.houses[-1].x)):
			fails.append("%d/%d: nicht deterministisch" % [c[0], c[1]])
	if fails.is_empty():
		print("STADT-TESTS BESTANDEN")
	for f in fails:
		printerr("FEHLER: ", f)
	quit(0 if fails.is_empty() else 1)
