extends Window
class_name LandModal

@onready var title_label: Label = $VBoxContainer/TitleLabel
@onready var content_vbox: VBoxContainer = $VBoxContainer/ScrollContainer/ContentVBox

func _ready() -> void:
	title_label.text = "ЗЕМЕЛЬНЫЕ УЧАСТКИ"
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
	
	var info = Label.new()
	info.text = "Купить можно только участок, соседний с уже открытым. Кредиты: %d" % GameState.credits
	info.add_theme_font_size_override("font_size", 14)
	info.add_theme_color_override("font_color", Color("c3dce3"))
	content_vbox.add_child(info)
	
	var costs = [0, 150, 280, 420, 600, 900, 1400, 2200]
	
	for i in range(8):
		var state = "ОТКРЫТ" if GameState.unlocked_plots[i] else "%d кр" % (costs[i] if i < costs.size() else int(costs[-1] * pow(1.5, i - costs.size() + 1)))
		
		var btn = _create_button("Участок %d · %s" % [i + 1, state], func(idx=i): _buy_plot(idx))
		if GameState.unlocked_plots[i]:
			btn.disabled = true
		content_vbox.add_child(btn)
	
	var close_btn = _create_button("Закрыть", _close_modal)
	content_vbox.add_child(close_btn)

func _buy_plot(id: int) -> void:
	if GameState.unlocked_plots[id]:
		EventBus.notification_requested.emit("Участок уже открыт", true)
		return
	
	var costs = [0, 150, 280, 420, 600, 900, 1400, 2200]
	var cost = costs[id] if id < costs.size() else int(costs[-1] * pow(1.5, id - costs.size() + 1))
	
	# Check adjacency
	var adjacent = false
	for p in range(8):
		if GameState.unlocked_plots[p]:
			var dist = abs(p % 4 - id % 4) + abs(p / 4 - id / 4)
			if dist == 1:
				adjacent = true
				break
	
	if not adjacent and id != 0:
		EventBus.notification_requested.emit("Сначала открой соседний участок", true)
		return
	
	if not GameState.spend_credits(cost):
		EventBus.notification_requested.emit("Не хватает кредитов", true)
		return
	
	GameState.unlocked_plots[id] = true
	EventBus.notification_requested.emit("Участок %d открыт" % (id + 1), false)
	_populate()

func _create_button(text: String, callback: Callable) -> Button:
	var btn = Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(0, 40)
	btn.pressed.connect(callback)
	return btn