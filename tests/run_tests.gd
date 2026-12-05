extends SceneTree

var failures := 0
var passed := 0

func _init() -> void:
	call_deferred("_run")

func check(name: String, ok: bool) -> void:
	if ok:
		passed += 1
		print("PASS  ", name)
	else:
		failures += 1
		print("FAIL  ", name)

func _run() -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right", "sprint"]:
		check("input " + a, InputMap.has_action(a))
	if not ResourceLoader.exists("res://scenes/test_base.tscn"):
		check("escena test_base existe", false)
		print("RESULTADO: ", passed, "/", passed + failures)
		quit(1)
		return
	var world: Node3D = load("res://scenes/test_base.tscn").instantiate()
	root.add_child(world)
	await physics_frame
	check("escena World", world.name == "World")
	check("piso", world.has_node("Ground"))
	check("camara", world.get_node_or_null("Camera3D") is Camera3D)
	var cam: Camera3D = world.get_node("Camera3D")
	world.get_node("Player").global_position = Vector3(5, 0, 3)
	for i in 60:
		await physics_frame
	check("camara sigue", Vector2(cam.global_position.x, cam.global_position.z).distance_to(Vector2(5, 3) + Vector2(cam.offset.x, cam.offset.z)) < 0.5)

	if not (world.get_node("Player") is CharacterBody3D):
		check("Player es CharacterBody3D", false)
		print("RESULTADO: ", passed, "/", passed + failures)
		quit(1)
		return
	var player: CharacterBody3D = world.get_node("Player")
	player.global_position = Vector3.ZERO
	await physics_frame
	Input.action_press("move_forward")
	for i in 45:
		await physics_frame
	Input.action_release("move_forward")
	check("W mueve -Z", player.global_position.z < -0.5)
	check("W no deriva en X", absf(player.global_position.x) < 0.05)
	check("velocidad tope", player.velocity.length() <= 4.6)
	check("pies en el piso", _feet_y(player) < 0.15)
	player.global_position = Vector3.ZERO
	await physics_frame
	Input.action_press("move_right")
	for i in 45:
		await physics_frame
	Input.action_release("move_right")
	check("D mueve +X", player.global_position.x > 0.5)
	for i in 40:
		await physics_frame
	check("frena", player.velocity.length() < 0.2)

	# --- Piernas ----------------------------------------------------------
	var proc := player.get_node_or_null("ProcAnim")
	check("ProcAnim existe", proc != null)
	if proc:
		Input.action_press("move_back")
		for i in 90:
			await physics_frame
		Input.action_release("move_back")
		check("IK sin error", proc.ik_error < 0.02)
		check("pies cerca del piso", _min_foot_y(player) < 0.25)
		check("hubo pasos", int(proc.feet[0]["step_count"]) > 0)
		for i in 90:
			await physics_frame
		var planted: Vector3 = proc.feet[0]["pos"]
		for i in 30:
			await physics_frame
		check("pie plantado no se mueve", planted.distance_to(proc.feet[0]["pos"]) < 0.005)

		# --- Torso y brazos -------------------------------------------------
		Input.action_press("move_left")
		for i in 25:
			await physics_frame
		var lean = proc.get("torso_lean")
		var head = proc.get("head_lean")
		var arm = proc.get("arm_angle")
		check("torso se inclina", lean != null and lean.length() > 0.01)
		check("cabeza con lag", head != null and head != lean)
		check("brazos se mueven", arm != null and absf(float(arm)) > 0.001)
		check("brazos no se cruzan", _arm_sides_ok(player))
		Input.action_release("move_left")
		for i in 120:
			await physics_frame
		lean = proc.get("torso_lean")
		check("vuelve al reposo", lean != null and lean.length() < 0.02)
		check("sin NaN", _all_finite(player))

		# --- Sprint ---------------------------------------------------------
		player.global_position = Vector3.ZERO
		for i in 60:
			await physics_frame
		Input.action_press("move_forward")
		for i in 60:
			await physics_frame
		var walk_speed := player.velocity.length()
		var max_lift := 0.0
		Input.action_press("sprint")
		for i in 80:
			await physics_frame
			max_lift = maxf(max_lift, _max_foot_y(player) - 0.053)
		check("shift acelera", player.velocity.length() > walk_speed + 0.8)
		var chaos_value = proc.get("chaos")
		check("chaos activo", chaos_value != null and float(chaos_value) > 0.5)
		var sprint_lean = proc.get("torso_lean")
		check("torso atras al correr", sprint_lean != null and sprint_lean.x < -0.35)
		check("cabeza atras de la cadera", _head_ahead_of_hips(player) < -0.1)
		check("brazos abiertos", _hand_span(player) > 1.15)
		check("pasos altos al correr", max_lift > 0.11)
		var gait_dist = proc.get("step_distance_now")
		var gait_height = proc.get("step_height_now")
		check("zancada larga al correr", gait_dist != null and float(gait_dist) > 0.65)
		check("paso alto al correr", gait_height != null and float(gait_height) > 0.14)
		check("ik al correr", proc.ik_error < 0.05)
		check("pies al correr", _max_foot_y(player) < 0.35)
		check("sin NaN al correr", _all_finite(player))
		Input.action_release("sprint")
		for i in 120:
			await physics_frame
		check("vuelve a caminar", player.velocity.length() < 1.8)
		Input.action_release("move_forward")
		for i in 40:
			await physics_frame
		var calm_value = proc.get("chaos")
		check("chaos baja", calm_value != null and float(calm_value) < 0.2)

	print("RESULTADO: ", passed, "/", passed + failures)
	quit(0 if failures == 0 else 1)


