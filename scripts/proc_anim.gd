class_name ProcAnim
extends Node3D

# Animación procedural: piernas con pasos al piso + IK analítico,
# torso con resortes y brazos con swing. Todo en espacio del esqueleto.

@export var skeleton_path: NodePath = ^"../Visual/Model/CharRig/Skeleton3D"

@export_group("Piernas")
@export var step_distance := 0.45
@export var step_duration := 0.22
@export var step_height := 0.07
@export var step_lead := 0.25
@export var hip_drop := 0.07

@export_group("Torso")
@export var spring_stiffness := 60.0
@export var spring_damping := 14.0
@export var head_stiffness := 25.0
@export var head_damping := 8.0
@export var bob_height := 0.02
@export var lean_gain := 0.06
@export var max_lean := 0.35
@export var walk_lean := 0.08
@export var stride_length := 0.7

@export_group("Brazos")
@export var arm_swing := 0.35
@export var arm_down := 0.0

@export_group("Sprint")
@export var chaos_rise := 8.0
@export var chaos_fall := 4.0
@export var sprint_pitch := 0.66
@export var sprint_pitch_wobble := 0.2
@export var sprint_roll_wobble := 0.18
@export var sprint_wobble_hz := 3.5
@export var sprint_arm_spread := 1.4
@export var sprint_arm_swing := 1.25
@export var sprint_hip_extra := 0.09
@export var sprint_bob_scale := 3.5
@export var sprint_step_distance := 0.72
@export var sprint_step_duration := 0.12
@export var sprint_step_height := 0.18
@export var sprint_step_lead := 0.34

var player: Player
var skeleton: Skeleton3D
var ik_error := 0.0
var feet: Array[Dictionary] = []
var torso_lean := Vector2.ZERO
var head_lean := Vector2.ZERO
var arm_angle := 0.0
var chaos := 0.0
var step_distance_now := 0.45
var step_duration_now := 0.22
var step_height_now := 0.07
var step_lead_now := 0.25

var _bones := {}
var _rest := {}
var _l1 := 0.0
var _l2 := 0.0
var _ankle_height := 0.053
var _leg_side := 0.054
var _lean_vel := Vector2.ZERO
var _head_vel := Vector2.ZERO
var _prev_velocity := Vector3.ZERO
var _prev_yaw := 0.0
var _bob_distance := 0.0
var _bob := 0.0
var _chaos_time := 0.0


func _ready() -> void:
	player = get_parent() as Player
	skeleton = get_node_or_null(skeleton_path) as Skeleton3D
	if skeleton == null and player:
		skeleton = player.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		push_error("ProcAnim: no encontré el Skeleton3D")
		return

	for bone_name in [
		"hips", "spine", "chest", "neck", "head",
		"thigh.L", "shin.L", "foot.L",
		"thigh.R", "shin.R", "foot.R",
		"upper_arm.L", "forearm.L", "hand.L",
		"upper_arm.R", "forearm.R", "hand.R",
	]:
		var idx := skeleton.find_bone(bone_name)
		if idx < 0:
			push_error("ProcAnim: falta el hueso " + bone_name)
			continue
		_bones[bone_name] = idx
		_rest[bone_name] = skeleton.get_bone_global_rest(idx)

	_l1 = (_rest["shin.L"].origin - _rest["thigh.L"].origin).length()
	_l2 = (_rest["foot.L"].origin - _rest["shin.L"].origin).length()

	step_distance_now = step_distance
	step_duration_now = step_duration
	step_height_now = step_height
	step_lead_now = step_lead

	var scale := skeleton.global_transform.basis.get_scale().x
	_leg_side = absf(_rest["thigh.L"].origin.x) * scale
	_ankle_height = (skeleton.global_transform * _rest["foot.L"].origin).y - player.global_position.y

	for i in 2:
		var home := _home_for(i, Vector3.ZERO)
		home.y = player.global_position.y + _ankle_height
		feet.append({
			"pos": home,
			"home": home,
			"stepping": false,
			"t": 0.0,
			"from": home,
			"step_count": 0,
		})
	_prev_yaw = player.rotation.y


