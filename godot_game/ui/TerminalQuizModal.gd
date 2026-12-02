extends Window
class_name TerminalQuizModal

var current_quiz: Resource = null
var current_terminal_id: int = -1
var answer_buttons: Array[Button] = []
var logic_gate_inputs: Array[CheckButton] = []
var logic_gate_type: String = ""
var logic_gate_expected: bool = false

@onready var terminal_label: Label = $VBoxContainer/Header/TerminalLabel
@onready var speaker_label: Label = $VBoxContainer/Header/SpeakerLabel
@onready var close_button: Button = $VBoxContainer/Header/CloseButton
@onready var title_label: Label = $VBoxContainer/ScrollContainer/ContentVBox/TitleLabel
@onready var question_label: Label = $VBoxContainer/ScrollContainer/ContentVBox/QuestionLabel
@onready var answers_container: VBoxContainer = $VBoxContainer/ScrollContainer/ContentVBox/AnswersContainer
@onready var explanation_label: Label = $VBoxContainer/ScrollContainer/ContentVBox/ExplanationLabel
@onready var logic_gate_container: VBoxContainer = $VBoxContainer/ScrollContainer/ContentVBox/LogicGateContainer
@onready var logic_gate_inputs_hbox: HBoxContainer = $VBoxContainer/ScrollContainer/ContentVBox/LogicGateContainer/LogicGateInputs
@onready var logic_gate_output_hbox: HBoxContainer = $VBoxContainer/ScrollContainer/ContentVBox/LogicGateContainer/LogicGateOutput
@onready var status_label: Label = $VBoxContainer/StatusLabel

func _ready() -> void:
	close_requested.connect(_close_modal)
	close_button.pressed.connect(_close_modal)
	EventBus.open_terminal_quiz.connect(_open_quiz)

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_close_modal()
		get_viewport().set_input_as_handled()

func _open_quiz(quiz_id: String) -> void:
	# Find quiz by ID
	current_quiz = _get_quiz_by_id(quiz_id)
	if current_quiz == null:
		return
	
	# Extract terminal index from quiz_id if possible
	# Format: "terminal_0", "terminal_1", etc.
	if quiz_id.begins_with("terminal_"):
		current_terminal_id = int(quiz_id.get_slice("_", 1))
	else:
		current_terminal_id = -1
	
	_populate_quiz()
	popup_centered()

