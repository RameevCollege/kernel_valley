extends Window
class_name BuildingModal

const KERNEL_THEME := preload("res://assets/ui/kernel_theme.tres")

@onready var title_label: Label = $VBoxContainer/TitleLabel
@onready var content_vbox: VBoxContainer = $VBoxContainer/ScrollContainer/ContentVBox

func _ready() -> void:
	title_label.text = "ПОСТРОЙКИ И УЛУЧШЕНИЯ"
	close_requested.connect(_close_modal)
	_populate()

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_close_modal()
		get_viewport().set_input_as_handled()

func _close_modal() -> void:
	hide()
	queue_free()

func _create_subdialog(dialog_title: String, dialog_size: Vector2i = Vector2i(540, 440)) -> Array:
	var dialog := Window.new()
	dialog.title = dialog_title
	dialog.size = dialog_size
	dialog.exclusive = true
	dialog.theme = KERNEL_THEME
	dialog.close_requested.connect(func(): dialog.hide(); dialog.queue_free())
	add_child(dialog)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 12
	scroll.offset_top = 12
	scroll.offset_right = -12
	scroll.offset_bottom = -12
	dialog.add_child(scroll)

	var sub_vbox := VBoxContainer.new()
	sub_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub_vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(sub_vbox)

	return [dialog, sub_vbox]

func _populate() -> void:
	for child in content_vbox.get_children():
		child.queue_free()
	
	var info = Label.new()
	info.text = "Одно здание на каждом купленном участке. Текущие кредиты: %d" % GameState.credits
	info.add_theme_font_size_override("font_size", 14)
	info.add_theme_color_override("font_color", Color("c3dce3"))
	content_vbox.add_child(info)
	
	# Building construction
	var build_btn = _create_button("Строительство", func(): _select_plot())
	content_vbox.add_child(build_btn)
	
	# Existing buildings
	var building_names = ["Таверна", "Оружейная", "Лавка семян", "Лаборатория", "Мастерская", "Майнер", "Башня"]
	
	for i in range(7):
		if GameState.plot_buildings.has(i):
			var btn = _create_button("%s" % building_names[i], func(idx=i): _open_building(idx))
			content_vbox.add_child(btn)
	
	var note = Label.new()
	note.text = "Майнер приносит 30 кредитов после волны, башня стреляет по врагам."
	note.add_theme_font_size_override("font_size", 12)
	note.add_theme_color_override("font_color", Color("96b8c5"))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content_vbox.add_child(note)
	
	var close_btn = _create_button("Закрыть", _close_modal)
	content_vbox.add_child(close_btn)

func _select_plot() -> void:
	var res := _create_subdialog("СТРОИТЕЛЬСТВО", Vector2i(500, 420))
	var dialog: Window = res[0]
	var vbox: VBoxContainer = res[1]
	
	var label = Label.new()
	label.text = "Выбери открытый участок без здания"
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color("c3dce3"))
	vbox.add_child(label)
	
	for i in range(8):
		if GameState.unlocked_plots[i] and GameState.plot_buildings[i] < 0:
			var btn = _create_button("Участок %d" % (i + 1), func(idx=i): _select_building_type(idx, dialog))
			vbox.add_child(btn)
	
	var cancel_btn = _create_button("Назад", func(): dialog.hide(); dialog.queue_free())
	vbox.add_child(cancel_btn)
	
	dialog.popup_centered()