func _physics_process(delta: float) -> void:
	if skeleton == null:
		return
	delta = clampf(delta, 0.0001, 0.05)
	_update_torso(delta)
	skeleton.clear_bones_global_pose_override()
	_apply_torso()
	skeleton.force_update_all_bone_transforms()
	_apply_arms()
	skeleton.force_update_all_bone_transforms()
	_update_feet(delta)
	_solve_legs()
	skeleton.force_update_all_bone_transforms()


func _update_torso(delta: float) -> void:
	var horizontal := Vector3(player.velocity.x, 0.0, player.velocity.z)
	var accel_world := (horizontal - _prev_velocity) / delta
	_prev_velocity = horizontal
	var local := player.global_transform.basis.inverse() * accel_world

	var yaw_delta := wrapf(player.rotation.y - _prev_yaw, -PI, PI)
	_prev_yaw = player.rotation.y
	var yaw_rate := yaw_delta / delta

	var speed := horizontal.length()
	var speed_ratio := clampf(speed / maxf(player.speed, 0.1), 0.0, 1.0)

	_chaos_time += delta
	var want_chaos := 1.0 if player.sprinting and speed > 0.2 else 0.0
	var chaos_rate := chaos_rise if want_chaos > chaos else chaos_fall
	chaos = move_toward(chaos, want_chaos, chaos_rate * delta)

	step_distance_now = lerpf(step_distance, sprint_step_distance, chaos)
	step_duration_now = lerpf(step_duration, sprint_step_duration, chaos)
	step_height_now = lerpf(step_height, sprint_step_height, chaos)
	step_lead_now = lerpf(step_lead, sprint_step_lead, chaos)

	var target := Vector2(-local.z, local.x) * lean_gain
	target.x += speed_ratio * walk_lean * (1.0 - chaos)
	target.y -= clampf(yaw_rate * 0.06, -0.2, 0.2)

	var wobble := sin(_chaos_time * TAU * sprint_wobble_hz)
	var wobble2 := sin(_chaos_time * TAU * sprint_wobble_hz * 0.61 + 1.3)
	target.x -= chaos * (sprint_pitch + sprint_pitch_wobble * wobble)
	target.y += chaos * sprint_roll_wobble * wobble2
	var limit := max_lean * lerpf(0.8, 2.4, chaos)
	if target.length() > limit:
		target = target.normalized() * limit

	var head_target := target + Vector2(
		chaos * 0.18 * sin(_chaos_time * TAU * 4.1 + 0.7),
		chaos * 0.14 * sin(_chaos_time * TAU * 3.3)
	)
	if head_target.length() > limit:
		head_target = head_target.normalized() * limit

	var body_stiffness := spring_stiffness * lerpf(1.0, 0.55, chaos)
	var body_damping := spring_damping * lerpf(1.0, 0.5, chaos)
	var head_stiff := head_stiffness * lerpf(1.0, 0.45, chaos)
	var head_damp := head_damping * lerpf(1.0, 0.4, chaos)

	_lean_vel += ((target - torso_lean) * body_stiffness - _lean_vel * body_damping) * delta
	torso_lean += _lean_vel * delta
	var body_limit := max_lean * lerpf(1.0, 2.3, chaos)
	if torso_lean.length() > body_limit:
		torso_lean = torso_lean.normalized() * body_limit
		_lean_vel = _lean_vel.limit_length(body_limit * 2.0)

	_head_vel += ((head_target - head_lean) * head_stiff - _head_vel * head_damp) * delta
	head_lean += _head_vel * delta
	if head_lean.length() > body_limit:
		head_lean = head_lean.normalized() * body_limit
		_head_vel = _head_vel.limit_length(body_limit * 2.0)

	_bob_distance += speed * delta
	var phase := _bob_distance / maxf(stride_length, 0.05) * PI
	var bob_scale := lerpf(1.0, sprint_bob_scale, chaos)
	_bob = -absf(sin(phase)) * bob_height * bob_scale
	arm_angle = sin(phase) * lerpf(arm_swing, sprint_arm_swing, chaos) * speed_ratio


