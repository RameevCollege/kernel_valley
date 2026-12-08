extends CanvasLayer
class_name HUD

const KERNEL_THEME := preload("res://assets/ui/kernel_theme.tres")

var hud_root: Control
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
var toast_panel: PanelContainer
var message_label: Label
var quest_log: PanelContainer
var quest_toggle_btn: Button
var quest_log_content: VBoxContainer
var minimap_panel: PanelContainer
var minimap: TextureRect

var tool_buttons: Array[Button] = []
var action_buttons: Array[Button] = []
var selected_tool: int = 0
var _toast_seq: int = 0
var _quest_collapsed: bool = false
var _minimap_timer: float = 0.0

const TOOLS: Array[String] = ["Рука", "Конвейер (R)", "Турель", "Оружие", "Снести", "Завод", "Антивирус"]
const ACTIONS: Array[Dictionary] = [
	{"text": "B Магазин", "action": "shop"},
	{"text": "L Земля", "action": "land"},
	{"text": "E Здания", "action": "buildings"},
	{"text": "H Помощь", "action": "help"},
	{"text": "⏸ Пауза", "action": "pause"},
]

const BIOME_NAMES: Array[String] = ["Кибер-деревня", "Пустыня", "Тундра", "Болото"]
const HERO_NAMES: Array[String] = ["Курьер", "Бастион", "Дронолог", "Хакер"]
const WEAPON_NAMES: Array[String] = ["Бластер", "Дробовик", "Лазер", "Сабля", "Рельсотрон", "Оружие биома"]

func _ready() -> void:
	_build_ui()
	_setup_tool_buttons()
	_setup_action_buttons()
	_connect_signals()
	_update_all()

func _process(delta: float) -> void:
	_minimap_timer += delta
	if _minimap_timer >= 0.5:
		_minimap_timer = 0.0
		_update_minimap()
		_on_phase_changed(GameState.phase, GameState.day, GameState.wave)

func _unhandled_input(event: InputEvent) -> void:
	for i in range(TOOLS.size()):
		if event.is_action_pressed("tool_%d" % (i + 1)):
			_on_tool_selected(i)
			break

