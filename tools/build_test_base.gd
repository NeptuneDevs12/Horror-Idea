extends SceneTree

# Construye scenes/test_base.tscn una sola vez.
# flatpak run org.godotengine.Godot --headless --path . --script res://tools/build_test_base.gd


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://scenes"))

	var world := Node3D.new()
	world.name = "World"

	# --- Piso -------------------------------------------------------------
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	ground.collision_layer = 1
	ground.collision_mask = 0
	world.add_child(ground)

	var mesh := MeshInstance3D.new()
	mesh.name = "Mesh"
	var plane := PlaneMesh.new()
	plane.size = Vector2(40.0, 40.0)
	mesh.mesh = plane
	var grid := ShaderMaterial.new()
	grid.shader = load("res://materials/grid.gdshader")
	grid.set_shader_parameter("base_color", Color(0.22, 0.23, 0.24))
	grid.set_shader_parameter("line_color", Color(0.36, 0.38, 0.41))
	grid.set_shader_parameter("cell_size", 1.0)
	grid.set_shader_parameter("line_width", 0.015)
	mesh.material_override = grid
	ground.add_child(mesh)

	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(40.0, 0.5, 40.0)
	collision.shape = box
	collision.position = Vector3(0.0, -0.25, 0.0)
	ground.add_child(collision)

	# --- Referencias ------------------------------------------------------
	var props := Node3D.new()
	props.name = "Props"
	world.add_child(props)
	var prop_positions := [
		Vector3(-6, 0, -5), Vector3(6, 0, -8), Vector3(-9, 0, 6),
		Vector3(8, 0, 7), Vector3(0, 0, -12), Vector3(12, 0, 0),
	]
	for i in prop_positions.size():
		var block := MeshInstance3D.new()
		block.name = "Block%d" % (i + 1)
		var box_mesh := BoxMesh.new()
		box_mesh.size = Vector3(1.0, 1.0, 1.0)
		block.mesh = box_mesh
		block.position = prop_positions[i] + Vector3(0.0, 0.5, 0.0)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.55, 0.5, 0.42) if i % 2 == 0 else Color(0.42, 0.47, 0.55)
		block.material_override = mat
		props.add_child(block)

	# --- Luz y entorno ----------------------------------------------------
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-52.0, -35.0, 0.0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	world.add_child(sun)

	var env_node := WorldEnvironment.new()
	env_node.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.14, 0.15, 0.17)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.57, 0.62)
	env.ambient_light_energy = 0.6
	env_node.environment = env
	world.add_child(env_node)

	# --- Cámara -----------------------------------------------------------
	var camera := Camera3D.new()
	camera.name = "Camera3D"
	camera.set_script(load("res://scripts/follow_camera.gd"))
	camera.position = Vector3(0.0, 6.0, 2.8)
	camera.rotation_degrees = Vector3(-65.0, 0.0, 0.0)
	camera.fov = 50.0
	camera.target_path = NodePath("../Player")
	camera.offset = Vector3(0.0, 6.0, 2.8)
	camera.smoothing = 8.0
	world.add_child(camera)

	# --- Jugador ----------------------------------------------------------
	var player: Node
	if ResourceLoader.exists("res://scenes/player.tscn"):
		player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	else:
		player = Node3D.new()
	player.name = "Player"
	world.add_child(player)

	# PackedScene solo guarda los nodos con owner = raíz.
	_own_recursive(world, world)

	var packed := PackedScene.new()
	var err := packed.pack(world)
	if err != OK:
		push_error("pack falló: %d" % err)
		quit(1)
		return
	err = ResourceSaver.save(packed, "res://scenes/test_base.tscn")
	print("ESCENA OK err=", err)
	quit(0 if err == OK else 1)


func _own_recursive(node: Node, owner_node: Node) -> void:
	for child in node.get_children():
		child.owner = owner_node
		if child.scene_file_path != "":
			continue
		_own_recursive(child, owner_node)
