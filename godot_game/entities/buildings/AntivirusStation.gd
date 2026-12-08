extends Area2D
class_name AntivirusStation

@export var radius: float = 96.0  # 3 tiles
@export var damage_per_sec: float = 5.0
@export var slow_factor: float = 0.6

var _damage_timer: float = 0.0
var _enemies_in_aura: Array[Node2D] = []
var _base_speeds: Dictionary = {}

func _ready() -> void:
	collision_layer = 0
	collision_mask = 1 << 2  # Enemy layer
	monitoring = true
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_setup_visual()

func _setup_visual() -> void:
	var circle := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = radius
	circle.shape = shape
	add_child(circle)

	var aura := Polygon2D.new()
	aura.color = Color(0.2, 0.9, 0.4, 0.18)
	var pts := PackedVector2Array()
	var segments := 32
	for i in range(segments + 1):
		var a := TAU * i / segments
		pts.append(Vector2(cos(a), sin(a)) * radius)
	aura.polygon = pts
	add_child(aura)

	queue_redraw()

func _physics_process(delta: float) -> void:
	_damage_timer += delta
	if _damage_timer >= 1.0:
		_damage_timer = 0.0
		for enemy in _enemies_in_aura:
			if is_instance_valid(enemy) and enemy.has_method("take_damage"):
				enemy.take_damage(damage_per_sec, global_position)

	# Apply slow to enemies currently in aura
	for enemy in _enemies_in_aura:
		if is_instance_valid(enemy):
			if not _base_speeds.has(enemy):
				_base_speeds[enemy] = enemy.speed
			enemy.speed = _base_speeds[enemy] * slow_factor

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("enemy") and not _enemies_in_aura.has(body):
		_enemies_in_aura.append(body)
		_base_speeds[body] = body.speed

func _on_body_exited(body: Node2D) -> void:
	if _enemies_in_aura.has(body):
		_enemies_in_aura.erase(body)
		if _base_speeds.has(body):
			body.speed = _base_speeds[body]
			_base_speeds.erase(body)

func _draw() -> void:
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(0.2, 0.9, 0.4, 0.5), 2.0)
