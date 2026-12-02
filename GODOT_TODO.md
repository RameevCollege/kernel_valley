# Kernel Valley: Урожай багов — Полный план сборки игры на Godot 4

Этот документ представляет собой пошаговый технический TODO-план по объединению всех существующих прототипов (`mvp/godot`, `mvp/bormotoon`, `mvp/mosunova`), сюжета (`СЮЖЕТ.md`, `story_and_plot.txt`, `сюжет.txt`) и концепт-документов (`docs/concept.md`, `docs/initial prompt.md`) в полноценную кроссплатформенную игру на **Godot 4.4+**.

---

## 🛠 Технологический стек и ключевые решения

| Подсистема | Технология в Godot 4 | Зачем используется |
| :--- | :--- | :--- |
| **Язык логики** | **GDScript 2.0** (строгая типизация) | Высокая скорость разработки, нативная интеграция с движком, удобство для команды и ИИ-агентов. |
| **Карта и мир** | `TileMapLayer` + `TileSet` | Современный стандарт Godot 4.3/4.4 (замена устаревшему `TileMap` и ручному `_draw()` из `mvp/godot`). |
| **Поиск пути** | `AStarGrid2D` | Мгновенный поиск пути по сетке для клик-передвижения (как в `bormotoon`) и ИИ врагов/дронов. |
| **Данные и баланс** | Кастомные `Resource` (`.tres`) | Вынос характеристик культур, врагов, оружия, квестов и викторин из кода в редактируемые ассеты. |
| **Архитектура** | **Autoload Singletons** (`EventBus`, `GameState`, `SaveManager`) | Разделение симуляции и отображения (идея из `bormotoon/game-core.js`), отсутствие спагетти-кода. |
| **Редактор дронов** | `Image` + `ImageTexture` | Генерация пиксель-арт спрайтов 16×16 в рантайме и расчёт характеристик по цветам пикселей. |
| **Визуальные эффекты** | `ShaderMaterial` (GLSL `canvas_item`) | Эффект CRT-ряби и хроматической аберрации при повреждении GPU главного героя (<50%). |
| **ИИ-диалоги (NPC)** | `HTTPRequest` + JSON (Ollama / OpenAI API) | Общение с нанятыми сотрудниками через локальную LLM с автоматическим офлайн-фоллбэком. |
| **Сохранения** | `FileAccess` + JSON со строгой валидацией | Защита от битых сохранений (перенос подхода `restore()` из `bormotoon`), хранение в `user://`. |
| **Тестирование** | Headless `SceneTree` раннер (`tests/smoke.gd`) | Автоматическая проверка всей экономики, боёвки, конвейеров и сохранений без запуска GUI. |

---

## 📁 Целевая структура проекта (`res://`)

Переходим от монолитного файла `mvp/godot/scripts/game.gd` к модульной структуре:

```text
res://
├── autoload/               # Глобальные синглтоны (EventBus, GameState, SaveManager, AudioManager)
├── data/                   # Кастомные Resource (.tres): биомы, культуры, враги, квизы, квесты
│   ├── definitions/        # Скрипты классов Resource (CropData.gd, QuizData.gd, ...)
│   └── content/            # Готовые .tres файлы
├── world/                  # Мир, генерация, TileMapLayer, AStarGrid2D, стелс-зона
├── systems/                # Системы: фермерство, конвейеры/заводы, волны, квесты, LLM-клиент
├── entities/               # Сцены и скрипты: Player, Enemies, HelperDrone, Turret, NPCs
├── ui/                     # HUD, Магазин, Мастерская (Drone Painter), Терминал ИБ, HR-чат
├── shaders/                # GLSL-шейдеры (CRT-глитч GPU, подсветка тайлов, лазеры)
├── assets/                 # Пиксель-арт спрайты, тайлсеты, шрифты, 8-bit звук (.ogg/.wav)
└── tests/                  # Автоматические headless-тесты
```

---

## Этап 0. Фундамент, Архитектура и Сохранения

**Цель:** Разбить монолит `mvp/godot/scripts/game.gd` на чистые слои: шина событий, состояние игры, валидируемые сохранения и ресурсы данных.

### Задачи:
- [ ] **0.1.** Настроить проект Godot 4.4+:
  - `display/window/stretch/mode = "canvas_items"`, `aspect = "expand"` (для адаптации под ПК и Android).
  - `rendering/textures/canvas_textures/default_texture_filter = Nearest` (чёткий пиксель-арт без мыла).
