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
		scene._svc.stretch_shrink = 3
		await get_tree().process_frame
		scene.queue_free()
		await get_tree().process_frame
	if fails.is_empty():
		print("STADT-RAUCHTEST BESTANDEN")
	for f in fails:
		printerr("FEHLER: ", f)
	get_tree().quit(0 if fails.is_empty() else 1)
