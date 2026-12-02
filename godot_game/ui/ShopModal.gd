extends Window
class_name ShopModal

@onready var title_label: Label = $VBoxContainer/TitleLabel
@onready var content_vbox: VBoxContainer = $VBoxContainer/ScrollContainer/ContentVBox

func _ready() -> void:
	title_label.text = "СЕЛЬПО"
	_populate()

func _populate() -> void:
	for child in content_vbox.get_children():
		child.queue_free()
	
	var credits = GameState.credits
	var crop = GameState.corn
	var seeds = GameState.seeds
	
	var info = Label.new()
	info.text = "Кредиты: %d   ·   Урожай: %d   ·   Семена: %d" % [credits, crop, seeds]
	info.add_theme_font_size_override("font_size", 14)
	info.add_theme_color_override("font_color", Color("c3dce3"))
	content_vbox.add_child(info)
	
	# Sell all crop
	var sell_btn = _create_button("Продать весь урожай (5 кр за штуку)", func():
		if GameState.corn <= 0:
			EventBus.notification_requested.emit("Урожая пока нет", true)
		else:
			var earned = GameState.corn * 5
			GameState.add_credits(earned)
			GameState.corn = 0
			EventBus.notification_requested.emit("Продано %d кукурузы за %d кредитов" % [GameState.corn, earned], false)
		_populate()
	)
	content_vbox.add_child(sell_btn)
	
	# Buy 5 seeds
	var buy_seeds_btn = _create_button("Купить 5 семян — 10 кр", func():
		if GameState.spend_credits(10):
			GameState.add_corn(0)  # Just to trigger signal
			GameState.seeds += 5
			EventBus.resources_changed.emit(GameState.credits, GameState.corn, GameState.patches, GameState.chips, GameState.seeds)
			EventBus.notification_requested.emit("Куплено 5 семян", false)
		else:
			EventBus.notification_requested.emit("Не хватает кредитов", true)
		_populate()
	)
	content_vbox.add_child(buy_seeds_btn)
	
	# Buy helper drone (legacy)
	var helper_btn = _create_button("Нанять помощника-дрона — 12 кр", func():
		if GameState.drones_owned > 0:
			EventBus.notification_requested.emit("Помощник уже нанят", true)
		elif GameState.spend_credits(12):
			GameState.drones_owned += 1
			EventBus.notification_requested.emit("Помощник нанят: раз в 3 секунды сажает или собирает кукурузу", false)
		else:
			EventBus.notification_requested.emit("Не хватает кредитов", true)
		_populate()
	)
	content_vbox.add_child(helper_btn)
	
	# Upgrade home
	var home_btn = _create_button("Улучшить дом — 10 кр", func():
		if GameState.house_max_hp > 100.0:
			EventBus.notification_requested.emit("Дом уже улучшен", true)
		elif GameState.spend_credits(10):
			GameState.house_max_hp = 150.0
			GameState.house_hp = GameState.house_max_hp
			EventBus.house_hp_changed.emit(GameState.house_hp, GameState.house_max_hp)
			EventBus.notification_requested.emit("Дом улучшен: максимум прочности вырос до 150", false)
		else:
			EventBus.notification_requested.emit("Не хватает кредитов", true)
		_populate()
	)
	content_vbox.add_child(home_btn)
	
	# Repair modules
	var repair_btn = _create_button("Починить модули ГГ (50 ед.) — 20 кр", func():
		if GameState.spend_credits(20):
			GameState.repair_module("cpu", 50.0)
			GameState.repair_module("gpu", 50.0)
			GameState.repair_module("power", 50.0)
			EventBus.notification_requested.emit("Модули отремонтированы на 50 ед.", false)
		else:
			EventBus.notification_requested.emit("Не хватает кредитов", true)
		_populate()
	)
	content_vbox.add_child(repair_btn)
	
	# Close
	var close_btn = _create_button("Назад", func(): hide())
	content_vbox.add_child(close_btn)

func _create_button(text: String, callback: Callable) -> Button:
	var btn = Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(0, 40)
	btn.pressed.connect(callback)
	return btn