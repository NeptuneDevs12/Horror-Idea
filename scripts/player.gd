class_name Player
extends CharacterBody3D

@export var speed := 1.4
@export var sprint_speed := 3.6
@export var acceleration := 20.0
@export var sprint_acceleration := 30.0
@export var deceleration := 28.0
@export var gravity := 20.0
@export var turn_speed := 12.0

var sprinting := false


func _physics_process(delta: float) -> void:
	sprinting = Input.is_action_pressed("sprint")
	var dir := get_input_dir()
	var top_speed := sprint_speed if sprinting else speed
	var accel := sprint_acceleration if sprinting else acceleration
	var rate := accel if dir.length_squared() > 0.0 else deceleration
	var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(dir * top_speed, rate * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	if not is_on_floor():
		velocity.y -= gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	move_and_slide()

	if dir.length_squared() > 0.0:
		var goal := atan2(-dir.x, -dir.z)
		rotation.y = lerp_angle(rotation.y, goal, 1.0 - exp(-turn_speed * delta))


func get_input_dir() -> Vector3:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if input.length_squared() < 0.0001:
		return Vector3.ZERO

	var forward := Vector3.FORWARD
	var right := Vector3.RIGHT
	var cam := get_viewport().get_camera_3d()
	if cam:
		forward = -cam.global_transform.basis.z
		forward.y = 0.0
		if forward.length_squared() < 0.0001:
			forward = Vector3.FORWARD
		forward = forward.normalized()

		right = cam.global_transform.basis.x
		right.y = 0.0
		if right.length_squared() < 0.0001:
			right = Vector3.RIGHT
		right = right.normalized()

	var dir := right * input.x + forward * -input.y
	return dir.normalized() if dir.length_squared() > 0.0001 else Vector3.ZERO


func get_move_dir() -> Vector3:
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	return horizontal.normalized() if horizontal.length_squared() > 0.0001 else Vector3.ZERO
