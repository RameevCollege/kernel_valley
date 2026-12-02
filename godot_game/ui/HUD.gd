extends CanvasLayer
class_name HUD

var credits_label: Label
var corn_label: Label
var patches_label: Label
var chips_label: Label
var seeds_label: Label
var phase_label: Label
var biome_hero_weapon_label: Label
var cpu_bar: ProgressBar
var gpu_bar: ProgressBar
var power_bar: ProgressBar
var player_hp_label: Label
var house_hp_label: Label
var tool_buttons_hbox: HBoxContainer
var action_buttons_hbox: HBoxContainer
var message_label: Label
var quest_log: PanelContainer
var quest_log_content: VBoxContainer
var minimap: TextureRect

var tool_buttons: Array[Button] = []
var action_buttons: Array[Button] = []
var selected_tool: int = 0

const TOOLS: Array[String] = ["Рука", "Конвейер", "Турель", "Выстрел", "Снести"]
const ACTIONS: Array[Dictionary] = [
	{"text": "B Магазин", "action": "shop"},
	{"text": "L Земля", "action": "land"},
	{"text": "E Здания", "action": "buildings"},
	{"text": "H Помощь", "action": "help"},
	{"text": "⏸ Пауза", "action": "pause"},
]

func _ready() -> void:
	_build_ui()
	_setup_tool_buttons()
	_setup_action_buttons()
	_connect_signals()
	_update_all()
	
	# Initialize module bars
	_set_bar_style(cpu_bar, Color("7199F1"))
	_set_bar_style(gpu_bar, Color("f3449a"))
	_set_bar_style(power_bar, Color("e0a852"))