func _get_quiz_by_id(quiz_id: String) -> Resource:
	# In production, this would load from resources
	# For now, create default quizzes from bormotoon
	var QuizDataClass = preload("res://data/definitions/QuizData.gd")
	var quizzes: Array[Resource] = []
	
	# Quiz 0: Comms - Social Engineering
	var q0 = QuizDataClass.new()
	q0.quiz_id = "terminal_0"
	q0.terminal_name = "Узел связи"
	q0.speaker_name = "Вера"
	q0.title = "Звонок в сельпо"
	q0.question_text = "«Это служба поддержки. Продиктуйте код входа, иначе отключим кассу». Что посоветуешь?"
	q0.answers.assign([
		"Назвать код: касса важнее",
		"Завершить звонок и связаться с поддержкой по известному номеру",
		"Переслать код соседу для проверки",
	])
	q0.correct_index = 1
	q0.explanation = "Код входа нельзя передавать собеседнику. Проверяем запрос через независимый, заранее известный канал."
	q0.required_patches = 1
	q0.credit_reward = 8
	q0.wave_debuff_on_success = 0.8
	q0.wave_buff_on_failure = 1.25
	quizzes.append(q0)
	
	# Quiz 1: Archive - Backup
	var q1 = QuizDataClass.new()
	q1.quiz_id = "terminal_1"
	q1.terminal_name = "Архив"
	q1.speaker_name = "Архивариус"
	q1.title = "Архив без запасной копии"
	q1.question_text = "Обновление сломало архив. Вчерашняя резервная копия есть. Как вернуть данные?"
	q1.answers.assign([
		"Восстановить проверенную копию и проверить результат",
		"Удалить всё и отключить резервирование",
		"Скачать случайный «восстановитель» из рекламы",
	])
	q1.correct_index = 0
	q1.explanation = "Проверенная резервная копия помогает восстановить данные. После восстановления нужно проверить их целостность."
	q1.required_patches = 1
	q1.credit_reward = 8
	q1.wave_debuff_on_success = 0.8
	q1.wave_buff_on_failure = 1.25
	quizzes.append(q1)
	
	# Quiz 2: Pump - Patch
	var q2 = QuizDataClass.new()
	q2.quiz_id = "terminal_2"
	q2.terminal_name = "Насосная"
	q2.speaker_name = "Агроном"
	q2.title = "Патч для насосной"
	q2.question_text = "Для контроллера вышло исправление уязвимости. Как обновить его?"
	q2.answers.assign([
		"Открыть вложение из письма неизвестного отправителя",
		"Оставить уязвимость: пока же работает",
		"Взять обновление у производителя, сохранить копию и проверить после установки",
	])
	q2.correct_index = 2
	q2.explanation = "Обновления берём из доверенного источника, предусматриваем восстановление и проверяем работу после установки."
	q2.required_patches = 1
	q2.credit_reward = 8
	q2.wave_debuff_on_success = 0.8
	q2.wave_buff_on_failure = 1.25
	quizzes.append(q2)
	
	# Logic gate puzzles for broken ports
	var q3 = QuizDataClass.new()
	q3.quiz_id = "logic_gate_0"
	q3.terminal_name = "Порт 22"
	q3.speaker_name = "Фаервол"
	q3.title = "Незакрытый порт: логический вентиль"
	q3.question_text = "Настройте логический вентиль AND для блокировки подозрительного трафика. Входы: [Подозрительный IP, Открытый порт]. Выход должен быть TRUE только если оба входа TRUE."
	q3.is_logic_gate_puzzle = true
	q3.logic_gate_type = "AND"
	q3.logic_gate_inputs.assign([false, false])
	q3.logic_gate_expected_output = true
	quizzes.append(q3)
	
	var q4 = QuizDataClass.new()
	q4.quiz_id = "logic_gate_1"
	q4.terminal_name = "Порт 443"
	q4.speaker_name = "Фаервол"
	q4.title = "Уязвимость SSL: логический вентиль"
	q4.question_text = "Настройте логический вентиль OR для мониторинга аномалий. Входы: [Неверный сертификат, Подозрительный User-Agent]. Выход TRUE если хотя бы один вход TRUE."
	q4.is_logic_gate_puzzle = true
	q4.logic_gate_type = "OR"
	q4.logic_gate_inputs.assign([false, false])
	q4.logic_gate_expected_output = true
	quizzes.append(q4)
	
	var q5 = QuizDataClass.new()
	q5.quiz_id = "logic_gate_2"
	q5.terminal_name = "Порт 3389"
	q5.speaker_name = "Фаервол"
	q5.title = "RDP атака: логический вентиль"
	q5.question_text = "Настройте логический вентиль NOT для инверсии сигнала доверенности. Вход: [Доверенный IP]. Выход TRUE если вход FALSE."
	q5.is_logic_gate_puzzle = true
	q5.logic_gate_type = "NOT"
	q5.logic_gate_inputs.assign([false])
	q5.logic_gate_expected_output = true
	quizzes.append(q5)
	
	for quiz in quizzes:
		if quiz.quiz_id == quiz_id:
			return quiz
	
	return null

func _populate_quiz() -> void:
	if current_quiz == null:
		return
	
	terminal_label.text = current_quiz.terminal_name
	speaker_label.text = current_quiz.speaker_name
	title_label.text = current_quiz.title
	question_label.text = current_quiz.question_text
	explanation_label.visible = false
	status_label.text = ""
	
	# Clear previous answers
	for btn in answer_buttons:
		btn.queue_free()
	answer_buttons.clear()
	
	# Clear logic gate
	for child in logic_gate_inputs_hbox.get_children():
		child.queue_free()
	for child in logic_gate_output_hbox.get_children():
		child.queue_free()
	logic_gate_inputs.clear()
	logic_gate_container.visible = false
	
	if current_quiz.is_logic_gate_puzzle:
		answers_container.visible = false
		_setup_logic_gate()
	else:
		answers_container.visible = true
		_setup_multiple_choice()

func _setup_multiple_choice() -> void:
	for i in range(current_quiz.answers.size()):
		var btn = Button.new()
		btn.text = "%d. %s" % [i + 1, current_quiz.answers[i]]
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(0, 40)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		
		var index = i
		btn.pressed.connect(_on_answer_selected.bind(index))
		
		answers_container.add_child(btn)
		answer_buttons.append(btn)

func _setup_logic_gate() -> void:
	logic_gate_container.visible = true
	logic_gate_type = current_quiz.logic_gate_type
	logic_gate_expected = current_quiz.logic_gate_expected_output
	
	# Create input checkboxes
	for i in range(current_quiz.logic_gate_inputs.size()):
		var cb = CheckButton.new()
		cb.text = "Вход %d" % (i + 1)
		cb.focus_mode = Control.FOCUS_NONE
		cb.button_pressed = current_quiz.logic_gate_inputs[i]
		cb.toggled.connect(_on_logic_input_toggled.bind(i))
		logic_gate_inputs_hbox.add_child(cb)
		logic_gate_inputs.append(cb)
	
	# Create output display
	var output_label = Label.new()
	output_label.text = "Выход: "
	output_label.add_theme_font_size_override("font_size", 14)
	output_label.add_theme_color_override("font_color", Color("c3dce3"))
	logic_gate_output_hbox.add_child(output_label)
	
	var output_value = Label.new()
	output_value.name = "OutputValue"
	output_value.text = "FALSE"
	output_value.add_theme_font_size_override("font_size", 14)
	output_value.add_theme_color_override("font_color", Color("f8dc6c"))
	logic_gate_output_hbox.add_child(output_value)
	
	# Test button
	var test_btn = Button.new()
	test_btn.text = "Проверить"
	test_btn.focus_mode = Control.FOCUS_NONE
	test_btn.pressed.connect(_test_logic_gate)
	logic_gate_output_hbox.add_child(test_btn)
	
	_update_logic_output()