func _apply_torso() -> void:
	var drop_y := -hip_drop - sprint_hip_extra * chaos + _bob
	var drop := skeleton.global_transform.affine_inverse().basis * Vector3(0.0, drop_y, 0.0)
	var hips_rest: Transform3D = _rest["hips"]
	var hips := Transform3D(_lean_basis(torso_lean, 0.3), hips_rest.origin + drop)
	skeleton.set_bone_global_pose_override(_bones["hips"], hips, 1.0, false)

	var spine := _chain(hips, "hips", "spine", _lean_basis(torso_lean, 0.6))
	skeleton.set_bone_global_pose_override(_bones["spine"], spine, 1.0, false)

	var chest := _chain(spine, "spine", "chest", _lean_basis(torso_lean, 1.0))
	skeleton.set_bone_global_pose_override(_bones["chest"], chest, 1.0, false)

	var neck := _chain(chest, "chest", "neck", _lean_basis(head_lean, 1.0))
	skeleton.set_bone_global_pose_override(_bones["neck"], neck, 1.0, false)

	var head := _chain(neck, "neck", "head", _lean_basis(head_lean, 1.0))
	skeleton.set_bone_global_pose_override(_bones["head"], head, 1.0, false)


func _apply_arms() -> void:
	var chest := skeleton.get_bone_global_pose(_bones["chest"])
	var rest_chest: Transform3D = _rest["chest"]
	var chest_delta := chest.basis * rest_chest.basis.inverse()
	var spread := arm_down - sprint_arm_spread * chaos
	for side in ["L", "R"]:
		var sign := 1.0 if side == "L" else -1.0
		var upper_rest: Transform3D = _rest["upper_arm." + side]
		var offset := rest_chest.basis.inverse() * (upper_rest.origin - rest_chest.origin)
		var origin := chest.origin + chest.basis * offset
		var spread_wobble := sin(_chaos_time * TAU * (2.9 if side == "L" else 3.4) + (0.4 if side == "L" else 1.9)) * 0.24 * chaos
		var flail := sin(_chaos_time * TAU * (4.3 if side == "L" else 3.7) + (0.0 if side == "L" else 2.0)) * 0.55 * chaos
		var angle := arm_angle * sign + flail
		var down := Basis(Quaternion(Vector3.BACK, -(spread + spread_wobble) * sign))
		var swing := Basis(Quaternion(Vector3.RIGHT, angle)) * down
		var rot := chest_delta * swing * upper_rest.basis
		skeleton.set_bone_global_pose_override(
			_bones["upper_arm." + side], Transform3D(rot, origin), 1.0, false
		)


func _lean_basis(state: Vector2, factor: float) -> Basis:
	return Basis(
		Quaternion(Vector3.RIGHT, state.x * factor) * Quaternion(Vector3.BACK, state.y * factor)
	)


func _chain(parent: Transform3D, parent_name: String, child_name: String, basis: Basis) -> Transform3D:
	var rest_parent: Transform3D = _rest[parent_name]
	var rest_child: Transform3D = _rest[child_name]
	var offset := rest_parent.basis.inverse() * (rest_child.origin - rest_parent.origin)
	return Transform3D(basis, parent.origin + parent.basis * offset)


func _home_for(index: int, move: Vector3) -> Vector3:
	var right := Basis(Vector3.UP, player.rotation.y) * Vector3.RIGHT
	var side := -1.0 if index == 0 else 1.0
	return player.global_position + right * (_leg_side * side) + move * step_lead_now