- [ ] **0.2.** Создать `autoload/EventBus.gd` для слабой связанности систем (UI не знает про логику мира, он только слушает сигналы).
- [ ] **0.3.** Создать `autoload/GameState.gd` для хранения ресурсов (кредиты, крипто-кукуруза, патчи, микросхемы, семена), прогресса квестов и состояния узлов ГГ.
- [ ] **0.4.** Реализовать `autoload/SaveManager.gd` с валидацией полей (по аналогии с `restore()` из `mvp/bormotoon/game-core.js`), автосохранением каждые 15 сек и при сворачивании окна (`NOTIFICATION_WM_WINDOW_FOCUS_OUT`).

### Пример кода: `autoload/EventBus.gd`
```gdscript
extends Node

# Экономика и ресурсы
signal resources_changed(credits: int, corn: int, patches: int, chips: int, seeds: int)
signal notification_requested(text: String, is_warning: bool)

# Игрок и модульные повреждения
signal player_modules_changed(cpu: float, gpu: float, power: float)
signal player_hp_changed(current: float, max_hp: float)
signal house_hp_changed(current: float, max_hp: float)

# Мир и волны
signal phase_changed(phase: String, day: int, wave: int)
signal wave_difficulty_modified(multiplier: float, reason: String)

# Интерактив и UI
signal open_terminal_quiz(quiz_id: String)
signal open_drone_painter()
signal open_npc_dialog(npc_id: String)
signal quest_updated(quest_id: String, stage: int)
```

### Пример кода: `autoload/SaveManager.gd` (валидация сохранения)
```gdscript
extends Node

const SAVE_PATH := "user://kernel_valley_save_v2.json"
const SAVE_VERSION := 2

func save_game(state_dict: Dictionary) -> bool:
	state_dict["version"] = SAVE_VERSION
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		EventBus.notification_requested.emit("Ошибка записи сохранения!", true)
		return false
	file.store_string(JSON.stringify(state_dict, "\t"))
	return true

func load_game() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not _validate_save(parsed):
		EventBus.notification_requested.emit("Сохранение повреждено. Создана новая деревня.", true)
		return {}
	return parsed

func _validate_save(data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false
	if int(data.get("version", -1)) != SAVE_VERSION:
		return false
	for key in ["credits", "corn", "patches", "day", "wave"]:
		if not data.has(key) or typeof(data[key]) not in [TYPE_INT, TYPE_FLOAT]:
			return false
		if float(data[key]) < 0.0:
			return false
	return true
```

---

## Этап 1. Мир, Биомы, Участки и Навигация

**Цель:** Объединить 8 покупаемых участков и 4 биома из `mvp/godot` с фиксированными сюжетными точками из `mvp/bormotoon` (Дом, Сельпо Веры, Мастерская Старика-Механика, Бункер, 3 Терминала) и добавить процедурный «Дикий Веб».

### Задачи:
- [ ] **1.1.** Собрать сцену `world/World.tscn` на базе нескольких `TileMapLayer`:
  - `GroundLayer` (земля, трава, дороги, биомы: Кибер-деревня, Пустыня, Тундра, Болото).
  - `FarmLayer` (вспаханная почва, стадии роста кукурузы).
  - `BuildLayer` (конвейеры, заводы, турели, стены).
  - `DecorLayer` (деревья по периметру, заборы, кабели).
- [ ] **1.2.** Настроить `AStarGrid2D` поверх сетки `60×40` тайлов (8 участков по `15×20`):
  - Некупленные участки помечать как `solid = true`.
  - При покупке участка (клавиша `L`) открывать тайлы и пересчитывать проходимость.
- [ ] **1.3.** Реализовать клик-передвижение (как в `bormotoon`) параллельно с WASD: клик по объекту строит путь до соседней клетки и вызывает взаимодействие.
- [ ] **1.4.** Добавить процедурную генерацию «Дикого Веба» (`FastNoiseLite` по `seed` мира) за границами основных участков: спам-пустоши, заброшенные мейнфреймы и дикие кукурузные поля.

