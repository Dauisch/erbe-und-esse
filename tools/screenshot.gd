extends Node
## Bildschirmfoto einer Szene (für Tests ohne Bildschirm, mit xvfb):
## xvfb-run godot --path . --rendering-driver opengl3 res://tools/screenshot.tscn -- <szene> <ausgabe.png> [frames]

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var scene: String = args[0] if args.size() > 0 else "res://src/ui/main.tscn"
	var out: String = args[1] if args.size() > 1 else "/tmp/shot.png"
	var frames: int = int(args[2]) if args.size() > 2 else 30
	var n: Node = load(scene).instantiate()
	add_child(n)
	if n.has_method("screenshot_setup"):
		n.screenshot_setup(args.slice(3))
	for i in frames:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out)
	print("Bild gespeichert: ", out)
	get_tree().quit()