func _select_building_type(plot_id: int, parent_dialog: Window) -> void:
	parent_dialog.hide()
	parent_dialog.queue_free()
	
	var res := _create_subdialog("УЧАСТОК %d" % (plot_id + 1), Vector2i(520, 440))
	var dialog: Window = res[0]
	var vbox: VBoxContainer = res[1]
	
	var label = Label.new()
	label.text = "Выбери здание. Кредиты: %d" % GameState.credits
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color("c3dce3"))
	vbox.add_child(label)
	
	var building_names = ["Таверна", "Оружейная", "Лавка семян", "Лаборатория", "Мастерская", "Майнер", "Башня"]
	var building_costs = [250, 200, 180, 400, 300, 350, 500]
	
	for i in range(7):
		if GameState.plot_buildings.has(i):
			continue
		
		var cost = building_costs[i]
		var btn = _create_button("%s — %d кр" % [building_names[i], cost], func(idx=i): _build_on_plot(plot_id, idx, dialog))
		if GameState.credits < cost:
			btn.disabled = true
		vbox.add_child(btn)
	
	var cancel_btn = _create_button("Назад", func(): dialog.hide())
	vbox.add_child(cancel_btn)
	
	dialog.popup_centered()

func _build_on_plot(plot_id: int, building_type: int, dialog: Window) -> void:
	if GameState.plot_buildings.has(building_type):
		EventBus.notification_requested.emit("Такое здание уже есть", true)
		return
	
	var building_costs = [250, 200, 180, 400, 300, 350, 500]
	var cost = building_costs[building_type]
	
	if not GameState.spend_credits(cost):
		EventBus.notification_requested.emit("Не хватает кредитов", true)
		return
	
	GameState.plot_buildings[plot_id] = building_type
	EventBus.notification_requested.emit("Построено: %s" % ["Таверна", "Оружейная", "Лавка семян", "Лаборатория", "Мастерская", "Майнер", "Башня"][building_type], false)
	
	dialog.hide()
	dialog.queue_free()
	_close_modal()

func _open_building(building_index: int) -> void:
	var building_names = ["Таверна", "Оружейная", "Лавка семян", "Лаборатория", "Мастерская", "Майнер", "Башня"]
	
	match building_index:
		0: _open_tavern()
		1: _open_armory()
		2: _open_seed_shop()
		3: _open_lab()
		4: _open_workshop()
		5: _open_miner()
		6: _open_tower()

func _open_tavern() -> void:
	var res := _create_subdialog("ТАВЕРНА", Vector2i(560, 440))
	var dialog: Window = res[0]
	var vbox: VBoxContainer = res[1]
	
	var label = Label.new()
	label.text = "Кредиты: %d · Shift применяет способность героя" % GameState.credits
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color("c3dce3"))
	vbox.add_child(label)
	
	var hero_names = ["Курьер", "Бастион", "Дронолог", "Хакер"]
	var hero_costs = [0, 1500, 5000, 15000]
	var hero_descs = [
		"Скорость 3.5, способность: РЫВОК (Shift)",
		"Скорость 2.8, +85% брони, способность: ЩИТ (Shift)",
		"Скорость 3.5, дроны +50% урона, способность: УСИЛЕНИЕ ДРОНОВ (Shift)",
		"Скорость 3.5, враги -30% скорости, способность: ЗАМЕДЛЕНИЕ (Shift)",
	]
	
	for i in range(4):
		var owned = GameState.hero_owned.has(i)
		var desc = "выбрать" if owned else "%d кр" % hero_costs[i]
		
		var btn = _create_button("%s — %s\n%s" % [hero_names[i], desc, hero_descs[i]], func(idx=i): _select_hero(idx, dialog))
		btn.custom_minimum_size = Vector2(0, 60)
		if not owned and GameState.credits < hero_costs[i]:
			btn.disabled = true
		vbox.add_child(btn)
	
	var cancel_btn = _create_button("Назад", func(): dialog.hide())
	vbox.add_child(cancel_btn)
	
	dialog.popup_centered()

func _select_hero(hero_id: int, dialog: Window) -> void:
	var hero_costs = [0, 1500, 5000, 15000]
	
	if not GameState.hero_owned.has(hero_id):
		if not GameState.spend_credits(hero_costs[hero_id]):
			EventBus.notification_requested.emit("Не хватает кредитов", true)
			return
		GameState.hero_owned.append(hero_id)
	
	GameState.hero_class = hero_id
	EventBus.notification_requested.emit("Герой: %s" % ["Курьер", "Бастион", "Дронолог", "Хакер"][hero_id], false)
	dialog.hide()

