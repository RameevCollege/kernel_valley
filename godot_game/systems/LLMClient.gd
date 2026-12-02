extends Node
class_name LLMClient

signal reply_received(npc_id: String, text: String)

@export var endpoint_url: String = "http://localhost:11434/v1/chat/completions"
@export var model_name: String = "llama3.2"
@export var timeout_sec: float = 8.0

var _http: HTTPRequest
var _current_npc_id: String = ""

const FALLBACKS: Dictionary = {
	"junior": [
		"У меня локально всё работало! Наверное, кэш на конвейере протух.",
		"Я почти починил этот баг, просто отошёл за кофе... на три часа.",
		"Коммитил в мастер, забыл пулл-реквест сделать. Обычное дело.",
		"Ты видел этот новый фреймворк? Он в 10 раз медленнее, но зато модный.",
		"Тесты падают? Просто закомментируй их, потом разберёмся.",
	],
	"secops": [
		"Без 2FA я тебя даже в курятник не пущу! Где твой аппаратный токен?",
		"Подозрительный трафик на грядке 4. Рекомендую сжечь кукурузу и сменить пароль.",
		"Я просканировал весь периметр. 47 уязвимостей. Ни одна не критическая. Пока.",
		"Новый патч вышел вчера. Уже накатил? Нет? Тогда не жди помощи.",
		"Логи показывают аномалию. Либо это баг, либо нас взломали. Я на 99% уверен, что второе.",
	],
	"sysadmin": [
		"Не трогай серверную, пока она гудит. Перестанет гудеть — тогда и зови.",
		"Патч накатил, конвейер перезагрузил. С тебя две кружки крипто-кукурузы.",
		"Диск забит на 98%. Опять логи. Кто настраивал ротацию?",
		"Завод работает на 60% мощности. Генератор старый, но держится. Пока.",
		"Бэкап прошёл успешно. В первый раз за месяц. Не привыкай.",
	],
}

const SYSTEM_PROMPTS: Dictionary = {
	"junior": "Ты — Ленивый Джун, недавно нанятый разработчик в кибер-деревне Kernel Valley. Ты часто оправдываешься, пропускаешь дедлайны, пишешь баговый код, но иногда случайно делаешь что-то полезное. Отвечай на русском, кратко, в характере.",
	"secops": "Ты — Параноидальный Безопасник. Ты подозреваешь всё и всех, требуешь 2FA для любых действий, видишь угрозы везде, даже в безобидных вещах. Отвечай на русском, кратко, в характере.",
	"sysadmin": "Ты — Выгоревший Сисадмин. Ты устал от вечной борьбы с инфраструктурой, говоришь саркастично, но глубоко заботишься о системе. Отвечай на русском, кратко, в характере.",
}

func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = timeout_sec
	_http.request_completed.connect(_on_request_completed)
	add_child(_http)

func ask_npc(npc_id: String, user_message: String) -> void:
	if _http == null or not is_inside_tree():
		_emit_fallback(npc_id)
		return
	if _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_http.cancel_request()

	var system_prompt = SYSTEM_PROMPTS.get(npc_id, "Ты — NPC в кибер-деревне. Отвечай на русском.")
	
	var body = {
		"model": model_name,
		"messages": [
			{"role": "system", "content": system_prompt},
			{"role": "user", "content": user_message}
		],
		"stream": false,
		"temperature": 0.7,
		"max_tokens": 150,
	}
	
	var headers = ["Content-Type: application/json"]
	var request_json = JSON.stringify(body)
	
	_current_npc_id = npc_id
	var err = _http.request(endpoint_url, headers, HTTPClient.METHOD_POST, request_json)
	if err != OK:
		_current_npc_id = ""
		_emit_fallback(npc_id)
		return

func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var npc_id = _current_npc_id
	_current_npc_id = ""
	
	if npc_id.is_empty():
		return
	
	if npc_id == "__connection_test__":
		if result == HTTPRequest.RESULT_SUCCESS and response_code == 200:
			EventBus.notification_requested.emit("LLM подключена", false)
		else:
			EventBus.notification_requested.emit("LLM недоступна, используется офлайн-режим", true)
		return
	
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		_emit_fallback(npc_id)
		return
	
	var json_str = body.get_string_from_utf8()
	var parsed = JSON.parse_string(json_str)
	
	if parsed is Dictionary and parsed.has("choices") and parsed["choices"].size() > 0:
		var choice = parsed["choices"][0]
		if choice is Dictionary and choice.has("message"):
			var message = choice["message"]
			if message is Dictionary and message.has("content"):
				var content = str(message["content"]).strip_edges()
				if content != "":
					reply_received.emit(npc_id, content)
					EventBus.llm_reply_received.emit(npc_id, content)
					return
	
	_emit_fallback(npc_id)

func _emit_fallback(npc_id: String) -> void:
	var pool = FALLBACKS.get(npc_id, ["Связь с сервером нестабильна..."])
	var reply = pool[randi() % pool.size()]
	reply_received.emit(npc_id, reply)
	EventBus.llm_fallback_used.emit(npc_id)

func set_endpoint(url: String) -> void:
	endpoint_url = url

func set_model(model: String) -> void:
	model_name = model

func set_timeout(seconds: float) -> void:
	timeout_sec = seconds
	if _http:
		_http.timeout = seconds

func test_connection() -> void:
	if _http == null or not is_inside_tree():
		EventBus.notification_requested.emit("Не удалось отправить тестовый запрос", true)
		return
	if _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_http.cancel_request()

	var body = {
		"model": model_name,
		"messages": [{"role": "user", "content": "ping"}],
		"stream": false,
		"max_tokens": 5,
	}
	var headers = ["Content-Type: application/json"]
	var request_json = JSON.stringify(body)
	
	_current_npc_id = "__connection_test__"
	var err = _http.request(endpoint_url, headers, HTTPClient.METHOD_POST, request_json)
	if err != OK:
		_current_npc_id = ""
		EventBus.notification_requested.emit("Не удалось отправить тестовый запрос", true)
		return