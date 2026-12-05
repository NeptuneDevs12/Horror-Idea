extends SceneTree

# Primeros planos de frente para revisar brazos y torso.
# DISPLAY=:0 flatpak run org.godotengine.Godot --path . --script res://tools/capture_closeup.gd


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var world: Node3D = load("res://scenes/test_base.tscn").instantiate()
	root.add_child(world)
	var player: CharacterBody3D = world.get_node("Player")
	var camera: Camera3D = world.get_node("Camera3D")
	camera.current = true

	Input.action_press("move_back")
	for i in 50:
		await physics_frame
	camera.set_physics_process(false)
	await _frame_front(player, camera, "res://docs/shot_front.png")

	Input.action_press("sprint")
	for i in 100:
		await physics_frame
	await _frame(player, camera, Vector3(2.8, 1.2, 0.0), "res://docs/shot_sprint_side.png")
	await _frame(player, camera, Vector3(0.9, 1.3, 2.6), "res://docs/shot_sprint_front.png")

	Input.action_release("sprint")
	Input.action_release("move_back")
	quit()


func _frame_front(player: CharacterBody3D, camera: Camera3D, path: String) -> void:
	await _frame(player, camera, Vector3(0.9, 1.3, 2.6), path)


func _frame(player: CharacterBody3D, camera: Camera3D, offset: Vector3, path: String) -> void:
	var p := player.global_position
	camera.global_position = p + offset
	camera.look_at(p + Vector3(0.0, 1.0, 0.0), Vector3.UP)
	for i in 3:
		await process_frame
	await _shot(path)


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var err := img.save_png(path)
	print("SHOT ", path, " size=", img.get_size(), " err=", err)
