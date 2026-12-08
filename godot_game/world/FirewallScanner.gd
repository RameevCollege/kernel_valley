extends Area2D
class_name FirewallScanner

@export var patrol_points: Array[Vector2] = []
@export var speed: float = 90.0
@export var beam_width: float = 60.0
@export var beam_length: float = 300.0
@export var detection_range: float = 300.0

var _target_idx: int = 0
var _beam_polygon: Polygon2D
var _beam_collision: CollisionPolygon2D
var _beam_shader: ShaderMaterial
var _alerted: bool = false
var _alert_cooldown: float = 0.0

func _ready() -> void:
	# Create beam visualization
	_beam_polygon = Polygon2D.new()
	_beam_polygon.color = Color(1.0, 0.12, 0.12, 0.38)
	add_child(_beam_polygon)
	
	# Create matching CollisionPolygon2D so Area2D body_entered triggers reliably
	_beam_collision = CollisionPolygon2D.new()
	add_child(_beam_collision)
	
	# Create shader for animated beam
	_beam_shader = ShaderMaterial.new()
	_beam_shader.shader = _create_beam_shader()
	_beam_polygon.material = _beam_shader
	
	body_entered.connect(_on_body_entered)
	
	# Setup default patrol if empty
	if patrol_points.is_empty():
		_setup_default_patrol()
	
	if not patrol_points.is_empty() and global_position == Vector2.ZERO:
		global_position = patrol_points[0]
	
	# Detect player on layer 1 (default) or layer 2
	collision_layer = 0
	collision_mask = 1 | (1 << 1)
	monitoring = true
	
	_update_beam()
	queue_redraw()

func _create_beam_shader() -> Shader:
	var shader_code := """
	shader_type canvas_item;
	
	uniform float time : hint_range(0.0, 1000.0) = 0.0;
	uniform vec4 beam_color : source_color = vec4(1.0, 0.1, 0.1, 0.42);
	
	void fragment() {
		float pulse = sin(time * 8.0) * 0.25 + 0.75;
		vec4 color = beam_color;
		color.a *= pulse;
		
		// Scanline effect
		float scan = sin(UV.y * 50.0 + time * 20.0) * 0.2 + 0.8;
		color.rgb *= scan;
		
		COLOR = color;
	}
	"""
	var shader := Shader.new()
	shader.code = shader_code
	return shader

func _setup_default_patrol() -> void:
	# Patrol around corporate stealth zone (top-right area)
	patrol_points = [
		Vector2(800, 200),
		Vector2(1000, 200),
		Vector2(1000, 400),
		Vector2(800, 400),
	]

func _physics_process(delta: float) -> void:
	if patrol_points.is_empty():
		return
	
	var target := patrol_points[_target_idx]
	global_position = global_position.move_toward(target, speed * delta)
	
	if global_position.distance_to(target) < 4.0:
		_target_idx = (_target_idx + 1) % patrol_points.size()
	
	_update_beam()
	queue_redraw()
	
	if _alert_cooldown > 0.0:
		_alert_cooldown -= delta
	else:
		# Also check geometric cone in case beam sweeps over a stationary player
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player != null and is_position_in_beam(player.global_position):
			_trigger_alarm(player)

func _update_beam() -> void:
	var beam_angle := 0.0
	var player := get_tree().get_first_node_in_group("player") as Node2D
	
	if player != null:
		var to_player := (player.global_position - global_position).normalized()
		beam_angle = atan2(to_player.y, to_player.x)
	else:
		beam_angle = sin(Time.get_ticks_msec() / 1000.0) * PI * 0.5
	
	var points := PackedVector2Array()
	points.append(Vector2.ZERO)
	
	var num_segments := 10
	var half_angle := deg_to_rad(beam_width * 0.5)
	
	for i in range(num_segments + 1):
		var angle := beam_angle - half_angle + (half_angle * 2.0 * i / num_segments)
		var dir := Vector2(cos(angle), sin(angle))
		points.append(dir * beam_length)
	
	_beam_polygon.polygon = points
	if _beam_collision != null:
		_beam_collision.polygon = points
	
	if _beam_shader != null:
		_beam_shader.set_shader_parameter("time", fmod(Time.get_ticks_msec() / 1000.0, 1000.0))

func _draw() -> void:
	# Draw stealth zone bounds in local space
	var bounds := get_stealth_zone_bounds()
	var local_rect := Rect2(bounds.position - global_position, bounds.size)
	draw_rect(local_rect, Color(1.0, 0.08, 0.08, 0.08), true)
	draw_rect(local_rect, Color(1.0, 0.2, 0.2, 0.55), false, 2.0)
	
	# Draw scanner emitter drone
	draw_circle(Vector2.ZERO, 10.0, Color(0.95, 0.15, 0.15, 0.9))
	draw_arc(Vector2.ZERO, 14.0, 0.0, TAU, 20, Color(1.0, 0.4, 0.4, 0.8), 2.0)
	
	# Draw crisp red cone outline
	if _beam_polygon != null and _beam_polygon.polygon.size() >= 3:
		draw_polyline(_beam_polygon.polygon, Color(1.0, 0.25, 0.25, 0.7), 1.5, true)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and _alert_cooldown <= 0.0:
		_trigger_alarm(body)

func _trigger_alarm(player: Node2D) -> void:
	_alerted = true
	_alert_cooldown = 5.0
	
	EventBus.notification_requested.emit("ТРЕВОГА ФАЕРВОЛА! Обнаружен взлом периметра!", true)
	EventBus.wave_difficulty_modified.emit(1.25, "firewall_alert")
	
	var bot := _spawn_ddos_bot_near(player.global_position)
	if bot != null:
		EventBus.enemy_spawned.emit(bot)
	
	# Visual feedback
	if _beam_shader != null:
		_beam_shader.set_shader_parameter("beam_color", Color(1.0, 0.85, 0.1, 0.6))
		var tween := create_tween()
		tween.tween_method(
			func(c: Color): _beam_shader.set_shader_parameter("beam_color", c),
			Color(1.0, 0.85, 0.1, 0.6),
			Color(1.0, 0.1, 0.1, 0.42),
			1.0
		)

func _spawn_ddos_bot_near(pos: Vector2) -> Node2D:
	var world := get_parent()
	if world != null and world.has_method("_spawn_ddos_bot"):
		return world._spawn_ddos_bot(pos)
	return null

func is_position_in_beam(pos: Vector2) -> bool:
	var to_pos := pos - global_position
	var dist := to_pos.length()
	
	if dist > beam_length:
		return false
	if dist < 8.0:
		return true
	
	var beam_angle := 0.0
	var player := get_tree().get_first_node_in_group("player") as Node2D
	
	if player != null:
		var to_player := (player.global_position - global_position).normalized()
		beam_angle = atan2(to_player.y, to_player.x)
	else:
		beam_angle = sin(Time.get_ticks_msec() / 1000.0) * PI * 0.5
	
	var pos_angle := atan2(to_pos.y, to_pos.x)
	var diff := absf(pos_angle - beam_angle)
	diff = fmod(diff + PI, 2.0 * PI) - PI
	
	return absf(diff) < deg_to_rad(beam_width * 0.5)

func get_stealth_zone_bounds() -> Rect2:
	return Rect2(750, 150, 300, 300)

func has_elite_corn() -> bool:
	return true
