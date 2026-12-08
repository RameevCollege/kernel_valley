extends Window
class_name HelpModal

@onready var title_label: Label = $VBoxContainer/TitleLabel
@onready var content_vbox: VBoxContainer = $VBoxContainer/ScrollContainer/ContentVBox

func _ready() -> void:
	title_label.text = "УПРАВЛЕНИЕ И ЦЕЛЬ"
	close_requested.connect(_close_modal)
	_populate()

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_close_modal()
		get_viewport().set_input_as_handled()

func _close_modal() -> void:
	hide()
	queue_free()

func _populate() -> void:
	for child in content_vbox.get_children():
		child.queue_free()
	
	var texts = [
		"Выращивай урожай днём и защищай избу ночью. Цель — пережить 10 волн и победить босса.",
		"",
		"УПРАВЛЕНИЕ:",
		"WASD / стрелки — движение.",
		"1 Рука: вспахать траву, посадить семя, собрать урожай.",
		"2 Конвейер (R — поворот), 3 Турель, 4 Выстрел, 5 Снести.",
		"B — магазин, L — земля, E — здания, Q — смена оружия.",
		"ЛКМ — действие выбранным инструментом. Пробел — импульс. Shift — способность. Esc — пауза.",
		"",
		"МОДУЛЬНЫЕ ПОВРЕЖДЕНИЯ:",
		"GPU < 50%% — экран рябь и хроматическая аберрация.",
		"Блок питания < 50%% — скорость -35%%, перезарядки x2.",
		"CPU < 50%% — задержка взаимодействий 0.5с.",
		"Ремонт: в магазине или апгрейде дома.",
		"",
		"ФЕРМЕРСТВО:",
		"Посади семя на пахотной земле (инструмент 1).",
		"Кукуруза растёт 20 секунд, даёт 2 кукурузы + 3 кредита.",
		"Конвейеры собирают урожай и везут в бункер/завод.",
		"Завод: 2 кукурузы → 1 патч за 3 сек (рецепт кликом).",
		"Турели стреляют автономно, с конвейером патронов — x2 урон/скорость.",
		"",
		"ДРОНЫ:",
		"Планшет рисования (E → Мастерская): 16×16 пикселей, 6 цветов.",
		"Синий=скорость, Серый=броня, Зелёный=груз, Жёлтый=урон.",
		"Роль: Фермер (сбор) или Защитник (бой). Цена растёт х1.5.",
		"",
		"ТЕРМИНАЛЫ ИБ:",
		"3 терминала: Коммс, Архив, Насосная. Нужен 1 патч + викторина.",
		"Верный ответ: +8 кр, волна ослаблена (-20%% HP).",
		"Ошибка: волна усилена (+25%% HP), патч не сгорает.",
		"Логические вентили (AND/OR/NOT) для закрытия портов.",
		"",
		"СТЕЛЬС-ЗОНА:",
		"Агро-корпорация в углу карты: золотая кукуруза.",
		"Движущиеся лучи фаервола. Попадание = тревога + DDoS-бот.",
		"",
		"БОЕВАЯ СИСТЕМА:",
		"День/ночь: 95с день, волны ночью. 10-я волна = БОСС.",
		"Враги: Воры (крадут кукурузу), DDoS (бьют модули), Трояны (ломают постройки).",
		"Модульные повреждения у врагов: Щит и Ядро питания.",
		"Смерть ГГ: возврат домой, -20 кр, изба получает урон.",
		"",
		"КВЕСТЫ:",
		"Старый Механик (Мастерская): 2 патча + 5 кр → завод x2, дом бесплатно + 10 кр.",
		"HR-терминал: чат с Джуном, Безопасником, Сисадмином (Ollama + офлайн фоллбэк).",
		"",
		"ПОБЕДА:",
		"Все 3 терминала чинится + 3 бага мертвы + дрон нанят + дом улучшен + 3 патча произведено.",
	]
	
	for text in texts:
		var label = Label.new()
		label.text = text
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(500, 0)
		label.add_theme_font_size_override("font_size", 13)
		if text.begins_with("УПРАВЛЕНИЕ") or text.begins_with("МОДУЛЬНЫЕ") or text.begins_with("ФЕРМЕРСТВО") or text.begins_with("ДРОНЫ") or text.begins_with("ТЕРМИНАЛЫ") or text.begins_with("СТЕЛЬС") or text.begins_with("БОЕВАЯ") or text.begins_with("КВЕСТЫ") or text.begins_with("ПОБЕДА"):
			label.add_theme_color_override("font_color", Color("64ecff"))
			label.add_theme_font_size_override("font_size", 15)
		else:
			label.add_theme_color_override("font_color", Color("c3dce3"))
		content_vbox.add_child(label)
	
	var close_btn = _create_button("Закрыть", _close_modal)
	content_vbox.add_child(close_btn)

func _create_button(text: String, callback: Callable) -> Button:
	var btn = Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(0, 40)
	btn.pressed.connect(callback)
	return btn