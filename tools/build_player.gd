extends SceneTree

# Construye scenes/player.tscn a partir de player.glb.
# flatpak run org.godotengine.Godot --headless --path . --script res://tools/build_player.gd

const MODEL_SCALE := 0.155331
const MODEL_LIFT := 0.8813


func _init() -> void:
	var body := CharacterBody3D.new()
	body.name = "Player"
	body.collision_layer = 2
	body.collision_mask = 1
	body.set_script(load("res://scripts/player.gd"))

	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.2
	capsule.height = 1.7
	shape.shape = capsule
	shape.position = Vector3(0.0, 0.85, 0.0)
	body.add_child(shape)

	var visual := Node3D.new()
	visual.name = "Visual"
	body.add_child(visual)

	var model_scene: PackedScene = load("res://player.glb")
	var model := model_scene.instantiate()
	model.name = "Model"
	model.scale = Vector3.ONE * MODEL_SCALE
	model.rotation.y = PI
	model.position = Vector3(0.0, MODEL_LIFT, 0.0)
	visual.add_child(model)

	var proc := Node3D.new()
	proc.name = "ProcAnim"
	proc.set_script(load("res://scripts/proc_anim.gd"))
	body.add_child(proc)

	_own(body, body)

	var packed := PackedScene.new()
	var err := packed.pack(body)
	if err != OK:
		push_error("pack falló: %d" % err)
		quit(1)
		return
	err = ResourceSaver.save(packed, "res://scenes/player.tscn")
	print("PLAYER OK err=", err)
	quit(0 if err == OK else 1)


func _own(node: Node, owner_node: Node) -> void:
	for child in node.get_children():
		child.owner = owner_node
		if child.scene_file_path != "":
			continue
		_own(child, owner_node)
