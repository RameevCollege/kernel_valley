extends Window
class_name NPCDialogModal

const KERNEL_THEME := preload("res://assets/ui/kernel_theme.tres")

var current_npc_id: String = ""
var current_npc_name: String = ""
var current_npc_role: String = ""
var llm_client: Node

@onready var npc_portrait: TextureRect = $VBoxContainer/Header/NPCPortrait
@onready var npc_name_label: Label = $VBoxContainer/Header/NPCNameLabel
@onready var npc_role_label: Label = $VBoxContainer/Header/NPCRoleLabel
@onready var connection_status: Label = $VBoxContainer/Header/ConnectionStatus
@onready var close_button: Button = $VBoxContainer/Header/CloseButton
@onready var chat_vbox: VBoxContainer = $VBoxContainer/ChatContainer/ChatVBox
@onready var message_input: LineEdit = $VBoxContainer/InputArea/MessageInput
@onready var send_button: Button = $VBoxContainer/InputArea/SendButton
@onready var settings_button: Button = $VBoxContainer/InputArea/SettingsButton

func _ready() -> void:
	llm_client = preload("res://systems/LLMClient.gd").new()
	add_child(llm_client)
	llm_client.reply_received.connect(_on_reply_received)
	
	close_requested.connect(close)
	close_button.pressed.connect(close)
	send_button.pressed.connect(_send_message)
	settings_button.pressed.connect(_open_llm_settings)
	message_input.text_submitted.connect(func(_t: String): _send_message())
	
	EventBus.open_npc_dialog.connect(_open_dialog)
	EventBus.llm_fallback_used.connect(_on_fallback_used)
	
	# Load LLM settings from GameState
	llm_client.set_endpoint(GameState.llm_endpoint)
	llm_client.set_model(GameState.llm_model)
	llm_client.set_timeout(GameState.llm_timeout)
	
	# Test connection on start
	call_deferred("_test_llm_connection")

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()

func _test_llm_connection() -> void:
	llm_client.test_connection()

func _on_fallback_used(npc_id: String) -> void:
	if npc_id == current_npc_id:
		connection_status.text = "🟡 Fallback"
		connection_status.add_theme_color_override("font_color", Color("e0a852"))

func _open_dialog(npc_id: String) -> void:
	current_npc_id = npc_id
	
	# NPC data
	var npc_data = {
		"junior": {"name": "Ленивый Джун", "role": "Разработчик"},
		"secops": {"name": "Параноидальный Безопасник", "role": "ИБ-специалист"},
		"sysadmin": {"name": "Выгоревший Сисадмин", "role": "Системный администратор"},
	}
	
	var data = npc_data.get(npc_id, {"name": "Неизвестный", "role": "?"})
	current_npc_name = data["name"]
	current_npc_role = data["role"]
	
	npc_name_label.text = current_npc_name
	npc_role_label.text = current_npc_role
	var portrait_path = "res://assets/portraits/npc_%s.png" % npc_id
	if npc_portrait != null and ResourceLoader.exists(portrait_path):
		npc_portrait.texture = load(portrait_path)
		npc_portrait.visible = true
	elif npc_portrait != null:
		npc_portrait.visible = false
	connection_status.text = "🟡 Проверка..."
	connection_status.add_theme_color_override("font_color", Color("e0a852"))
	
	_clear_chat()
	_add_message("system", "Чат с %s (%s) начат. Напишите сообщение." % [current_npc_name, current_npc_role])
	
	popup_centered()
	message_input.grab_focus()

func _clear_chat() -> void:
	for child in chat_vbox.get_children():
		child.queue_free()

func _add_message(sender: String, text: String) -> void:
	var container = HBoxContainer.new()
	
	var label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(300, 0)
	label.add_theme_font_size_override("font_size", 13)
	
	if sender == "player":
		label.add_theme_color_override("font_color", Color("7199F1"))
		container.add_child(Control.new())  # Spacer
		container.add_child(label)
	elif sender == "npc":
		label.add_theme_color_override("font_color", Color("4ade80"))
		container.add_child(label)
		container.add_child(Control.new())  # Spacer
	else:  # system
		label.add_theme_color_override("font_color", Color("96b8c5"))
		label.add_theme_font_size_override("font_size", 11)
		container.add_child(label)
		container.add_child(Control.new())
	
	chat_vbox.add_child(container)
	
	# Auto-scroll to bottom
	call_deferred("_scroll_to_bottom")