### Пример кода: `world/WorldGrid.gd`
```gdscript
class_name WorldGrid
extends Node2D

const TILE_SIZE := 32
const MAP_SIZE := Vector2i(60, 40)

@onready var ground_layer: TileMapLayer = $GroundLayer
@onready var build_layer: TileMapLayer = $BuildLayer

var astar := AStarGrid2D.new()
var unlocked_plots: Array[bool] = [true, false, false, false, false, false, false, false]

func _ready() -> void:
	astar.region = Rect2i(Vector2i.ZERO, MAP_SIZE)
	astar.cell_size = Vector2(TILE_SIZE, TILE_SIZE)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.update()
	_sync_walkability()

func _sync_walkability() -> void:
	for y in range(MAP_SIZE.y):
		for x in range(MAP_SIZE.x):
			var cell := Vector2i(x, y)
			var is_solid := not is_cell_owned(cell) or build_layer.get_cell_source_id(cell) != -1
			astar.set_point_solid(cell, is_solid)

func is_cell_owned(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= MAP_SIZE.x or cell.y >= MAP_SIZE.y:
		return false
	var plot_idx := (cell.x / 15) + 4 * (cell.y / 20)
	return unlocked_plots[plot_idx]

func get_tile_path(from_cell: Vector2i, to_cell: Vector2i) -> Array[Vector2i]:
	return astar.get_id_path(from_cell, to_cell)
```

---

## Этап 2. Главный герой, Модульные повреждения и Шейдеры

**Цель:** Реализовать ИБ-андроида с 4 классами (Курьер, Бастион, Дронолог, Хакер из `mvp/godot`), оружием (от стартового меча из `сюжет.txt` до рельсотрона и оружия биома) и **модульными повреждениями** (из `docs/concept.md` и `docs/initial prompt.md`).

### Задачи:
- [ ] **2.1.** Создать сцену `entities/player/Player.tscn` на базе `CharacterBody2D` + `AnimatedSprite2D` (4 направления) + `CollisionShape2D`.
- [ ] **2.2.** Реализовать систему модулей ГГ (`cpu_hp`, `gpu_hp`, `power_hp` от `0.0` до `100.0`):
  - **GPU < 50%:** включается полноэкранный шейдер CRT-ряби и хроматической аберрации.
  - **Блок питания (Power) < 50%:** скорость передвижения падает на 35%, перезарядка способностей увеличивается.
  - **CPU < 50%:** задержка при взаимодействии с терминалами и стрельбе.
- [ ] **2.3.** Реализовать ремонт модулей в Доме андроида (или карточкой «Починить кулер ГГ» в меню апгрейдов).
- [ ] **2.4.** Перенести из `mvp/godot` импульс (Пробел), способность класса (Shift) и переключение оружия (`Q`).

### Пример кода: `shaders/crt_glitch.gdshader`
```glsl
shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float glitch_strength : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	if (glitch_strength <= 0.01) {
		COLOR = texture(screen_texture, uv);
	} else {
		// Горизонтальное смещение строк (рябь)
		float wave = sin(uv.y * 120.0 + TIME * 18.0) * 0.004 * glitch_strength;
		float offset = 0.006 * glitch_strength;
		
		// Хроматическая аберрация (разъезд RGB-каналов)
		float r = texture(screen_texture, vec2(uv.x + offset + wave, uv.y)).r;
		float g = texture(screen_texture, vec2(uv.x + wave, uv.y)).g;
		float b = texture(screen_texture, vec2(uv.x - offset + wave, uv.y)).b;
		
		// Линии сканирования CRT
		float scanline = sin(uv.y * 600.0) * 0.08 * glitch_strength;
		COLOR = vec4(vec3(r, g, b) - scanline, 1.0);
	}
}
```

### Пример кода: привязка шейдера к состоянию GPU
```gdscript
# В HUD или PostProcessLayer (CanvasLayer с ColorRect на весь экран)
@onready var glitch_rect: ColorRect = $GlitchOverlay

func _ready() -> void:
	EventBus.player_modules_changed.connect(_on_modules_changed)

func _on_modules_changed(_cpu: float, gpu: float, _power: float) -> void:
	var mat := glitch_rect.material as ShaderMaterial
	if gpu < 50.0:
		var strength := clampf((50.0 - gpu) / 50.0, 0.15, 1.0)
		mat.set_shader_parameter("glitch_strength", strength)
	else:
		mat.set_shader_parameter("glitch_strength", 0.0)
```

---

## Этап 3. Фермерство и Автоматизация (Factorio-слой)

**Цель:** Объединить ферму из `mvp/godot` и `mvp/bormotoon` с направленными конвейерами (вращение на `R`), заводами-сборщиками и подпиткой турелей боеприпасами (из `сюжет.txt`).