func _build_ui() -> void:
	hud_root = Control.new()
	hud_root.name = "HUDRoot"
	hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.theme = KERNEL_THEME
	add_child(hud_root)

	# Top bar (1280px wide minus 12px margins, 72px tall)
	var top_panel := PanelContainer.new()
	top_panel.name = "TopPanel"
	top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_panel.offset_left = 12
	top_panel.offset_top = 8
	top_panel.offset_right = -12
	top_panel.offset_bottom = 80
	hud_root.add_child(top_panel)

	var top_hbox := HBoxContainer.new()
	top_hbox.name = "TopHBox"
	top_hbox.add_theme_constant_override("separation", 18)
	top_panel.add_child(top_hbox)

	# Resources (compact 3x2 grid so all 5 items fit cleanly in 72px height)
	var resources_grid := GridContainer.new()
	resources_grid.name = "ResourcesPanel"
	resources_grid.columns = 3
	resources_grid.add_theme_constant_override("h_separation", 12)
	resources_grid.add_theme_constant_override("v_separation", 2)
	resources_grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_hbox.add_child(resources_grid)

	credits_label = _create_label("💰 45", 14, Color("EFFE74"))
	resources_grid.add_child(credits_label)

	corn_label = _create_label("🌽 0", 14, Color("f2b34e"))
	resources_grid.add_child(corn_label)

	patches_label = _create_label("🔧 0", 14, Color("64e9f4"))
	resources_grid.add_child(patches_label)

	chips_label = _create_label("⚡ 0", 14, Color("f3449a"))
	resources_grid.add_child(chips_label)

	seeds_label = _create_label("🌱 8", 14, Color("4ade80"))
	resources_grid.add_child(seeds_label)

	# Day / Wave / Biome / Hero / Weapon
	var status_panel := VBoxContainer.new()
	status_panel.name = "StatusPanel"
	status_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status_panel.add_theme_constant_override("separation", 2)
	top_hbox.add_child(status_panel)

	phase_label = _create_label("ДЕНЬ 1 · до волны 1: 95 с", 15, Color("dbf8fc"))
	status_panel.add_child(phase_label)

	biome_hero_weapon_label = _create_label("Кибер-деревня | Курьер | Бластер", 13, Color("96b8c5"))
	status_panel.add_child(biome_hero_weapon_label)

	# CPU / GPU / Power Modules
	var modules_grid := GridContainer.new()
	modules_grid.name = "ModulesPanel"
	modules_grid.columns = 2
	modules_grid.add_theme_constant_override("h_separation", 6)
	modules_grid.add_theme_constant_override("v_separation", 2)
	modules_grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_hbox.add_child(modules_grid)

	modules_grid.add_child(_create_label("CPU", 11, Color("7199F1")))
	cpu_bar = _create_module_bar("CPUBar", Color("7199F1"))
	modules_grid.add_child(cpu_bar)

	modules_grid.add_child(_create_label("GPU", 11, Color("f3449a")))
	gpu_bar = _create_module_bar("GPUBar", Color("f3449a"))
	modules_grid.add_child(gpu_bar)

	modules_grid.add_child(_create_label("PWR", 11, Color("e0a852")))
	power_bar = _create_module_bar("PowerBar", Color("e0a852"))
	modules_grid.add_child(power_bar)

	# HP / House HP
	var hp_vbox := VBoxContainer.new()
	hp_vbox.name = "HPPanel"
	hp_vbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_vbox.add_theme_constant_override("separation", 2)
	top_hbox.add_child(hp_vbox)

	player_hp_label = _create_label("♥ 100/100", 14, Color("f3449a"))
	hp_vbox.add_child(player_hp_label)

	house_hp_label = _create_label("🏠 100/100", 14, Color("64e9f4"))
	hp_vbox.add_child(house_hp_label)

	# Bottom hotbar (1-6 + actions)
	var bottom_panel := PanelContainer.new()
	bottom_panel.name = "BottomPanel"
	bottom_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_panel.offset_left = 12
	bottom_panel.offset_top = -62
	bottom_panel.offset_right = -12
	bottom_panel.offset_bottom = -8
	hud_root.add_child(bottom_panel)

	var bottom_hbox := HBoxContainer.new()
	bottom_hbox.name = "BottomHBox"
	bottom_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom_hbox.add_theme_constant_override("separation", 12)
	bottom_panel.add_child(bottom_hbox)

	tool_buttons_hbox = HBoxContainer.new()
	tool_buttons_hbox.name = "ToolButtons"
	tool_buttons_hbox.add_theme_constant_override("separation", 6)
	bottom_hbox.add_child(tool_buttons_hbox)

	var sep := VSeparator.new()
	bottom_hbox.add_child(sep)

	action_buttons_hbox = HBoxContainer.new()
	action_buttons_hbox.name = "ActionButtons"
	action_buttons_hbox.add_theme_constant_override("separation", 6)
	bottom_hbox.add_child(action_buttons_hbox)

	# Toast Notification (top-center below TopPanel)
	toast_panel = PanelContainer.new()
	toast_panel.name = "ToastPanel"
	toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_panel.offset_left = -300
	toast_panel.offset_top = 88
	toast_panel.offset_right = 300
	toast_panel.offset_bottom = 132
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.visible = false
	hud_root.add_child(toast_panel)

	message_label = Label.new()
	message_label.name = "MessageLabel"
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message_label.add_theme_font_size_override("font_size", 16)
	message_label.add_theme_color_override("font_color", Color("EFFE74"))
	message_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.add_child(message_label)

	# Collapsible Quest Log (top-right below TopPanel)
	quest_log = PanelContainer.new()
	quest_log.name = "QuestLog"
	quest_log.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	quest_log.offset_left = -290
	quest_log.offset_top = 88
	quest_log.offset_right = -12
	quest_log.offset_bottom = 270
	hud_root.add_child(quest_log)

	var quest_vbox := VBoxContainer.new()
	quest_vbox.name = "QuestVBox"
	quest_vbox.add_theme_constant_override("separation", 6)
	quest_log.add_child(quest_vbox)

	var quest_header := HBoxContainer.new()
	quest_vbox.add_child(quest_header)

	var quest_log_title := _create_label("ЖУРНАЛ КВЕСТОВ", 14, Color("7199F1"))
	quest_log_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quest_header.add_child(quest_log_title)

	quest_toggle_btn = Button.new()
	quest_toggle_btn.text = "▾"
	quest_toggle_btn.custom_minimum_size = Vector2(28, 24)
	quest_toggle_btn.focus_mode = Control.FOCUS_NONE
	quest_toggle_btn.pressed.connect(_toggle_quest_log)
	quest_header.add_child(quest_toggle_btn)

	quest_log_content = VBoxContainer.new()
	quest_log_content.name = "QuestLogContent"
	quest_log_content.add_theme_constant_override("separation", 4)
	quest_vbox.add_child(quest_log_content)

	# Minimap (bottom-right above BottomPanel)
	minimap_panel = PanelContainer.new()
	minimap_panel.name = "MinimapPanel"
	minimap_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	minimap_panel.offset_left = -204
	minimap_panel.offset_top = -210
	minimap_panel.offset_right = -12
	minimap_panel.offset_bottom = -70
	hud_root.add_child(minimap_panel)

	var minimap_vbox := VBoxContainer.new()
	minimap_vbox.add_theme_constant_override("separation", 4)
	minimap_panel.add_child(minimap_vbox)

	var map_title := _create_label("КАРТА УЧАСТКОВ", 12, Color("7199F1"))
	map_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	minimap_vbox.add_child(map_title)

	minimap = TextureRect.new()
	minimap.name = "Minimap"
	minimap.custom_minimum_size = Vector2(168, 96)
	minimap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	minimap.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	minimap.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	minimap_vbox.add_child(minimap)

