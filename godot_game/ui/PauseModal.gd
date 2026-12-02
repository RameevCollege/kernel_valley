extends Window
class_name PauseModal

@onready var title_label: Label = $VBoxContainer/TitleLabel
@onready var content_vbox: VBoxContainer = $VBoxContainer/ScrollContainer/ContentVBox

func _ready() -> void:
	title_label.text = "ПАУЗА"
	_populate()

func _populate() -> void:
	for child in content_vbox.get_children():
		child.queue_free()
	
	var label = Label.new()
	label.text = "Пока окно открыто, игровое время остановлено."
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color("c3dce3"))
	content_vbox.add_child(label)
	
	var resume_btn = _create_button("Продолжить", func(): hide())
	content_vbox.add_child(resume_btn)
	
	var save_btn = _create_button("Сохранить", func():
		SaveManager.save_game(GameState.to_dict(), true)
		hide()
	)
	content_vbox.add_child(save_btn)
	
	var settings_btn = _create_button("Настройки", func(): _open_settings())
	content_vbox.add_child(settings_btn)
	
	var main_menu_btn = _create_button("В главное меню", func():
		SaveManager.save_game(GameState.to_dict(), false)
		get_tree().change_scene_to_file("res://world/World.tscn")
		hide()
	)
	content_vbox.add_child(main_menu_btn)

func _open_settings() -> void:
	var dialog = Window.new()
	dialog.title = "НАСТРОЙКИ"
	dialog.modal = true
	
	var vbox = VBoxContainer.new()
	dialog.add_child(vbox)
	
	# Audio
	var audio_label = Label.new()
	audio_label.text = "ЗВУК"
	audio_label.add_theme_font_size_override("font_size", 16)
	audio_label.add_theme_color_override("font_color", Color("64ecff"))
	vbox.add_child(audio_label)
	
	var master_hbox = HBoxContainer.new()
	vbox.add_child(master_hbox)
	
	var master_label = Label.new()
	master_label.text = "Мастер: "
	master_label.add_theme_font_size_override("font_size", 13)
	master_hbox.add_child(master_label)
	
	var master_slider = HSlider.new()
	master_slider.min_value = -80.0
	master_slider.max_value = 24.0
	master_slider.value = AudioManager.get_master_volume()
	master_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	master_slider.value_changed.connect(func(v): AudioManager.set_master_volume(v))
	master_hbox.add_child(master_slider)
	
	var music_hbox = HBoxContainer.new()
	vbox.add_child(music_hbox)
	
	var music_label = Label.new()
	music_label.text = "Музыка: "
	music_label.add_theme_font_size_override("font_size", 13)
	music_hbox.add_child(music_label)
	
	var music_slider = HSlider.new()
	music_slider.min_value = -80.0
	music_slider.max_value = 24.0
	music_slider.value = AudioManager.get_music_volume()
	music_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	music_slider.value_changed.connect(func(v): AudioManager.set_music_volume(v))
	music_hbox.add_child(music_slider)
	
	var sfx_hbox = HBoxContainer.new()
	vbox.add_child(sfx_hbox)
	
	var sfx_label = Label.new()
	sfx_label.text = "SFX: "
	sfx_label.add_theme_font_size_override("font_size", 13)
	sfx_hbox.add_child(sfx_label)
	
	var sfx_slider = HSlider.new()
	sfx_slider.min_value = -80.0
	sfx_slider.max_value = 24.0
	sfx_slider.value = AudioManager.get_sfx_volume()
	sfx_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sfx_slider.value_changed.connect(func(v): AudioManager.set_sfx_volume(v))
	sfx_hbox.add_child(sfx_slider)
	
	# Gameplay
	var gameplay_label = Label.new()
	gameplay_label.text = "\nИГРА"
	gameplay_label.add_theme_font_size_override("font_size", 16)
	gameplay_label.add_theme_color_override("font_color", Color("64ecff"))
	vbox.add_child(gameplay_label)
	
	var idle_check = CheckButton.new()
	idle_check.text = "Idle-режим (офлайн-прогресс)"
	idle_check.button_pressed = GameState.idle_mode_enabled
	idle_check.toggled.connect(func(v): GameState.idle_mode_enabled = v)
	vbox.add_child(idle_check)
	
	var reduced_motion = CheckButton.new()
	reduced_motion.text = "Уменьшенная анимация (Accessibility)"
	reduced_motion.button_pressed = false  # Would load from settings
	vbox.add_child(reduced_motion)
	
	# LLM
	var llm_label = Label.new()
	llm_label.text = "\nЛОКАЛЬНАЯ LLM"
	llm_label.add_theme_font_size_override("font_size", 16)
	llm_label.add_theme_color_override("font_color", Color("64ecff"))
	vbox.add_child(llm_label)
	
	var endpoint_hbox = HBoxContainer.new()
	vbox.add_child(endpoint_hbox)
	
	var endpoint_label = Label.new()
	endpoint_label.text = "Endpoint: "
	endpoint_label.add_theme_font_size_override("font_size", 13)
	endpoint_hbox.add_child(endpoint_label)
	
	var endpoint_input = LineEdit.new()
	endpoint_input.text = GameState.llm_endpoint
	endpoint_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	endpoint_hbox.add_child(endpoint_input)
	
	var model_hbox = HBoxContainer.new()
	vbox.add_child(model_hbox)
	
	var model_label = Label.new()
	model_label.text = "Model: "
	model_label.add_theme_font_size_override("font_size", 13)
	model_hbox.add_child(model_label)
	
	var model_input = LineEdit.new()
	model_input.text = GameState.llm_model
	model_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	model_hbox.add_child(model_input)
	
	var btn_row = HBoxContainer.new()
	vbox.add_child(btn_row)
	
	var test_btn = _create_button("Тест LLM", func():
		var client = preload("res://systems/LLMClient.gd").new()
		add_child(client)
		client.set_endpoint(endpoint_input.text)
		client.set_model(model_input.text)
		client.test_connection()
	)
	btn_row.add_child(test_btn)
	
	var save_btn = _create_button("Сохранить настройки", func():
		GameState.llm_endpoint = endpoint_input.text
		GameState.llm_model = model_input.text
		AudioManager.set_master_volume(master_slider.value)
		AudioManager.set_music_volume(music_slider.value)
		AudioManager.set_sfx_volume(sfx_slider.value)
		EventBus.notification_requested.emit("Настройки сохранены", false)
		dialog.hide()
	)
	btn_row.add_child(save_btn)
	
	var cancel_btn = _create_button("Отмена", func(): dialog.hide())
	btn_row.add_child(cancel_btn)
	
	dialog.popup_centered()

func _create_button(text: String, callback: Callable) -> Button:
	var btn = Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(0, 40)
	btn.pressed.connect(callback)
	return btn