### Задачи:
- [ ] **3.1.** Создать `CropData.gd` (`Resource`): название, время роста (12–20 сек), урожайность, текстуры стадий, биом.
- [ ] **3.2.** Реализовать тик-систему логистики (`systems/AutomationManager.gd`, шаг `0.25–0.5` сек):
  - **Конвейеры:** хранят направление (`Vector2i.RIGHT`, `DOWN`, `LEFT`, `UP` — вращение клавишей `R`) и текущий предмет на ленте (`corn`, `ammo`, `patch`, `chip`).
  - **Автосбор:** конвейер рядом со зрелой грядкой собирает кукурузу и пересаживает семя (как в `mvp/godot`).
  - **Завод-Сборщик:** принимает `2` кукурузы → через `3` сек выгружает `1` Патч (или Микросхему / Патроны — выбор рецепта кликом по заводу).
  - **Турели с питанием:** турель может стрелять автономно слабым лазером, но при подключении конвейера с патронами/кукурузой её скорострельность и урон удваиваются.
- [ ] **3.3.** Добавить оффлайн-прогресс (Idle-режим, обсуждавшийся на Встрече 2): при загрузке сохранения вычислять `Time.get_unix_time_from_system() - last_save_time` и начислять собранный конвейерами урожай (с переключателем в настройках «Вкл/Выкл Idle-режим»).

### Пример кода: `systems/AutomationManager.gd`
```gdscript
class_name AutomationManager
extends Node

enum ItemType { NONE, CORN, PATCH, CHIP, AMMO }

# cell (Vector2i) -> { "type": "belt"|"factory"|"turret"|"bunker", "dir": Vector2i, "item": ItemType, "timer": float }
var nodes: Dictionary = {}
var tick_accum := 0.0
const TICK_RATE := 0.5

func _physics_process(delta: float) -> void:
	tick_accum += delta
	if tick_accum < TICK_RATE:
		return
	tick_accum -= TICK_RATE
	_step_belts()
	_step_factories()

func _step_belts() -> void:
	# Идём в копии ключей, чтобы избежать двойного перемещения за один тик
	var moved: Dictionary = {}
	for cell: Vector2i in nodes.keys():
		var data: Dictionary = nodes[cell]
		if data["type"] != "belt" or data["item"] == ItemType.NONE or moved.has(cell):
			continue
		var next_cell: Vector2i = cell + data["dir"]
		if not nodes.has(next_cell):
			continue
		var target: Dictionary = nodes[next_cell]
		if target["type"] == "belt" and target["item"] == ItemType.NONE:
			target["item"] = data["item"]
			data["item"] = ItemType.NONE
			moved[next_cell] = true
		elif target["type"] == "bunker" and data["item"] == ItemType.CORN:
			GameState.add_corn(1)
			data["item"] = ItemType.NONE
		elif target["type"] == "factory" and data["item"] == ItemType.CORN:
			target["input_buffer"] = target.get("input_buffer", 0) + 1
			data["item"] = ItemType.NONE
```

---

## Этап 4. Планшет рисования помощников (Drone Painter 16×16)

**Цель:** Перенести и расширить киллер-фичу из `mvp/bormotoon` и `docs/initial prompt.md`: игрок рисует пиксельного помощника 16×16, цвета задают характеристики, а нарисованный спрайт оживает на карте как дрон-фермер или боевой прислужник с дробовиком (`сюжет.txt`).

### Задачи:
- [ ] **4.1.** Создать UI-сцену `ui/DronePainterModal.tscn`:
  - Сетка `16×16` с рисованием зажатой ЛКМ и ластиком ПКМ.
  - Палитра из 6 цветов:
    - Синий (`#7199F1`) → **+Скорость**
    - Серый (`#64748B`) → **+Броня / Прочность**
    - Зелёный (`#4ADE80`) → **+Грузоподъёмность / Сбор**
    - Жёлтый/Лайм (`#EFFE74`) → **+Урон оружия (дробовик)**
    - Тёмный (`#1E293B`) → контур
    - Прозрачный → ластик
  - Выбор роли: **Фермер** (сажает и носит кукурузу на конвейер) или **Защитник** (патрулирует, стреляет в багов, монстры его игнорируют — по `сюжет.txt`).
  - Прогрессивная цена найма: каждый следующий помощник дороже предыдущего (`cost = base_cost * pow(1.5, drones_count)`).
