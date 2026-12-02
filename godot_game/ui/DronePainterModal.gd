extends Window
class_name DronePainterModal

const GRID_SIZE: int = 16
const PALETTE: Array[Color] = [
	Color(0, 0, 0, 0),       # 0: Eraser
	Color("#7199F1"),        # 1: Blue (Speed)
	Color("#64748B"),        # 2: Grey (Armor)
	Color("#4ADE80"),        # 3: Green (Carry)
	Color("#EFFE74"),        # 4: Lime (Damage)
	Color("#1E293B"),        # 5: Outline
]

var pixels: PackedByteArray = PackedByteArray()
var current_color: int = 1
var current_role: int = 0  # 0 = Farmer, 1 = Defender
var is_drawing: bool = false
var last_painted_cell: Vector2i = Vector2i(-1, -1)

@onready var close_button: Button = $VBoxContainer/Header/CloseButton
@onready var grid_container: GridContainer = $VBoxContainer/MainContent/CanvasArea/GridContainer
@onready var color_buttons_hbox: HBoxContainer = $VBoxContainer/MainContent/CanvasArea/Palette/ColorButtons
@onready var role_buttons_hbox: HBoxContainer = $VBoxContainer/MainContent/RightPanel/StatsPanel/RoleSelector/RoleButtons
@onready var preview_rect: TextureRect = $VBoxContainer/MainContent/RightPanel/PreviewArea
@onready var preview_label: Label = $VBoxContainer/MainContent/RightPanel/PreviewLabel
@onready var speed_label: Label = $VBoxContainer/MainContent/RightPanel/StatsPanel/SpeedLabel
@onready var armor_label: Label = $VBoxContainer/MainContent/RightPanel/StatsPanel/ArmorLabel
@onready var carry_label: Label = $VBoxContainer/MainContent/RightPanel/StatsPanel/CarryLabel
@onready var damage_label: Label = $VBoxContainer/MainContent/RightPanel/StatsPanel/DamageLabel
@onready var cost_label: Label = $VBoxContainer/MainContent/RightPanel/StatsPanel/CostLabel
@onready var compile_button: Button = $VBoxContainer/MainContent/RightPanel/StatsPanel/CompileButton

func _ready() -> void:
	close_requested.connect(_close)
	close_button.pressed.connect(_close)
	compile_button.pressed.connect(_compile_drone)
	_setup_grid()
	_setup_palette()
	_setup_roles()
	_reset_canvas()
	_update_stats()
	_update_preview()
	
	EventBus.open_drone_painter.connect(_show_modal)

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()

func _setup_grid() -> void:
	grid_container.columns = GRID_SIZE
	
	for y in range(GRID_SIZE):
		for x in range(GRID_SIZE):
			var btn = Button.new()
			btn.custom_minimum_size = Vector2(20, 20)
			btn.focus_mode = Control.FOCUS_NONE
			btn.mouse_filter = Control.MOUSE_FILTER_PASS
			btn.tooltip_text = "(%d, %d)" % [x, y]
			
			# Store coordinates
			btn.set_meta("grid_x", x)
			btn.set_meta("grid_y", y)
			
			# Use gui_input for drawing
			btn.gui_input.connect(_on_cell_input.bind(btn))
			
			grid_container.add_child(btn)

func _setup_palette() -> void:
	for i in range(PALETTE.size()):
		var btn = Button.new()
		btn.custom_minimum_size = Vector2(32, 32)
		btn.focus_mode = Control.FOCUS_NONE
		
		# Create color preview
		var img = Image.create(32, 32, false, Image.FORMAT_RGBA8)
		if i == 0:
			# Eraser - checkerboard
			for y in range(32):
				for x in range(32):
					if (x + y) % 4 < 2:
						img.set_pixel(x, y, Color(0.5, 0.5, 0.5, 1.0))
					else:
						img.set_pixel(x, y, Color(0.3, 0.3, 0.3, 1.0))
		else:
			img.fill(PALETTE[i])
		
		var tex = ImageTexture.create_from_image(img)
		btn.icon = tex
		btn.tooltip_text = _get_color_name(i)
		
		btn.pressed.connect(_on_color_selected.bind(i))
		color_buttons_hbox.add_child(btn)

func _setup_roles() -> void:
	var roles = ["Фермер", "Защитник"]
	var role_icons = ["🌱", "🛡️"]
	
	for i in range(roles.size()):
		var btn = Button.new()
		btn.text = "%s %s" % [role_icons[i], roles[i]]
		btn.focus_mode = Control.FOCUS_NONE
		btn.toggle_mode = true
		btn.pressed.connect(_on_role_selected.bind(i))
		role_buttons_hbox.add_child(btn)
	
	# Select first role by default
	var first_btn = role_buttons_hbox.get_child(0)
	if first_btn:
		first_btn.button_pressed = true

func _get_color_name(index: int) -> String:
	match index:
		0: return "Ластик"
		1: return "Синий (Скорость)"
		2: return "Серый (Броня)"
		3: return "Зелёный (Грузоподъёмность)"
		4: return "Жёлтый (Урон)"
		5: return "Контур"
	return "Неизвестно"

