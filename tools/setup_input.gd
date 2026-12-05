extends SceneTree

func _init() -> void:
	var map := {
		"move_forward": KEY_W,
		"move_back": KEY_S,
		"move_left": KEY_A,
		"move_right": KEY_D,
		"sprint": KEY_SHIFT,
	}
	for action in map:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		var ev := InputEventKey.new()
		ev.physical_keycode = map[action]
		InputMap.action_add_event(action, ev)
		ProjectSettings.set_setting("input/" + action, {
			"deadzone": 0.2,
			"events": [ev],
		})
	var err := ProjectSettings.save()
	print("INPUT OK err=", err)
	quit()