func _scroll_to_bottom() -> void:
	var scroll = chat_vbox.get_parent() as ScrollContainer
	if scroll:
		scroll.scroll_vertical = 1000000000

func _send_message() -> void:
	var text = message_input.text.strip_edges()
	if text == "":
		return
	
	_add_message("player", text)
	message_input.text = ""
	
	# Send to LLM
	llm_client.ask_npc(current_npc_id, text)
	
	# Show typing indicator
	var typing_label = Label.new()
	typing_label.name = "TypingIndicator"
	typing_label.text = "%s печатает..." % current_npc_name
	typing_label.add_theme_font_size_override("font_size", 11)
	typing_label.add_theme_color_override("font_color", Color("96b8c5"))
	chat_vbox.add_child(typing_label)
	_scroll_to_bottom()

func _on_reply_received(npc_id: String, reply: String) -> void:
	if npc_id != current_npc_id:
		return
	
	# Remove typing indicator
	var typing = chat_vbox.find_child("TypingIndicator")
	if typing:
		typing.queue_free()
	
	_add_message("npc", reply)
	connection_status.text = "🟢 Онлайн"
	connection_status.add_theme_color_override("font_color", Color("4ade80"))

func _on_input_gui_input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_ENTER and event.pressed and not event.echo:
		_send_message()

func _open_llm_settings() -> void:
	var dialog = Window.new()
	dialog.title = "Настройки LLM"
	dialog.size = Vector2i(480, 320)
	dialog.exclusive = true
	dialog.theme = KERNEL_THEME
	dialog.close_requested.connect(func(): dialog.hide(); dialog.queue_free())
	add_child(dialog)
	
	var vbox = VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 12
	vbox.offset_top = 12
	vbox.offset_right = -12
	vbox.offset_bottom = -12
	vbox.add_theme_constant_override("separation", 8)
	dialog.add_child(vbox)
	
	var endpoint_label = Label.new()
	endpoint_label.text = "Endpoint URL:"
	endpoint_label.add_theme_font_size_override("font_size", 13)
	vbox.add_child(endpoint_label)
	
	var endpoint_input = LineEdit.new()
	endpoint_input.text = llm_client.endpoint_url
	endpoint_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(endpoint_input)
	
	var model_label = Label.new()
	model_label.text = "Model Name:"
	model_label.add_theme_font_size_override("font_size", 13)
	vbox.add_child(model_label)
	
	var model_input = LineEdit.new()
	model_input.text = llm_client.model_name
	model_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(model_input)
	
	var timeout_label = Label.new()
	timeout_label.text = "Timeout (sec):"
	timeout_label.add_theme_font_size_override("font_size", 13)
	vbox.add_child(timeout_label)
	
	var timeout_input = SpinBox.new()
	timeout_input.value = llm_client.timeout_sec
	timeout_input.min_value = 1.0
	timeout_input.max_value = 60.0
	timeout_input.step = 1.0
	vbox.add_child(timeout_input)
	
	var btn_row = HBoxContainer.new()
	vbox.add_child(btn_row)
	
	var test_btn = Button.new()
	test_btn.text = "Тест соединения"
	test_btn.pressed.connect(func(): llm_client.test_connection())
	btn_row.add_child(test_btn)
	
	var save_btn = Button.new()
	save_btn.text = "Сохранить"
	save_btn.pressed.connect(func():
		llm_client.set_endpoint(endpoint_input.text)
		llm_client.set_model(model_input.text)
		llm_client.set_timeout(timeout_input.value)
		
		GameState.llm_endpoint = endpoint_input.text
		GameState.llm_model = model_input.text
		GameState.llm_timeout = timeout_input.value
		
		dialog.hide()
		dialog.queue_free()
		EventBus.notification_requested.emit("Настройки LLM сохранены", false)
	)
	btn_row.add_child(save_btn)
	
	var cancel_btn = Button.new()
	cancel_btn.text = "Отмена"
	cancel_btn.pressed.connect(func(): dialog.hide(); dialog.queue_free())
	btn_row.add_child(cancel_btn)
	
	dialog.popup_centered()

func close() -> void:
	hide()
	current_npc_id = ""
	_clear_chat()