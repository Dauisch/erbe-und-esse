extends Node
## Rauchtest der Stadtansicht mit echtem Autoload: öffnen, beide Jahre bauen, antippen, Pixelgröße.
## Start: godot --headless --path . res://tests/city_smoke.tscn

func _ready() -> void:
	var fails := []
	for rid in ["koeln", "essen"]:
		Game.city_region = rid
		var scene: Control = load("res://src/city/city_scene.tscn").instantiate()
		add_child(scene)
		await get_tree().process_frame
		for y in [1836, 1880]:
			scene.year = y
			scene._rebuild()
			await get_tree().process_frame
			if scene._view.part_count() < 1000:
				fails.append("%s %d: zu wenige Teile (%d)" % [rid, y, scene._view.part_count()])
			var info: Array = scene._view.info_at(Vector3(-4, 0, -3))
			if info.is_empty():
				fails.append("%s %d: Marktbrunnen nicht antippbar" % [rid, y])
			scene._play_sound(scene._view.last_key)
			if scene._player == null or scene._player.stream == null:
				fails.append("%s %d: kein Geräusch" % [rid, y])
		# selbst bauen: Grundstück am Rand und in der Mitte
		Game.sim.state.treasury = 1000000.0
		scene._build_mode = true
		var bid := "brickworks" if rid == "koeln" else "smithy"
		var before: int = Game.sim.family_plots(rid).size()
		var money: float = Game.sim.state.treasury
		scene._build_here(bid, Vector3(40, 0, 30), scene.land_value(Vector3(40, 0, 30)))
		scene._build_here(bid, Vector3(-4, 0, 2), scene.land_value(Vector3(-4, 0, 2)))
		scene._build_here(bid, Vector3(95, 0, 85), 0.0)
		await get_tree().process_frame
		if Game.sim.family_plots(rid).size() != before + 3:
			fails.append("%s: Grundstücke nicht gespeichert" % rid)
		var own := 0
		for sp in scene._layout.specials:
			if sp.type == "own_works":
				own += 1
		if own != before + 3:
			fails.append("%s: eigene Betriebe nicht in der Stadt (%d)" % [rid, own])
		var acc := 0
		for rd in scene._layout.roads:
			if rd.k == "zufahrt":
				acc += 1
		if acc == 0:
			fails.append("%s: keine Zufahrt gebaut" % rid)
		var site: Dictionary = scene.site_value(Vector3(0, 0, -15))
		if not site["river"]:
			fails.append("%s: Flussufer nicht erkannt" % rid)
		var paid: float = money - Game.sim.state.treasury
		if paid <= 3.0 * Game.sim.build_cost(bid):
			fails.append("%s: Bodenpreis fehlt" % rid)
		# Abriss mit Versprechen: Bauplatz mit Zaun, Ansehen sinkt erst und kommt nach einem Jahr zurück
		var house: Variant = null
		for e in scene._view.pick:
			if e.key in scene.HOUSE_KINDS and Vector2(e.pos.x, e.pos.z).length() < 60:
				house = e
				break
		if house == null:
			fails.append("%s: kein Haus zum Abreißen" % rid)
		else:
			Game.sim.state.prestige = 10.0
			scene._clear_here("promise", house.pos)
			await get_tree().process_frame
			if scene._layout.cleared_lots.is_empty():
				fails.append("%s: Bauplatz fehlt nach Abriss" % rid)
			if not is_equal_approx(Game.sim.state.prestige, 9.0):
				fails.append("%s: Ansehen nach Abriss %.1f" % [rid, Game.sim.state.prestige])
			for w in 53:
				Game.sim.tick()
			if Game.sim.state.prestige < 10.5:
				fails.append("%s: Versprechen nicht eingelöst (%.1f)" % [rid, Game.sim.state.prestige])
			scene._open_clear_menu(house.pos, Vector2(300, 300))
			if scene._menu == null:
				fails.append("%s: Abriss-Menü fehlt" % rid)
			scene._close_menu()
		scene._open_menu(Vector3(60, 0, 40), Vector2(400, 300))
		if scene._menu == null:
			fails.append("%s: Baumenü fehlt" % rid)
		scene._close_menu()
		# eigene Straße mit Kurve ziehen
		Game.sim.state.treasury = 200000.0
		scene._road_btn.button_pressed = true
		var nr: int = Game.sim.state.regions[rid].get("roads", []).size()
		scene._tap_road_test([Vector3(70, 0, 30), Vector3(120, 0, 70), Vector3(105, 0, 30)])
		if scene._menu == null:
			fails.append("%s: Straßen-Menü fehlt" % rid)
		var t0: float = Game.sim.state.treasury
		scene._road_build()
		await get_tree().process_frame
		if Game.sim.state.regions[rid].get("roads", []).size() != nr + 1 or Game.sim.state.treasury >= t0:
			fails.append("%s: Straße nicht gebaut" % rid)
		var neu := 0
		for sg in scene._layout.roads:
			if sg.k == "neu":
				neu += 1
		if neu < 5:
			fails.append("%s: neue Straße fehlt in der Stadt (%d Stücke)" % [rid, neu])
		print("%s: Straße mit %d Stücken" % [rid, neu])
		scene._road_btn.button_pressed = false
		scene._svc.stretch_shrink = 3
		await get_tree().process_frame
		scene.queue_free()
		await get_tree().process_frame
	if fails.is_empty():
		print("STADT-RAUCHTEST BESTANDEN")
	for f in fails:
		printerr("FEHLER: ", f)
	get_tree().quit(0 if fails.is_empty() else 1)
