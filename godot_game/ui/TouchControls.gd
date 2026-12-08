extends CanvasLayer
class_name TouchControls

var joystick_bg: Panel = null
var joystick_stick: Panel = null
var joystick_active: bool = false
var joystick_touch_idx: int = -1
var joystick_center: Vector2 = Vector2.ZERO
var joystick_radius: float = 70.0

func _ready() -> void:
	if not DisplayServer.is_touchscreen_available():
		visible = false
		return
	_build_ui()
	visible = true

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Virtual joystick (bottom-left)
	joystick_bg = Panel.new()
	joystick_bg.custom_minimum_size = Vector2(140, 140)
	joystick_bg.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	joystick_bg.position = Vector2(24, -164)
	joystick_bg.size = Vector2(140, 140)
	joystick_bg.gui_input.connect(_on_joystick_gui_input)
	root.add_child(joystick_bg)

	joystick_stick = Panel.new()
	joystick_stick.size = Vector2(56, 56)
	joystick_stick.position = Vector2(42, 42)
	joystick_stick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joystick_bg.add_child(joystick_stick)
	joystick_center = Vector2(70, 70)

	# Action buttons (bottom-right)
	var actions := GridContainer.new()
	actions.columns = 2
	actions.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	actions.position = Vector2(-240, -210)
	actions.size = Vector2(220, 190)
	root.add_child(actions)

	_add_action_btn(actions, "АТАКА", "interact")
	_add_action_btn(actions, "ИМПУЛЬС", "pulse")
	_add_action_btn(actions, "УМЕНИЕ", "ability")
	_add_action_btn(actions, "ПОВЕРНУТЬ", "rotate_belt")

	# Hotbar 1-6 (bottom-center)
	var hotbar := HBoxContainer.new()
	hotbar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hotbar.position = Vector2(220, -64)
	hotbar.size = Vector2(360, 48)
	hotbar.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(hotbar)
	for i in range(1, 7):
		_add_action_btn(hotbar, str(i), "tool_%d" % i)

func _add_action_btn(parent: Node, label_text: String, action_name: String) -> void:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(90, 44)
	btn.button_down.connect(func(): Input.action_press(action_name))
	btn.button_up.connect(func(): Input.action_release(action_name))
	parent.add_child(btn)

func _on_joystick_gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and not joystick_active:
			joystick_active = true
			joystick_touch_idx = event.index
			_update_stick(event.position)
		elif not event.pressed and event.index == joystick_touch_idx:
			joystick_active = false
			joystick_touch_idx = -1
			joystick_stick.position = joystick_center - joystick_stick.size * 0.5
			_release_movement()
	elif event is InputEventScreenDrag and joystick_active and event.index == joystick_touch_idx:
		_update_stick(event.position)

func _update_stick(local_pos: Vector2) -> void:
	var offset := local_pos - joystick_center
	if offset.length() > joystick_radius:
		offset = offset.normalized() * joystick_radius
	joystick_stick.position = joystick_center + offset - joystick_stick.size * 0.5
	var norm := offset / joystick_radius
	_set_action("move_left", norm.x < -0.25)
	_set_action("move_right", norm.x > 0.25)
	_set_action("move_up", norm.y < -0.25)
	_set_action("move_down", norm.y > 0.25)

func _release_movement() -> void:
	for act in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(act)

func _set_action(action_name: String, pressed: bool) -> void:
	if pressed:
		if not Input.is_action_pressed(action_name):
			Input.action_press(action_name)
	else:
		if Input.is_action_pressed(action_name):
			Input.action_release(action_name)