func _on_logic_input_toggled(index: int, pressed: bool) -> void:
	if index < current_quiz.logic_gate_inputs.size():
		current_quiz.logic_gate_inputs[index] = pressed
	_update_logic_output()

func _update_logic_output() -> void:
	var inputs: Array[bool] = []
	for cb in logic_gate_inputs:
		inputs.append(cb.button_pressed)
	
	var result = current_quiz.evaluate_logic_gate(inputs)
	var output_value = logic_gate_output_hbox.get_node("OutputValue")
	if output_value:
		output_value.text = "TRUE" if result else "FALSE"
		output_value.add_theme_color_override("font_color", Color("4ade80") if result else Color("f8dc6c"))

func _test_logic_gate() -> void:
	var inputs: Array[bool] = []
	for cb in logic_gate_inputs:
		inputs.append(cb.button_pressed)
	
	var result = current_quiz.evaluate_logic_gate(inputs)
	
	if result == logic_gate_expected:
		_on_logic_gate_success()
	else:
		_on_logic_gate_failure()

func _on_logic_gate_success() -> void:
	EventBus.notification_requested.emit("Логический вентиль настроен верно! Порт закрыт.", false)
	AudioManager.play_sfx(AudioManager.SfxType.TERMINAL_SUCCESS)
	
	# Apply wave debuff
	EventBus.wave_difficulty_modified.emit(current_quiz.get_wave_multiplier_on_success(), "terminal_success")
	
	# Reward
	GameState.add_credits(current_quiz.credit_reward)
	GameState.solved_terminals.append(current_terminal_id)
	EventBus.quest_updated.emit("terminal_%d" % current_terminal_id, 1)
	
	_close_modal()

func _on_logic_gate_failure() -> void:
	explanation_label.text = "Неверная настройка. %s" % current_quiz.explanation
	explanation_label.visible = true
	EventBus.notification_requested.emit("Неверная настройка вентиля. Попробуйте снова.", true)
	AudioManager.play_sfx(AudioManager.SfxType.TERMINAL_FAIL)
	
	# Apply wave buff
	EventBus.wave_difficulty_modified.emit(current_quiz.get_wave_multiplier_on_failure(), "terminal_failure")

func _on_answer_selected(index: int) -> void:
	if current_quiz == null:
		return
	
	if current_quiz.check_answer(index):
		_on_answer_correct()
	else:
		_on_answer_incorrect(index)

func _on_answer_correct() -> void:
	EventBus.notification_requested.emit("Узел восстановлен. +%d кредитов." % current_quiz.credit_reward, false)
	AudioManager.play_sfx(AudioManager.SfxType.TERMINAL_SUCCESS)
	
	# Check patches
	if GameState.patches < current_quiz.required_patches:
		EventBus.notification_requested.emit("Нет патчей для завершения ремонта!", true)
		return
	
	GameState.spend_patches(current_quiz.required_patches)
	GameState.add_credits(current_quiz.credit_reward)
	GameState.solved_terminals.append(current_terminal_id)
	
	# Apply wave debuff
	EventBus.wave_difficulty_modified.emit(current_quiz.get_wave_multiplier_on_success(), "terminal_success")
	
	EventBus.quest_updated.emit("terminal_%d" % current_terminal_id, 1)
	
	_close_modal()

func _on_answer_incorrect(selected: int) -> void:
	explanation_label.text = "Попробуй другой вариант. %s" % current_quiz.explanation
	explanation_label.visible = true
	
	EventBus.notification_requested.emit("Неверный ответ. %s" % current_quiz.explanation, true)
	AudioManager.play_sfx(AudioManager.SfxType.TERMINAL_FAIL)
	
	# Apply wave buff
	EventBus.wave_difficulty_modified.emit(current_quiz.get_wave_multiplier_on_failure(), "terminal_failure")
	
	# Highlight correct answer
	for i in range(answer_buttons.size()):
		var btn = answer_buttons[i]
		if i == current_quiz.correct_index:
			btn.add_theme_color_override("font_color", Color("4ade80"))
		elif i == selected:
			btn.add_theme_color_override("font_color", Color("f3449a"))

func _close_modal() -> void:
	super.hide()
	current_quiz = null
	current_terminal_id = -1