- [ ] **4.2.** Реализовать конвертацию массива пикселей в `ImageTexture` и сохранение в JSON (в виде массива индексов палитры длиной 256).

### Пример кода: `ui/DronePainter.gd`
```gdscript
class_name DronePainter
extends Control

const GRID_SIZE := 16
const PALETTE: Array[Color] = [
	Color(0, 0, 0, 0),       # 0: Ластик
	Color("#7199F1"),        # 1: Синий (Скорость)
	Color("#64748B"),        # 2: Серый (Броня)
	Color("#4ADE80"),        # 3: Зелёный (Грузоподъёмность)
	Color("#EFFE74"),        # 4: Лайм (Урон)
	Color("#1E293B"),        # 5: Контур
]

var pixels: PackedByteArray = PackedByteArray()

func _ready() -> void:
	pixels.resize(GRID_SIZE * GRID_SIZE)
	pixels.fill(0)

func calculate_stats() -> Dictionary:
	var counts := {1: 0, 2: 0, 3: 0, 4: 0}
	for p in pixels:
		if counts.has(p):
			counts[p] += 1
	return {
		"speed": 60.0 + counts[1] * 2.5,
		"armor": 10.0 + counts[2] * 1.5,
		"carry": 1 + int(counts[3] / 12),
		"damage": 2.0 + counts[4] * 0.4,
	}

func build_texture() -> ImageTexture:
	var img := Image.create(GRID_SIZE, GRID_SIZE, false, Image.FORMAT_RGBA8)
	for y in range(GRID_SIZE):
		for x in range(GRID_SIZE):
			var color_idx := pixels[y * GRID_SIZE + x]
			img.set_pixel(x, y, PALETTE[color_idx])
	return ImageTexture.create_from_image(img)
```

---

## Этап 5. Кибербезопасность, Терминалы и Стелс-зона

**Цель:** Объединить образовательные ИБ-квизы (`mvp/bormotoon`), мини-игру с логическими вентилями (`docs/initial prompt.md`), ослабление волн (`сюжет.txt`) и ночное воровство кукурузы у агро-корпорации (`docs/concept.md`).

### Задачи:
- [ ] **5.1.** Создать `QuizData.gd` (`Resource`) и перенести 3 стартовых терминала из `bormotoon`:
  - **Узел связи** (социальная инженерия: звонок в сельпо Вере).
  - **Архив** (резервное копирование и проверка целостности).
  - **Насосная** (безопасная установка патчей).
- [ ] **5.2.** Добавить режим **Логических вентилей** (`AND`, `OR`, `NOT`) для закрытия «незакрытых портов» (дыр в заборе, из которых спавнятся баги).
- [ ] **5.3.** Связать ответы с боевой системой (из `сюжет.txt`):
  - Верный ответ → терминал починен, `+8 кредитов`, следующая волна монстров ослаблена (`-20% HP`).
  - Ошибка → объяснение причины, патч не сгорает, но текущая/следующая волна DDoS-монстров выходит усиленной (`+25% HP`).
- [ ] **5.4.** Реализовать **Стелс-зону агро-корпорации** в углу карты:
  - Грядки с элитной золотой крипто-кукурузой.
  - Движущиеся лучи сканера фаервола (`Area2D` + `Polygon2D` с красным полупрозрачным шейдером).
  - Попадание игрока в луч → тревога и мгновенный спавн DDoS-бота.

### Пример кода: `world/FirewallScanner.gd`
```gdscript
class_name FirewallScanner
extends Area2D

@export var patrol_points: Array[Vector2] = []
@export var speed: float = 90.0
var _target_idx := 0

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	if patrol_points.is_empty():
		return
	var target := patrol_points[_target_idx]
	global_position = global_position.move_toward(target, speed * delta)
	if global_position.distance_to(target) < 4.0:
		_target_idx = (_target_idx + 1) % patrol_points.size()

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		EventBus.notification_requested.emit("ТРЕВОГА ФАЕРВОЛА! Обнаружен взлом периметра!", true)
		EventBus.wave_difficulty_modified.emit(1.2, "firewall_alert")
```

---

## Этап 6. Боевая система, Волны, Враги и Босс-файты

**Цель:** Объединить цикл День/Ночь и 10 волн из `mvp/godot` с двумя типами поведения врагов из `mvp/mosunova` (Воры кукурузы и DDoS-боты) и сюжетным босс-файтом с хакерами и троллями.

