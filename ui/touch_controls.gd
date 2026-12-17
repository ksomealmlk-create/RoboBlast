extends CanvasLayer
## On-screen touch controls for Android.
## All touches are handled manually in _input() so several fingers work at once
## (e.g. move with the joystick while pressing ATTACK). Godot's Button nodes only
## support one emulated-mouse pointer, so they cannot be used here.

const BUTTONS := [
	{"label": "JUMP", "action": "jump", "col": 0, "row": 2},
	{"label": "ATTACK", "action": "attack", "col": 1, "row": 2},
	{"label": "AIM", "action": "aim", "col": 1, "row": 1},
	{"label": "WEAPON", "action": "swap_weapons", "col": 0, "row": 1},
	{"label": "PAUSE", "action": "pause", "col": 1, "row": 0},
]
const MOVE_ACTIONS := ["move_left", "move_right", "move_up", "move_down"]
const BUTTON_SIZE := Vector2(130, 74)
const BUTTON_GAP := 10.0
const MARGIN := Vector2(34, 30)
const STICK_RADIUS := 80.0
const STICK_GRAB_RADIUS := 130.0
const STICK_DEADZONE := 0.25

var _is_android := false
var _active := false
var _canvas: Control
var _stick_center := Vector2.ZERO
var _stick_value := Vector2.ZERO
var _button_rects: Array[Rect2] = []
# touch index -> {"type": "stick"} or {"type": "button", "action": String, "i": int}
var _touches := {}
var _pressed_buttons := {}
var _last_size := Vector2.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("touch_controls")
	_is_android = OS.has_feature("android")
	visible = false
	if not _is_android:
		set_process(false)
		set_process_input(false)
		return

	# Touches are also emulated as left-click, which is bound to "attack" (and right-click to "aim").
	# Remove the mouse bindings on Android so that any tap does not fire a shot.
	for action in ["attack", "aim"]:
		for event in InputMap.action_get_events(action):
			if event is InputEventMouseButton:
				InputMap.action_erase_event(action, event)

	_canvas = Control.new()
	_canvas.name = "TouchCanvas"
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_controls)
	add_child(_canvas)
	_update_layout()


func _process(_delta: float) -> void:
	var should_be_active := _is_android and not get_tree().paused
	if should_be_active != _active:
		_active = should_be_active
		visible = _active
		if not _active:
			_release_all()
	if _active:
		var size := get_viewport().get_visible_rect().size
		if size != _last_size:
			_update_layout()


func _update_layout() -> void:
	var size := get_viewport().get_visible_rect().size
	_last_size = size
	_stick_center = Vector2(MARGIN.x + STICK_RADIUS + 20.0, size.y - MARGIN.y - STICK_RADIUS - 20.0)
	_button_rects.clear()
	for entry in BUTTONS:
		var col: int = entry["col"]
		var row: int = entry["row"]
		var x := size.x - MARGIN.x - (2 - col) * BUTTON_SIZE.x - (1 - col) * BUTTON_GAP
		var y := size.y - MARGIN.y - (3 - row) * BUTTON_SIZE.y - (2 - row) * BUTTON_GAP
		_button_rects.append(Rect2(Vector2(x, y), BUTTON_SIZE))
	_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_touch_down(event.index, event.position)
		else:
			_touch_up(event.index)
	elif event is InputEventScreenDrag:
		if _touches.has(event.index):
			_touch_move(event.index, event.position)
			get_viewport().set_input_as_handled()


func _touch_down(index: int, pos: Vector2) -> void:
	# Joystick
	if not _has_touch_of_type("stick") and pos.distance_to(_stick_center) <= STICK_GRAB_RADIUS:
		_touches[index] = {"type": "stick"}
		_update_stick(pos)
		get_viewport().set_input_as_handled()
		return
	# Action buttons
	for i in _button_rects.size():
		if _button_rects[i].grow(8.0).has_point(pos):
			var action: String = BUTTONS[i]["action"]
			_touches[index] = {"type": "button", "action": action, "i": i}
			_press_button(i, action)
			get_viewport().set_input_as_handled()
			return
	# Any other touch is left for the camera swipe (camera_controller.gd).


func _touch_move(index: int, pos: Vector2) -> void:
	var info: Dictionary = _touches[index]
	if info["type"] == "stick":
		_update_stick(pos)


func _touch_up(index: int) -> void:
	if not _touches.has(index):
		return
	var info: Dictionary = _touches[index]
	_touches.erase(index)
	get_viewport().set_input_as_handled()
	if info["type"] == "stick":
		_stick_value = Vector2.ZERO
		_apply_movement()
	else:
		var action: String = info["action"]
		if action != "pause":
			Input.action_release(action)
		_pressed_buttons.erase(info["i"])
	_canvas.queue_redraw()


func _has_touch_of_type(type: String) -> bool:
	for info in _touches.values():
		if info["type"] == type:
			return true
	return false


func _press_button(i: int, action: String) -> void:
	_pressed_buttons[i] = true
	Input.action_press(action)
	if action == "pause":
		# The menu reads the action in _process(); release it shortly after.
		get_tree().create_timer(0.1, true).timeout.connect(func() -> void: Input.action_release("pause"))
	_canvas.queue_redraw()


func _update_stick(pos: Vector2) -> void:
	_stick_value = ((pos - _stick_center) / STICK_RADIUS).limit_length(1.0)
	_apply_movement()
	_canvas.queue_redraw()


func _apply_movement() -> void:
	_set_action("move_left", _stick_value.x < -STICK_DEADZONE)
	_set_action("move_right", _stick_value.x > STICK_DEADZONE)
	_set_action("move_up", _stick_value.y < -STICK_DEADZONE)
	_set_action("move_down", _stick_value.y > STICK_DEADZONE)


func _set_action(action: String, pressed: bool) -> void:
	if pressed:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _release_all() -> void:
	_touches.clear()
	_pressed_buttons.clear()
	_stick_value = Vector2.ZERO
	for action in MOVE_ACTIONS + ["jump", "attack", "aim", "swap_weapons"]:
		Input.action_release(action)
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func _exit_tree() -> void:
	if _is_android:
		_release_all()


func _draw_controls() -> void:
	if not _is_android:
		return
	# Joystick
	_canvas.draw_circle(_stick_center, STICK_RADIUS, Color(0.05, 0.07, 0.10, 0.38))
	_canvas.draw_arc(_stick_center, STICK_RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.55), 3.0)
	_canvas.draw_circle(_stick_center + _stick_value * 44.0, 36.0, Color(0.75, 0.85, 1, 0.75))
	# Buttons
	var font := ThemeDB.fallback_font
	for i in _button_rects.size():
		var rect := _button_rects[i]
		var pressed: bool = _pressed_buttons.has(i)
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(14)
		style.bg_color = Color(0.45, 0.6, 0.95, 0.75) if pressed else Color(0.05, 0.07, 0.10, 0.45)
		style.set_border_width_all(3)
		style.border_color = Color(1, 1, 1, 0.6)
		_canvas.draw_style_box(style, rect)
		var label: String = BUTTONS[i]["label"]
		var text_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
		var text_pos := rect.position + Vector2((rect.size.x - text_size.x) * 0.5, (rect.size.y + text_size.y * 0.6) * 0.5)
		_canvas.draw_string(font, text_pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
