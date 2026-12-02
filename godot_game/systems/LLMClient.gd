extends Node
class_name LLMClient

signal reply_received(npc_id: String, text: String)

@export var endpoint_url: String = "http://localhost:11434/v1/chat/completions"
@export var model_name: String = "llama3.2"
@export var timeout_sec: float = 8.0

var _http: HTTPRequest
var _pending_requests: Dictionary = {}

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
	_http.timeout = int(timeout_sec)
	_http.connect("request_completed", _on_request_completed)
	add_child(_http)

func ask_npc(npc_id: String, user_message: String) -> void:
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
	
	var request_id = _http.request(endpoint_url, headers, HTTPClient.METHOD_POST, request_json)
	if request_id != OK:
		_emit_fallback(npc_id)
		return
	
	_pending_requests[request_id] = npc_id

func _on_request_completed(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	var npc_id = _pending_requests.get(result, "")
	_pending_requests.erase(result)
	
	if npc_id.is_empty():
		return
	
	if response_code != 200:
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
		_http.timeout = int(seconds)

func test_connection() -> void:
	var body = {
		"model": model_name,
		"messages": [{"role": "user", "content": "ping"}],
		"stream": false,
		"max_tokens": 5,
	}
	var headers = ["Content-Type: application/json"]
	var request_json = JSON.stringify(body)
	
	var request_id = _http.request(endpoint_url, headers, HTTPClient.METHOD_POST, request_json)
	if request_id != OK:
		EventBus.notification_requested.emit("Не удалось отправить тестовый запрос", true)
		return
	
	_pending_requests[request_id] = "__connection_test__"