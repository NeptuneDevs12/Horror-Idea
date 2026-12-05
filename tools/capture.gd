extends SceneTree

# Captura el baseplate para revisión visual.
# DISPLAY=:0 flatpak run org.godotengine.Godot --path . --script res://tools/capture.gd

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var world: Node3D = load("res://scenes/test_base.tscn").instantiate()
	root.add_child(world)
	var camera: Camera3D = world.get_node("Camera3D")
	camera.current = true
	for i in 40:
		await process_frame
	await _shot("res://docs/shot_idle.png")

	Input.action_press("move_forward")
	for i in 70:
		await process_frame
	await _shot("res://docs/shot_walk.png")
	Input.action_press("sprint")
	for i in 100:
		await process_frame
	await _shot("res://docs/shot_sprint.png")
	Input.action_release("sprint")
	Input.action_release("move_forward")
	quit()


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var err := img.save_png(path)
	print("SHOT ", path, " size=", img.get_size(), " err=", err)
