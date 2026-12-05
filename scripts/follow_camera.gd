extends Camera3D

@export var target_path: NodePath
@export var offset := Vector3(0.0, 6.0, 2.8)
@export var smoothing := 8.0

var target: Node3D


func _ready() -> void:
	_resolve_target()


func _resolve_target() -> void:
	if target_path:
		target = get_node_or_null(target_path) as Node3D


func _physics_process(delta: float) -> void:
	if target == null:
		_resolve_target()
		return
	var goal := target.global_position + offset
	var k := 1.0 - exp(-smoothing * delta)
	global_position = global_position.lerp(goal, k)