func _update_feet(delta: float) -> void:
	var move := player.get_move_dir()
	var space := get_world_3d().direct_space_state
	for i in feet.size():
		var foot: Dictionary = feet[i]
		var home := _home_for(i, move)
		var query := PhysicsRayQueryParameters3D.create(
			home + Vector3.UP * 2.0, home + Vector3.DOWN * 3.0, 1
		)
		if player:
			query.exclude = [player.get_rid()]
		var hit := space.intersect_ray(query)
		home.y = player.global_position.y + _ankle_height
		if not hit.is_empty():
			home.y = float(hit["position"].y) + _ankle_height
		foot["home"] = home

		var pos: Vector3 = foot["pos"]
		var drift := Vector2(pos.x - home.x, pos.z - home.z).length()
		var vertical := absf(pos.y - home.y)
		var other: Dictionary = feet[1 - i]

		if not foot["stepping"] and not other["stepping"]:
			if drift > step_distance_now or vertical > 0.12:
				foot["stepping"] = true
				foot["t"] = 0.0
				foot["from"] = pos
				foot["step_count"] = int(foot["step_count"]) + 1

		if foot["stepping"]:
			var t := minf(float(foot["t"]) + delta / maxf(step_duration_now, 0.001), 1.0)
			foot["t"] = t
			var s := smoothstep(0.0, 1.0, t)
			var start: Vector3 = foot["from"]
			var arc := sin(PI * t) * step_height_now
			foot["pos"] = start.lerp(home, s) + Vector3.UP * arc
			if t >= 1.0:
				foot["pos"] = home
				foot["stepping"] = false


func _solve_legs() -> void:
	var scale := skeleton.global_transform.basis.get_scale().x
	var to_model := skeleton.global_transform.affine_inverse()
	ik_error = 0.0
	for i in 2:
		var side := "L" if i == 0 else "R"
		var foot: Dictionary = feet[i]
		var target: Vector3 = to_model * (foot["pos"] as Vector3)
		var hip: Vector3 = skeleton.get_bone_global_pose(_bones["thigh." + side]).origin
		ik_error = maxf(ik_error, _solve_leg(side, hip, target) * scale)


func _solve_leg(side: String, hip: Vector3, target: Vector3) -> float:
	var to_target := target - hip
	var distance := to_target.length()
	var max_reach := _l1 + _l2 - 0.0005
	var min_reach := absf(_l1 - _l2) + 0.0005
	var clamped := clampf(distance, min_reach, max_reach)
	var direction := to_target / distance if distance > 0.0001 else Vector3.DOWN
	var reachable := hip + direction * clamped

	var along := (_l1 * _l1 - _l2 * _l2 + clamped * clamped) / (2.0 * clamped)
	var height := sqrt(maxf(_l1 * _l1 - along * along, 0.0))
	var pole := Vector3(0.0, 0.0, 1.0)
	var perpendicular := pole - direction * pole.dot(direction)
	if perpendicular.length_squared() < 0.000001:
		perpendicular = Vector3(0.0, 0.0, 1.0)
	var knee := hip + direction * along + perpendicular.normalized() * height

	skeleton.set_bone_global_pose_override(
		_bones["thigh." + side],
		Transform3D(_aim(_rest["thigh." + side].basis, knee - hip), hip),
		1.0,
		false
	)
	skeleton.set_bone_global_pose_override(
		_bones["shin." + side],
		Transform3D(_aim(_rest["shin." + side].basis, reachable - knee), knee),
		1.0,
		false
	)
	skeleton.set_bone_global_pose_override(
		_bones["foot." + side],
		Transform3D(_rest["foot." + side].basis, reachable),
		1.0,
		false
	)
	return (target - reachable).length()


func _aim(rest_basis: Basis, direction: Vector3) -> Basis:
	var to := direction.normalized()
	if to.length_squared() < 0.5:
		return rest_basis
	var from := rest_basis.y.normalized()
	return Basis(Quaternion(from, to)) * rest_basis