func _build_ui() -> void:
	# Top panel
	var top_panel = PanelContainer.new()
	top_panel.name = "TopPanel"
	top_panel.layout_mode = 2
	top_panel.anchors_preset = 9
	top_panel.offset_left = 12
	top_panel.offset_top = 10
	top_panel.offset_right = 12
	top_panel.offset_bottom = 80
	add_child(top_panel)
	
	var top_hbox = HBoxContainer.new()
	top_hbox.name = "TopHBox"
	top_hbox.add_theme_constant_override("separation", 16)
	top_panel.add_child(top_hbox)
	
	# Resources panel
	var resources_panel = VBoxContainer.new()
	resources_panel.name = "ResourcesPanel"
	resources_panel.size_flags_horizontal = 3
	top_hbox.add_child(resources_panel)
	
	credits_label = _create_label("💰 45", 16, Color("e0a852"))
	resources_panel.add_child(credits_label)
	
	corn_label = _create_label("🌽 0", 14, Color("f2b34e"))
	resources_panel.add_child(corn_label)
	
	patches_label = _create_label("🔧 0", 14, Color("64e9f4"))
	resources_panel.add_child(patches_label)
	
	chips_label = _create_label("⚡ 0", 14, Color("f3449a"))
	resources_panel.add_child(chips_label)
	
	seeds_label = _create_label("🌱 8", 14, Color("4ade80"))
	resources_panel.add_child(seeds_label)
	
	# Status panel
	var status_panel = VBoxContainer.new()
	status_panel.name = "StatusPanel"
	status_panel.size_flags_horizontal = 3
	top_hbox.add_child(status_panel)
	
	phase_label = _create_label("ДЕНЬ 1 · до волны 1: 95 с", 16, Color("dbf8fc"))
	status_panel.add_child(phase_label)
	
	biome_hero_weapon_label = _create_label("Кибер-деревня | Курьер | Бластер", 13, Color("96b8c5"))
	status_panel.add_child(biome_hero_weapon_label)
	
	# Modules panel
	var modules_panel = VBoxContainer.new()
	modules_panel.name = "ModulesPanel"
	modules_panel.size_flags_horizontal = 3
	top_hbox.add_child(modules_panel)
	
	var module_title = _create_label("МОДУЛИ ГГ", 12, Color("64ecff"))
	modules_panel.add_child(module_title)
	
	cpu_bar = ProgressBar.new()
	cpu_bar.name = "CPUBar"
	cpu_bar.min_value = 0.0
	cpu_bar.max_value = 100.0
	cpu_bar.value = 100.0
	cpu_bar.size_flags_horizontal = 3
	modules_panel.add_child(cpu_bar)
	
	gpu_bar = ProgressBar.new()
	gpu_bar.name = "GPUBar"
	gpu_bar.min_value = 0.0
	gpu_bar.max_value = 100.0
	gpu_bar.value = 100.0
	gpu_bar.size_flags_horizontal = 3
	modules_panel.add_child(gpu_bar)
	
	power_bar = ProgressBar.new()
	power_bar.name = "PowerBar"
	power_bar.min_value = 0.0
	power_bar.max_value = 100.0
	power_bar.value = 100.0
	power_bar.size_flags_horizontal = 3
	modules_panel.add_child(power_bar)
	
	# HP panel
	var hp_hbox = HBoxContainer.new()
	hp_hbox.name = "HPanel"
	top_hbox.add_child(hp_hbox)
	
	player_hp_label = _create_label("♥ 100/100", 14, Color("f3449a"))
	hp_hbox.add_child(player_hp_label)
	
	house_hp_label = _create_label("🏠 100/100", 14, Color("64e9f4"))
	hp_hbox.add_child(house_hp_label)
	
	# Bottom panel
	var bottom_panel = PanelContainer.new()
	bottom_panel.name = "BottomPanel"
	bottom_panel.layout_mode = 2
	bottom_panel.anchors_preset = 12
	bottom_panel.offset_left = 12
	bottom_panel.offset_top = 630
	bottom_panel.offset_right = 12
	bottom_panel.offset_bottom = 10
	add_child(bottom_panel)
	
	var bottom_hbox = HBoxContainer.new()
	bottom_hbox.name = "BottomHBox"
	bottom_hbox.add_theme_constant_override("separation", 8)
	bottom_panel.add_child(bottom_hbox)
	
	tool_buttons_hbox = HBoxContainer.new()
	tool_buttons_hbox.name = "ToolButtons"
	bottom_hbox.add_child(tool_buttons_hbox)
	
	action_buttons_hbox = HBoxContainer.new()
	action_buttons_hbox.name = "ActionButtons"
	bottom_hbox.add_child(action_buttons_hbox)
	
	# Message label
	message_label = Label.new()
	message_label.name = "MessageLabel"
	message_label.layout_mode = 2
	message_label.anchors_preset = 9
	message_label.offset_left = 300
	message_label.offset_top = 100
	message_label.offset_right = 980
	message_label.offset_bottom = 150
	message_label.horizontal_alignment = 1
	message_label.add_theme_font_size_override("font_size", 22)
	message_label.add_theme_color_override("font_color", Color("f8dc6c"))
	message_label.add_theme_color_override("font_outline_color", Color("000000"))
	message_label.add_theme_constant_override("outline_size", 5)
	message_label.mouse_filter = 2
	add_child(message_label)
	
	# Quest log
	quest_log = PanelContainer.new()
	quest_log.name = "QuestLog"
	quest_log.layout_mode = 2
	quest_log.anchors_preset = 10
	quest_log.offset_left = 1000
	quest_log.offset_top = 100
	quest_log.offset_right = 1270
	quest_log.offset_bottom = 500
	quest_log.visible = false
	add_child(quest_log)
	
	var quest_log_title = _create_label("ЖУРНАЛ КВЕСТОВ", 16, Color("64ecff"))
	quest_log.add_child(quest_log_title)
	
	quest_log_content = VBoxContainer.new()
	quest_log_content.name = "QuestLogContent"
	quest_log_content.add_theme_constant_override("separation", 8)
	quest_log.add_child(quest_log_content)
	
	# Minimap
	minimap = TextureRect.new()
	minimap.name = "Minimap"
	minimap.layout_mode = 2
	minimap.anchors_preset = 10
	minimap.offset_left = 1000
	minimap.offset_top = 520
	minimap.offset_right = 1270
	minimap.offset_bottom = 710
	minimap.expand_mode = 2
	minimap.stretch_mode = 1
	minimap.visible = false
	add_child(minimap)

func _create_label(text: String, font_size: int, color: Color) -> Label:
	var label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _setup_tool_buttons() -> void:
	for i in range(TOOLS.size()):
		var btn = Button.new()
		btn.text = "%d %s" % [i + 1, TOOLS[i]]
		btn.focus_mode = Control.FOCUS_NONE
		btn.toggle_mode = true
		btn.button_pressed = (i == 0)
		btn.pressed.connect(_on_tool_selected.bind(i))
		tool_buttons_hbox.add_child(btn)
		tool_buttons.append(btn)

func _setup_action_buttons() -> void:
	for action in ACTIONS:
		var btn = Button.new()
		btn.text = action["text"]
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(_on_action_pressed.bind(action["action"]))
		action_buttons_hbox.add_child(btn)
		action_buttons.append(btn)

