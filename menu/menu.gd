extends Node

@onready var demo_page_root: Control = $CanvasLayer/DemoPageRoot
@onready var resume_button: Button = $CanvasLayer/DemoPageRoot/Content/MarginContainer/Buttons/Resume
@onready var exit_button: Button = $CanvasLayer/DemoPageRoot/Content/MarginContainer/Buttons/Exit
@onready var controls_container: VBoxContainer = $CanvasLayer/DemoPageRoot/Content/Content/GameDescription/MarginContainer/ContentContainer/ControlsDescription/MarginContainer/VBoxContainer

var _demo_mouse_mode: int = Input.MOUSE_MODE_VISIBLE

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	_demo_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	resume_button.pressed.connect(resume_demo)
	exit_button.pressed.connect(get_tree().quit)
	var touch_label := Label.new()
	touch_label.name = "TouchInstructions"
	touch_label.text = "TOUCH CONTROLS\nLeft joystick: Move\nSwipe the upper-right area: Camera\nJump  |  Attack  |  Aim  |  Change weapon  |  Pause"
	touch_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	touch_label.add_theme_font_size_override("font_size", 24)
	controls_container.add_child(touch_label)
	for controls in get_tree().get_nodes_in_group("touch_controls"):
		controls.hide()

func _process(_delta: float) -> void:
	# Input.action_press() from the on-screen Pause button does not emit an InputEvent.
	if Input.is_action_just_pressed("pause"):
		if get_tree().paused:
			resume_demo()
		else:
			pause_demo()

func pause_demo() -> void:
	_demo_mouse_mode = Input.mouse_mode
	get_tree().paused = true
	demo_page_root.show()
	var tween := create_tween()
	tween.tween_property(demo_page_root, "modulate", Color.WHITE, 0.2)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for controls in get_tree().get_nodes_in_group("touch_controls"):
		controls.hide()

func resume_demo() -> void:
	get_tree().paused = false
	var tween := create_tween()
	tween.tween_property(demo_page_root, "modulate", Color.TRANSPARENT, 0.2)
	tween.tween_callback(demo_page_root.hide)
	if not OS.has_feature("android"):
		Input.mouse_mode = _demo_mouse_mode as Input.MouseMode
	for controls in get_tree().get_nodes_in_group("touch_controls"):
		controls.visible = OS.has_feature("android")