### Задачи:
- [ ] **6.1.** Создать базовый класс `entities/enemies/EnemyBase.gd` (`CharacterBody2D`) с поддержкой двух зон попадания (из `docs/initial prompt.md`):
  - **Щит** (поглощает урон, пока не сбит; при разрушении отключается аура).
  - **Ядро питания** (при повреждении снижает скорость врага на 50%).
- [ ] **6.2.** Реализовать архетипы врагов:
  - `BugThief` (Вор из `mosunova` / `bormotoon`): ищет ближайшую зрелую кукурузу, ворует её, избегает боя, если не загнан в угол.
  - `DDoSBot`: идёт напрямую к игроку или Избе, атакует модули ГГ.
  - `TrojanGolem`: тяжёлый танк, ломает стены и конвейеры.
  - `HackerBoss` (волна 10): прорывает турели, призывает миньонов, сбрасывает уникальное оружие биома.
- [ ] **6.3.** Реализовать разрушение и ремонт построек/стен (закрыть пробел из `mvp/godot/ПРОЧИТАЙ МЕНЯ.txt`). При смерти андроида он восстанавливается дома, но деревня получает повреждения, которые нужно чинить.

---

## Этап 7. Сюжет, Квесты, NPC и Локальная LLM (Ollama)

**Цель:** Оживить кибер-деревню: добавить квест Старика-Механика (`story_and_plot.txt`), Сельпо Веры (`bormotoon`), HR-терминал и чат с сотрудниками через локальную LLM (`docs/initial prompt.md`).

### Задачи:
- [ ] **7.1.** Реализовать `systems/QuestManager.gd` с поддержкой флагов и этапов:
  - **Основная арка:** починить 3 терминала → очистить поля от багов → нанять помощника → улучшить дом → отбить 10-ю волну (Босса).
  - **Побочный квест «Починить старый генератор» (Старик-Механик в Мастерской):** принести 2 патча + 5 кредитов → скорость завода ×2 → награда: бесплатный апгрейд дома + 10 кредитов.
- [ ] **7.2.** Сделать функциональными все 7 зданий из `mvp/godot`:
  - **Таверна** (выбор класса героя) и **Оружейная** (покупка оружия) — перенести.
  - **Лавка семян** — покупка редких семян биомов.
  - **Лаборатория** — апгрейды модулей ГГ и исследование патчей.
  - **Мастерская** — Старик-Механик + Планшет рисования дронов.
  - **Майнер** (пассивные кредиты) и **Башня** (дальняя оборона).
- [ ] **7.3.** Реализовать **HR-терминал и чат с сотрудниками**:
  - Персонажи: *Ленивый Джун*, *Параноидальный Безопасник*, *Выгоревший Сисадмин*.
  - Подключение к локальной **Ollama** (`http://localhost:11434/v1/chat/completions`) через `HTTPRequest` с системным промптом персонажа.
  - Обязательный **офлайн-фоллбэк** (заготовленный пул характерных фраз), если сервер недоступен или нет интернета.

### Пример кода: `systems/LLMClient.gd`
```gdscript
class_name LLMClient
extends Node

signal reply_received(npc_name: String, text: String)

@export var endpoint_url := "http://localhost:11434/v1/chat/completions"
@export var model_name := "llama3.2"
@export var timeout_sec := 8.0

var _http: HTTPRequest

const FALLBACKS := {
	"junior": [
		"У меня локально всё работало! Наверное, кэш на конвейере протух.",
		"Я почти починил этот баг, просто отошёл за кофе... на три часа."
	],
	"secops": [
		"Без 2FA я тебя даже в курятник не пущу! Где твой аппаратный токен?",
		"Подозрительный трафик на грядке 4. Рекомендую сжечь кукурузу и сменить пароль."
	],
	"sysadmin": [
		"Не трогай серверную, пока она гудит. Перестанет гудеть — тогда и зови.",
		"Патч накатил, конвейер перезагрузил. С тебя две кружки крипто-кукурузы."
	]
}

func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = timeout_sec
	add_child(_http)

func ask_npc(npc_id: String, system_prompt: String, user_message: String) -> void:
	var body := {
		"model": model_name,
		"messages": [
			{"role": "system", "content": system_prompt},
			{"role": "user", "content": user_message}
		],
		"stream": false
	}
	var headers := ["Content-Type: application/json"]
	var err := _http.request(endpoint_url, headers, HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		_emit_fallback(npc_id)
		return
	var result: Array = await _http.request_completed
	var response_code: int = result[1]
	var raw_body: PackedByteArray = result[3]
	if response_code != 200:
		_emit_fallback(npc_id)
		return
	var json: Variant = JSON.parse_string(raw_body.get_string_from_utf8())
	if json is Dictionary and json.has("choices") and json["choices"].size() > 0:
		var content: String = str(json["choices"][0]["message"]["content"]).strip_edges()
		reply_received.emit(npc_id, content)
	else:
		_emit_fallback(npc_id)

func _emit_fallback(npc_id: String) -> void:
	var pool: Array = FALLBACKS.get(npc_id, ["Связь с сервером нестабильна..."])
	reply_received.emit(npc_id, pool[randi() % pool.size()])
```