func _open_armory() -> void:
	var res := _create_subdialog("ОРУЖЕЙНАЯ", Vector2i(520, 420))
	var dialog: Window = res[0]
	var vbox: VBoxContainer = res[1]
	
	var label = Label.new()
	label.text = "Кредиты: %d · Q переключает оружие" % GameState.credits
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color("c3dce3"))
	vbox.add_child(label)
	
	var weapon_names = ["Бластер", "Дробовик", "Лазер", "Сабля", "Рельсотрон"]
	var weapon_costs = [0, 250, 400, 500, 700]
	
	for i in range(5):
		var owned = GameState.weapons_owned.has(i)
		var desc = "выбрать" if owned else "%d кр" % weapon_costs[i]
		
		var btn = _create_button("%s — %s" % [weapon_names[i], desc], func(idx=i): _select_weapon(idx, dialog))
		if not owned and GameState.credits < weapon_costs[i]:
			btn.disabled = true
		vbox.add_child(btn)
	
	var cancel_btn = _create_button("Назад", func(): dialog.hide())
	vbox.add_child(cancel_btn)
	
	dialog.popup_centered()

func _select_weapon(weapon_id: int, dialog: Window) -> void:
	var weapon_costs = [0, 250, 400, 500, 700]
	
	if not GameState.weapons_owned.has(weapon_id):
		if not GameState.spend_credits(weapon_costs[weapon_id]):
			EventBus.notification_requested.emit("Не хватает кредитов", true)
			return
		GameState.weapons_owned.append(weapon_id)
	
	GameState.weapon_index = weapon_id
	EventBus.notification_requested.emit("Оружие: %s" % ["Бластер", "Дробовик", "Лазер", "Сабля", "Рельсотрон"][weapon_id], false)
	dialog.hide()

func _open_seed_shop() -> void:
	# Open shop modal
	var shop_scene = preload("res://ui/ShopModal.tscn")
	var shop = shop_scene.instantiate()
	get_tree().get_root().add_child(shop)
	shop.popup_centered()
	hide()

func _open_lab() -> void:
	var res := _create_subdialog("ЛАБОРАТОРИЯ", Vector2i(520, 320))
	var dialog: Window = res[0]
	var vbox: VBoxContainer = res[1]
	
	var label = Label.new()
	label.text = "Исследование патчей и апгрейд модулей ГГ\nКредиты: %d" % GameState.credits
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color("c3dce3"))
	vbox.add_child(label)
	
	# Research patches
	var research_btn = _create_button("Исследовать патч (стоимость: 1 патч + 50 кр)", func():
		if GameState.patches < 1 or GameState.credits < 50:
			EventBus.notification_requested.emit("Недостаточно ресурсов", true)
			return
		GameState.spend_patches(1)
		GameState.spend_credits(50)
		# Unlock something
		EventBus.notification_requested.emit("Исследование завершено: разблокирован рецепт микросхем", false)
	)
	vbox.add_child(research_btn)
	
	var cancel_btn = _create_button("Назад", func(): dialog.hide())
	vbox.add_child(cancel_btn)
	
	dialog.popup_centered()

func _open_workshop() -> void:
	# Open drone painter
	EventBus.open_drone_painter.emit()
	_close_modal()

func _open_miner() -> void:
	EventBus.notification_requested.emit("Майнер пассивно приносит 30 кредитов после каждой волны", false)

func _open_tower() -> void:
	EventBus.notification_requested.emit("Башня автоматически стреляет по врагам в радиусе 8 тайлов", false)

func _create_button(text: String, callback: Callable) -> Button:
	var btn = Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(0, 40)
	btn.pressed.connect(callback)
	return btn