func _connect_signals() -> void:
	EventBus.resources_changed.connect(_on_resources_changed)
	EventBus.player_modules_changed.connect(_on_modules_changed)
	EventBus.player_hp_changed.connect(_on_player_hp_changed)
	EventBus.house_hp_changed.connect(_on_house_hp_changed)
	EventBus.phase_changed.connect(_on_phase_changed)
	EventBus.notification_requested.connect(_show_message)

func _set_bar_style(bar: ProgressBar, color: Color) -> void:
	var style = StyleBoxFlat.new()
	style.bg_color = Color("0a131d")
	style.border_color = Color("2f6677")
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill", style)

func _update_all() -> void:
	_on_resources_changed(GameState.credits, GameState.corn, GameState.patches, GameState.chips, GameState.seeds)
	_on_modules_changed(GameState.cpu_hp, GameState.gpu_hp, GameState.power_hp)
	_on_player_hp_changed(GameState.player_hp, GameState.player_max_hp)
	_on_house_hp_changed(GameState.house_hp, GameState.house_max_hp)
	_on_phase_changed(GameState.phase, GameState.day, GameState.wave)

func _on_tool_selected(index: int) -> void:
	selected_tool = index
	for i in range(tool_buttons.size()):
		tool_buttons[i].button_pressed = (i == index)
	
	# Update player tool
	var player = get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("set_tool"):
		player.set_tool(index)

func _on_action_pressed(action: String) -> void:
	match action:
		"shop":
			_show_shop()
		"land":
			_show_land()
		"buildings":
			_show_buildings()
		"help":
			_show_help()
		"pause":
			_toggle_pause()

func _on_resources_changed(credits: int, corn: int, patches: int, chips: int, seeds: int) -> void:
	credits_label.text = "💰 %d" % credits
	corn_label.text = "🌽 %d" % corn
	patches_label.text = "🔧 %d" % patches
	chips_label.text = "⚡ %d" % chips
	seeds_label.text = "🌱 %d" % seeds

func _on_modules_changed(cpu: float, gpu: float, power: float) -> void:
	cpu_bar.value = cpu
	gpu_bar.value = gpu
	power_bar.value = power
	
	# Color bars based on health
	_set_bar_style(cpu_bar, Color("7199F1") if cpu >= 50 else Color("f3449a"))
	_set_bar_style(gpu_bar, Color("f3449a") if gpu >= 50 else Color("f3449a"))
	_set_bar_style(power_bar, Color("e0a852") if power >= 50 else Color("f3449a"))

func _on_player_hp_changed(current: float, max_hp: float) -> void:
	player_hp_label.text = "♥ %d/%d" % [int(current), int(max_hp)]

func _on_house_hp_changed(current: float, max_hp: float) -> void:
	house_hp_label.text = "🏠 %d/%d" % [int(current), int(max_hp)]

func _on_phase_changed(phase: String, day: int, wave: int) -> void:
	var phase_text = "ДЕНЬ" if phase == "day" else "НОЧЬ (ВОЛНА %d)" % wave
	phase_label.text = "%s %d · до волны %d: %.0f с" % [phase_text, day, wave + 1, GameState.phase_time]

func _show_message(text: String, is_warning: bool) -> void:
	message_label.text = text
	message_label.add_theme_color_override("font_color", Color("f3449a") if is_warning else Color("f8dc6c"))
	message_label.visible = true
	# Auto-hide after 3 seconds
	await get_tree().create_timer(3.0).timeout
	message_label.visible = false

func _show_shop() -> void:
	var shop_scene = preload("res://ui/ShopModal.tscn")
	var shop = shop_scene.instantiate()
	get_tree().get_root().add_child(shop)
	shop.popup_centered()

func _show_land() -> void:
	var land_scene = preload("res://ui/LandModal.tscn")
	var land = land_scene.instantiate()
	get_tree().get_root().add_child(land)
	land.popup_centered()

func _show_buildings() -> void:
	var build_scene = preload("res://ui/BuildingModal.tscn")
	var build = build_scene.instantiate()
	get_tree().get_root().add_child(build)
	build.popup_centered()

func _show_help() -> void:
	var help_scene = preload("res://ui/HelpModal.tscn")
	var help = help_scene.instantiate()
	get_tree().get_root().add_child(help)
	help.popup_centered()

func _toggle_pause() -> void:
	var pause_scene = preload("res://ui/PauseModal.tscn")
	var pause = pause_scene.instantiate()
	get_tree().get_root().add_child(pause)
	pause.popup_centered()