---

## Этап 8. UI/UX, Арт, Звук и Мобильное управление

**Цель:** Заменить программные кнопки из `mvp/godot` на стильный киберпанк/пиксель-арт интерфейс (с поддержкой тёмной темы / Liquid Glass), добавить звук и управление для Android.

### Задачи:
- [ ] **8.1.** Создать единую `Theme` (`assets/ui/kernel_theme.tres`) с моноширинным пиксельным шрифтом (поддержка кириллицы) и палитрой студии (`#142242`, `#2149A1`, `#7199F1`, `#EFFE74`).
- [ ] **8.2.** Сверстать HUD в `ui/HUD.tscn`:
  - Верхняя панель: ресурсы, день/волна, индикаторы модулей (CPU / GPU / Power), здоровье ГГ и Избы.
  - Нижняя панель (Хотбар 1–6): Рука, Конвейер (`R` — поворот), Завод, Турель, Оружие, Снести.
  - Боковой сворачиваемый журнал квестов и мини-карта участков.
- [ ] **8.3.** Добавить адаптивный слой сенсорного управления (`TouchScreenButton` / виртуальный стик), автоматически включающийся при `DisplayServer.is_touchscreen_available()`.
- [ ] **8.4.** Создать `autoload/AudioManager.gd`:
  - Фоновая 8-bit музыка (день / ночная волна / босс) с плавным кроссфейдом (`Tween`).
  - SFX (посадка, сбор, выстрел, удар, сирена тревоги, успех терминала) + слайдеры громкости в меню паузы.
- [ ] **8.5.** Подключить спрайт-листы от Арт-отдела (замена цветных `draw_rect` на `Sprite2D` / `AnimatedSprite2D`).

---

## Этап 9. Тестирование, Оптимизация и Экспорт

**Цель:** Обеспечить стабильность сборки на ПК, Android и в Web, расширив существующий headless-тест `mvp/godot/tests/smoke.gd`.

### Задачи:
- [ ] **9.1.** Расширить `tests/smoke.gd` новыми проверками:
  - Модульные повреждения (GPU < 50% включает глитч, Power < 50% снижает скорость).
  - Расчёт статов дрона из `DronePainter` и спавн на карте.
  - Прохождение квиза терминала (верный ответ ослабляет волну, неверный — усиливает).
  - Квест Старика-Механика (выдача, сдача ресурсов, ускорение завода).
  - Отклонение повреждённого JSON в `SaveManager.load_game()`.
- [ ] **9.2.** Запускать автотесты в CI (GitHub Actions) или локально командой:
  ```bash
  godot --headless --path . --script res://tests/smoke.gd
  ```
- [ ] **9.3.** Настроить пресеты экспорта (`export_presets.cfg`):
  - **Windows / Linux:** `.exe` / `.x86_64` (основная сборка).
  - **Android:** `.apk` (с включённым Touch-интерфейсом и `gl_compatibility`).
  - **Web (HTML5):** для публикации на GitHub Pages рядом с материалами спринтов.

---

## 📊 Критерии готовности релиза (Definition of Done v1.0)

1. Игра запускается без ошибок в Godot 4.4+ (Desktop, Mobile, Web).
2. Полностью проходим основной сюжетный цикл: ферма → конвейеры и завод → патчи → 3 терминала → квест Старика-Механика → рисование помощника → апгрейд дома → 10 волн и Босс.
3. Работают модульные повреждения с CRT-шейдером и стелс-зона корпорации.
4. Чат с нанятыми NPC работает как с локальной Ollama, так и в офлайн-режиме.
5. Все автоматические тесты в `tests/smoke.gd` проходят с `TEST_ERRORS=0`.