func _min_foot_y(p: Node) -> float:
	var sk: Skeleton3D = p.get_node("Visual/Model/CharRig/Skeleton3D")
	var result := INF
	for bone_name in ["foot.L", "foot.R"]:
		var ankle: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone_name)).origin
		result = minf(result, ankle.y)
	return result


func _max_foot_y(p: Node) -> float:
	var sk: Skeleton3D = p.get_node("Visual/Model/CharRig/Skeleton3D")
	var result := -INF
	for bone_name in ["foot.L", "foot.R"]:
		var ankle: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone_name)).origin
		result = maxf(result, ankle.y)
	return result


func _arm_sides_ok(p: Node) -> bool:
	var sk: Skeleton3D = p.get_node("Visual/Model/CharRig/Skeleton3D")
	var left := sk.get_bone_global_pose(sk.find_bone("forearm.L")).origin.x
	var right := sk.get_bone_global_pose(sk.find_bone("forearm.R")).origin.x
	return left > 0.0 and right < 0.0


func _hand_span(p: Node) -> float:
	var sk: Skeleton3D = p.get_node("Visual/Model/CharRig/Skeleton3D")
	var left: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand.L")).origin
	var right: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand.R")).origin
	return left.distance_to(right)


func _head_ahead_of_hips(p: Node3D) -> float:
	var sk: Skeleton3D = p.get_node("Visual/Model/CharRig/Skeleton3D")
	var hips: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hips")).origin
	var head: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("head")).origin
	var forward: Vector3 = -p.global_transform.basis.z.normalized()
	return (head - hips).dot(forward)


func _all_finite(p: Node) -> bool:
	var sk: Skeleton3D = p.get_node("Visual/Model/CharRig/Skeleton3D")
	for i in sk.get_bone_count():
		var t := sk.get_bone_global_pose(i)
		if not (t.origin.is_finite() and t.basis.x.is_finite()
				and t.basis.y.is_finite() and t.basis.z.is_finite()):
			return false
	return true


func _feet_y(p: Node) -> float:
	var sk: Skeleton3D = p.get_node("Visual/Model/CharRig/Skeleton3D")
	var ankle: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("foot.L")).origin
	return ankle.y