func _on_cell_input(event: InputEvent, btn: Button) -> void:
	if event is InputEventMouseButton:
		var x = btn.get_meta("grid_x")
		var y = btn.get_meta("grid_y")
		
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				is_drawing = true
				_paint_cell(x, y)
			else:
				is_drawing = false
				last_painted_cell = Vector2i(-1, -1)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed:
				is_drawing = true
				_erase_cell(x, y)
			else:
				is_drawing = false
				last_painted_cell = Vector2i(-1, -1)
	elif event is InputEventMouseMotion and is_drawing:
		var x = btn.get_meta("grid_x")
		var y = btn.get_meta("grid_y")
		
		# Avoid repainting same cell
		if last_painted_cell != Vector2i(x, y):
			if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
				_paint_cell(x, y)
			elif event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
				_erase_cell(x, y)

func _paint_cell(x: int, y: int) -> void:
	var index = y * GRID_SIZE + x
	if index >= 0 and index < pixels.size():
		pixels[index] = current_color
		_update_cell_button(x, y)
		_update_stats()
		_update_preview()
		last_painted_cell = Vector2i(x, y)

func _erase_cell(x: int, y: int) -> void:
	var index = y * GRID_SIZE + x
	if index >= 0 and index < pixels.size():
		pixels[index] = 0
		_update_cell_button(x, y)
		_update_stats()
		_update_preview()
		last_painted_cell = Vector2i(x, y)

func _update_cell_button(x: int, y: int) -> void:
	var index = y * GRID_SIZE + x
	var btn = grid_container.get_child(index) as Button
	if btn:
		var color = PALETTE[pixels[index]]
		var img = Image.create(20, 20, false, Image.FORMAT_RGBA8)
		if color.a == 0.0:
			# Transparent - checkerboard
			for py in range(20):
				for px in range(20):
					if (px + py) % 4 < 2:
						img.set_pixel(px, py, Color(0.5, 0.5, 0.5, 1.0))
					else:
						img.set_pixel(px, py, Color(0.3, 0.3, 0.3, 1.0))
		else:
			img.fill(color)
		btn.icon = ImageTexture.create_from_image(img)

func _on_color_selected(index: int) -> void:
	current_color = index

func _on_role_selected(index: int) -> void:
	current_role = index
	# Update button states
	for i in range(role_buttons_hbox.get_child_count()):
		var btn = role_buttons_hbox.get_child(i) as Button
		btn.button_pressed = (i == index)
	_update_cost()

func _reset_canvas() -> void:
	pixels.resize(GRID_SIZE * GRID_SIZE)
	pixels.fill(0)
	
	for y in range(GRID_SIZE):
		for x in range(GRID_SIZE):
			_update_cell_button(x, y)

func _update_stats() -> void:
	var counts = {1: 0, 2: 0, 3: 0, 4: 0}
	for p in pixels:
		if counts.has(p):
			counts[p] += 1
	
	var stats = {
		"speed": 60.0 + counts[1] * 2.5,
		"armor": 10.0 + counts[2] * 1.5,
		"carry": 1 + int(counts[3] / 12),
		"damage": 2.0 + counts[4] * 0.4,
	}
	
	speed_label.text = "Скорость: %.1f" % stats["speed"]
	armor_label.text = "Броня: %.1f" % stats["armor"]
	carry_label.text = "Грузоподъёмность: %d" % stats["carry"]
	damage_label.text = "Урон: %.1f" % stats["damage"]
	
	_update_cost()

func _update_cost() -> void:
	var base_cost = 12
	var cost = int(base_cost * pow(1.5, GameState.drones_owned))
	cost_label.text = "Стоимость: %d ч." % cost

func _update_preview() -> void:
	var texture = _build_texture()
	preview_rect.texture = texture
	preview_label.text = ""

func _build_texture() -> ImageTexture:
	var img = Image.create(GRID_SIZE, GRID_SIZE, false, Image.FORMAT_RGBA8)
	for y in range(GRID_SIZE):
		for x in range(GRID_SIZE):
			var color_idx = pixels[y * GRID_SIZE + x]
			img.set_pixel(x, y, PALETTE[color_idx])
	
	# Scale up for preview
	var scaled = Image.create(256, 256, false, Image.FORMAT_RGBA8)
	scaled.resize(256, 256, Image.INTERPOLATE_NEAREST)
	
	# Actually, let's just use the small image and let TextureRect scale it
	return ImageTexture.create_from_image(img)

func _compile_drone() -> void:
	var stats = _calculate_stats()
	var texture = _build_texture()
	
	var cost = int(12 * pow(1.5, GameState.drones_owned))
	if not GameState.spend_credits(cost):
		EventBus.notification_requested.emit("Не хватает кредитов!", true)
		return
	
	# Save drone data
	GameState.drone_pixels = pixels.duplicate()
	GameState.drones_owned += 1
	
	# Emit signal for drone spawn
	EventBus.drone_compiled.emit(stats, texture, current_role)
	
	EventBus.notification_requested.emit("Дрон скомпилирован и развернут!", false)
	
	# Update cost for next drone
	_update_cost()
	
	# Close modal
	_close()

func _calculate_stats() -> Dictionary:
	var counts = {1: 0, 2: 0, 3: 0, 4: 0}
	for p in pixels:
		if counts.has(p):
			counts[p] += 1
	
	return {
		"speed": 60.0 + counts[1] * 2.5,
		"armor": 10.0 + counts[2] * 1.5,
		"carry": 1 + int(counts[3] / 12),
		"damage": 2.0 + counts[4] * 0.4,
		"role": current_role,
		"pixels": pixels.duplicate(),
	}

func _show_modal() -> void:
	popup_centered()

func _close() -> void:
	hide()

func _on_CloseButton_pressed() -> void:
	_close()

func get_save_data() -> Dictionary:
	return {
		"pixels": pixels,
		"current_color": current_color,
		"current_role": current_role,
	}