func _create_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _create_module_bar(bar_name: String, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.name = bar_name
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(96, 13)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_set_bar_style(bar, color)
	return bar

func _setup_tool_buttons() -> void:
	for i in range(TOOLS.size()):
		var btn := Button.new()
		btn.text = "%d %s" % [i + 1, TOOLS[i]]
		btn.focus_mode = Control.FOCUS_NONE
		btn.toggle_mode = true
		btn.button_pressed = (i == 0)
		btn.pressed.connect(_on_tool_selected.bind(i))
		tool_buttons_hbox.add_child(btn)
		tool_buttons.append(btn)

func _setup_action_buttons() -> void:
	for action in ACTIONS:
		var btn := Button.new()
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
	EventBus.biome_changed.connect(func(_idx: int): _update_status_line())
	EventBus.quest_updated.connect(func(_id: String, _s: int): _update_quest_log())
	EventBus.quest_started.connect(func(_id: String): _update_quest_log())
	EventBus.quest_completed.connect(func(_id: String, _r: Dictionary): _update_quest_log())

func _set_bar_style(bar: ProgressBar, color: Color) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("fill", style)

func _update_all() -> void:
	_on_resources_changed(GameState.credits, GameState.corn, GameState.patches, GameState.chips, GameState.seeds)
	_on_modules_changed(GameState.cpu_hp, GameState.gpu_hp, GameState.power_hp)
	_on_player_hp_changed(GameState.player_hp, GameState.player_max_hp)
	_on_house_hp_changed(GameState.house_hp, GameState.house_max_hp)
	_on_phase_changed(GameState.phase, GameState.day, GameState.wave)
	_update_status_line()
	_update_quest_log()
	_update_minimap()

func _update_status_line() -> void:
	var b_name: String = BIOME_NAMES[clampi(GameState.biome_index, 0, BIOME_NAMES.size() - 1)]
	var h_name: String = HERO_NAMES[clampi(GameState.hero_class, 0, HERO_NAMES.size() - 1)]
	var w_name: String = WEAPON_NAMES[clampi(GameState.weapon_index, 0, WEAPON_NAMES.size() - 1)]
	biome_hero_weapon_label.text = "%s | %s | %s" % [b_name, h_name, w_name]

func _toggle_quest_log() -> void:
	_quest_collapsed = not _quest_collapsed
	quest_log_content.visible = not _quest_collapsed
	quest_toggle_btn.text = "▸" if _quest_collapsed else "▾"
	quest_log.offset_bottom = 132 if _quest_collapsed else 270

func _update_quest_log() -> void:
	for child in quest_log_content.get_children():
		child.queue_free()

	var items: Array[String] = [
		"• Терминалы: %d/3" % mini(GameState.solved_terminals.size(), 3),
		"• Баги: %d/3 | Дроны: %d" % [mini(GameState.killed, 3), GameState.drones_owned],
		"• Дом: %s" % ("Улучшен" if GameState.house_max_hp > 100.0 else "Базовый"),
		"• Волны: %d/10" % GameState.wave,
	]
	if GameState.quest_generator_done:
		items.append("• Генератор: Готово (x2)")
	elif GameState.quest_generator_started:
		items.append("• Генератор: 2 патча + 5 кр")

	for line in items:
		var lbl := _create_label(line, 12, Color("c3dce3"))
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		quest_log_content.add_child(lbl)

func _update_minimap() -> void:
	if minimap == null:
		return
	var img := Image.create(60, 40, false, Image.FORMAT_RGBA8)
	for p in range(8):
		var px := (p % 4) * 15
		var py := (p / 4) * 20
		var owned := p < GameState.unlocked_plots.size() and GameState.unlocked_plots[p]
		var col := Color("2149A1") if owned else Color("0d1626")
		for y in range(py, py + 20):
			for x in range(px, px + 15):
				var is_border := (x == px or y == py or x == px + 14 or y == py + 19)
				img.set_pixel(x, y, Color("7199F1") if (owned and is_border) else (Color("1e293b") if is_border else col))
	# House marker (plot 0 center-top)
	img.set_pixel(4, 4, Color("4ade80"))
	img.set_pixel(5, 4, Color("4ade80"))
	# Player marker
	var p_cell := Vector2i(
		clampi(int(GameState.player_position.x), 0, 59),
		clampi(int(GameState.player_position.y), 0, 39)
	)
	img.set_pixel(p_cell.x, p_cell.y, Color("EFFE74"))
	minimap.texture = ImageTexture.create_from_image(img)

func _on_tool_selected(index: int) -> void:
	if index == 5:
		_show_buildings()
		return
	selected_tool = index
	for i in range(tool_buttons.size()):
		tool_buttons[i].button_pressed = (i == index)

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
	_update_quest_log()

func _on_modules_changed(cpu: float, gpu: float, power: float) -> void:
	cpu_bar.value = cpu
	gpu_bar.value = gpu
	power_bar.value = power

	_set_bar_style(cpu_bar, Color("7199F1") if cpu >= 50.0 else Color("f3449a"))
	_set_bar_style(gpu_bar, Color("4ade80") if gpu >= 50.0 else Color("f3449a"))
	_set_bar_style(power_bar, Color("e0a852") if power >= 50.0 else Color("f3449a"))

func _on_player_hp_changed(current: float, max_hp: float) -> void:
	player_hp_label.text = "♥ %d/%d" % [int(current), int(max_hp)]

func _on_house_hp_changed(current: float, max_hp: float) -> void:
	house_hp_label.text = "🏠 %d/%d" % [int(current), int(max_hp)]
	_update_quest_log()

func _on_phase_changed(phase: String, day: int, wave: int) -> void:
	var phase_text := "ДЕНЬ" if phase == "day" else "НОЧЬ (ВОЛНА %d)" % wave
	phase_label.text = "%s %d · до волны %d: %.0f с" % [phase_text, day, wave + 1, GameState.phase_time]
	_update_status_line()

func _show_message(text: String, is_warning: bool) -> void:
	_toast_seq += 1
	var my_seq := _toast_seq
	message_label.text = text
	message_label.add_theme_color_override("font_color", Color("f3449a") if is_warning else Color("EFFE74"))
	toast_panel.visible = true
	await get_tree().create_timer(3.0).timeout
	if is_inside_tree() and _toast_seq == my_seq:
		toast_panel.visible = false

func _show_shop() -> void:
	var shop_scene := preload("res://ui/ShopModal.tscn")
	var shop := shop_scene.instantiate()
	get_tree().get_root().add_child(shop)
	shop.popup_centered()

func _show_land() -> void:
	var land_scene := preload("res://ui/LandModal.tscn")
	var land := land_scene.instantiate()
	get_tree().get_root().add_child(land)
	land.popup_centered()

func _show_buildings() -> void:
	var build_scene := preload("res://ui/BuildingModal.tscn")
	var build := build_scene.instantiate()
	get_tree().get_root().add_child(build)
	build.popup_centered()

func _show_help() -> void:
	var help_scene := preload("res://ui/HelpModal.tscn")
	var help := help_scene.instantiate()
	get_tree().get_root().add_child(help)
	help.popup_centered()

func _toggle_pause() -> void:
	var pause_scene := preload("res://ui/PauseModal.tscn")
	var pause := pause_scene.instantiate()
	get_tree().get_root().add_child(pause)
	pause.popup_centered()
