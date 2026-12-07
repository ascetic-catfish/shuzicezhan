extends Node
## Registers the input map at boot.
##
## Keeping the map in code avoids a long, unreadable block of serialized
## InputEventKey resources in project.godot while still making every binding
## explicit and testable. The project has no gameplay bindings beyond walking,
## looking and a few developer overlays.

const ACTIONS := {
	"move_forward": [KEY_W, KEY_UP],
	"move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"sprint": [KEY_SHIFT],
	"release_mouse": [KEY_ESCAPE],
	"toggle_anchors": [KEY_F3],
	"toggle_performance": [KEY_F4],
	"reset_position": [KEY_R],
	"toggle_help": [KEY_F1],
	"interact": [KEY_E],
	"narrator": [KEY_F],
	"toggle_quality": [KEY_F2],
	"toggle_audio": [KEY_M],
	"edit_stands": [KEY_G],
}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if "--gate-test" in args or "--gate2-test" in args or "--gate3-test" in args \
		or "--benchmark" in args or "--benchmark-gate3" in args \
		or "--capture-gate1" in args or "--capture-gate2" in args or "--capture-gate3" in args:
		# Automated runs must never depend on a key press or a captured mouse.
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for action in ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for keycode in ACTIONS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = keycode
			event.keycode = keycode
			InputMap.action_add_event(action, event)
