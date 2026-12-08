extends Node2D
class_name WorldGrid

const TILE_SIZE: int = 32
const MAP_SIZE: Vector2i = Vector2i(60, 40)
const PLOT_W: int = 15
const PLOT_H: int = 20
const NUM_PLOTS: int = 8

# Static instance reference for global access
static var instance: WorldGrid = null

@onready var ground_layer: TileMapLayer = $GroundLayer
@onready var farm_layer: TileMapLayer = $FarmLayer
@onready var build_layer: TileMapLayer = $BuildLayer
@onready var decor_layer: TileMapLayer = $DecorLayer

var astar: AStarGrid2D = AStarGrid2D.new()
var unlocked_plots: Array[bool] = [true, false, false, false, false, false, false, false]
var plot_buildings: Array[int] = [-1, -1, -1, -1, -1, -1, -1, -1]

var biome_colors: Array[Color] = [
	Color("101c28"),  # Cyber Village
	Color("33281f"),  # Desert
	Color("1d3542"),  # Tundra
	Color("1b302b"),  # Swamp
]

var biome_accent_colors: Array[Color] = [
	Color("33d8ef"),
	Color("e8a838"),
	Color("89d8ec"),
	Color("f977ce"),
]

var building_positions: Dictionary = {}  # plot_index -> Vector2i (top-left of building)
var terminal_positions: Array[Vector2i] = []
var bunker_position: Vector2i = Vector2i(15, 9)
var factory_zone_rect: Rect2i = Rect2i(16, 8, 6, 3)  # x, y, w, h
var house_rect: Rect2i = Rect2i(4, 4, 3, 2)
var shop_position: Vector2i = Vector2i(8, 4)
var workshop_position: Vector2i = Vector2i(12, 4)

# Click-to-move visualization
var active_move_path: Array[Vector2i] = []

# Wild Web procedural features (generated via FastNoiseLite)
var _wild_web_cells: Dictionary = {}  # Vector2i -> int (0: waste, 1: mainframe, 2: wild_corn)
var _noise: FastNoiseLite = FastNoiseLite.new()

# Atlas coordinates for different tile types
enum GroundAtlas {
	VOID = 0,
	BASE_LIGHT = 1,
	BASE_DARK = 2,
	FARM = 3,
}

# Build atlas coordinates (x, y) in the atlas texture
const BuildAtlas: Dictionary = {
	"HOUSE": Vector2i(4, 0),
	"BUNKER": Vector2i(5, 0),
	"TERMINAL": Vector2i(6, 0),
	"SHOP": Vector2i(7, 0),
	"WORKSHOP": Vector2i(8, 0),
	"BELT": Vector2i(9, 0),
	"FACTORY": Vector2i(10, 0),
	"TURRET": Vector2i(11, 0),
	"ANTIVIRUS": Vector2i(1, 1),
	"MINER": Vector2i(12, 0),
	"TOWER": Vector2i(13, 0),
	"SEED_SHOP": Vector2i(14, 0),
	"LAB": Vector2i(15, 0),
}

const DecorAtlas: Dictionary = {
	"TREE": Vector2i(0, 1),
}

# Preload BuildingData
@onready var building_data_preload: Resource = preload("res://data/definitions/BuildingData.gd").new()

func _ready() -> void:
	instance = self
	
	# Ensure TileMapLayers render behind WorldGrid._draw()
	ground_layer.z_index = -4
	farm_layer.z_index = -3
	build_layer.z_index = -2
	decor_layer.z_index = -1
	
	_setup_tilesets()
	_setup_astar()
	_generate_wild_web()
	_generate_biome_ground()
	_place_fixed_structures()
	_generate_perimeter_trees()
	_sync_walkability()
	
	GameState.unlocked_plots = unlocked_plots
	GameState.plot_buildings = plot_buildings
	
	if EventBus.has_signal("biome_changed"):
		EventBus.biome_changed.connect(_on_biome_changed)
	
	queue_redraw()

func _on_biome_changed(_biome_index: int) -> void:
	_setup_tilesets()
	_generate_biome_ground()
	queue_redraw()

func _setup_tilesets() -> void:
	var tileset := TileSet.new()
	tileset.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	
	var tile_source := TileSetAtlasSource.new()
	tile_source.texture = _create_atlas_texture()
	tile_source.margins = Vector2i(0, 0)
	tile_source.separation = Vector2i(0, 0)
	tile_source.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	
	# Explicitly register every tile in the 16x2 atlas so TileMapLayers render them
	for y in range(2):
		for x in range(16):
			tile_source.create_tile(Vector2i(x, y))
	
	tileset.add_source(tile_source, 0)
	
	ground_layer.tile_set = tileset.duplicate()
	farm_layer.tile_set = tileset.duplicate()
	build_layer.tile_set = tileset.duplicate()
	decor_layer.tile_set = tileset.duplicate()

func _create_atlas_texture() -> ImageTexture:
	var atlas_size := Vector2i(16 * TILE_SIZE, 2 * TILE_SIZE)
	var image := Image.create(atlas_size.x, atlas_size.y, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	
	var biome: int = clampi(GameState.biome_index, 0, biome_colors.size() - 1)
	var base_color: Color = biome_colors[biome]
	var dark_color: Color = base_color.lightened(0.06)
	
	# Ground tiles (row 0, cols 0-3)
	_draw_tile(image, GroundAtlas.VOID, 0, Color("070c12"))
	_draw_tile(image, GroundAtlas.BASE_LIGHT, 0, base_color)
	_draw_tile(image, GroundAtlas.BASE_DARK, 0, dark_color)
	_draw_tile(image, GroundAtlas.FARM, 0, Color("1c2f3b"))
	
	# Build tiles (row 0, cols 4-15) - load sprites if available, fallback to solid colors
	_draw_sprite_or_color(image, BuildAtlas["HOUSE"], "res://assets/sprites/buildings/house.png", Color("2c2745"))
	_draw_sprite_or_color(image, BuildAtlas["BUNKER"], "res://assets/sprites/buildings/bunker.png", Color("555770"))
	_draw_sprite_or_color(image, BuildAtlas["TERMINAL"], "res://assets/sprites/buildings/terminal.png", Color("e0a852"))
	_draw_sprite_or_color(image, BuildAtlas["SHOP"], "res://assets/sprites/buildings/seed_shop.png", Color("28324d"))
	_draw_sprite_or_color(image, BuildAtlas["WORKSHOP"], "res://assets/sprites/buildings/workshop.png", Color("334466"))
	_draw_sprite_or_color(image, BuildAtlas["BELT"], "res://assets/sprites/buildings/belt.png", Color("2a528a"))
	_draw_sprite_or_color(image, BuildAtlas["FACTORY"], "res://assets/sprites/buildings/factory.png", Color("c96a2b"))
	_draw_sprite_or_color(image, BuildAtlas["TURRET"], "res://assets/sprites/buildings/turret.png", Color("b83548"))
	_draw_sprite_or_color(image, BuildAtlas["MINER"], "res://assets/sprites/buildings/miner.png", Color("359955"))
	_draw_sprite_or_color(image, BuildAtlas["TOWER"], "res://assets/sprites/buildings/tower.png", Color("6677cc"))
	_draw_sprite_or_color(image, BuildAtlas["SEED_SHOP"], "res://assets/sprites/buildings/seed_shop.png", Color("cc8833"))
	_draw_sprite_or_color(image, BuildAtlas["LAB"], "res://assets/sprites/buildings/lab.png", Color("8833cc"))
	
	# Decor tiles (row 1)
	_draw_tile(image, DecorAtlas["TREE"].x, DecorAtlas["TREE"].y, Color("1d4a3a"))
	_draw_tile(image, 1, 1, Color("1a4a2a"))
	
	return ImageTexture.create_from_image(image)

func _draw_tile(image: Image, x: int, y: int, color: Color) -> void:
	var rect := Rect2i(x * TILE_SIZE, y * TILE_SIZE, TILE_SIZE, TILE_SIZE)
	image.fill_rect(rect, color)

func _draw_sprite_or_color(atlas_image: Image, atlas_pos: Vector2i, sprite_path: String, fallback_color: Color) -> void:
	_draw_tile(atlas_image, atlas_pos.x, atlas_pos.y, fallback_color)
	if ResourceLoader.exists(sprite_path):
		var tex := load(sprite_path) as Texture2D
		if tex != null:
			var src_img := tex.get_image()
			if src_img != null:
				if src_img.get_format() != Image.FORMAT_RGBA8:
					src_img.convert(Image.FORMAT_RGBA8)
				if src_img.get_width() != TILE_SIZE or src_img.get_height() != TILE_SIZE:
					src_img.resize(TILE_SIZE, TILE_SIZE, Image.INTERPOLATE_NEAREST)
				atlas_image.blit_rect(src_img, Rect2i(0, 0, TILE_SIZE, TILE_SIZE), atlas_pos * TILE_SIZE)

func _setup_astar() -> void:
	astar.region = Rect2i(Vector2i.ZERO, MAP_SIZE)
	astar.cell_size = Vector2(TILE_SIZE, TILE_SIZE)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	astar.update()

func _generate_wild_web() -> void:
	_wild_web_cells.clear()
	_noise.seed = GameState.seed
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_noise.frequency = 0.14
	
	for y in range(MAP_SIZE.y):
		for x in range(MAP_SIZE.x):
			var cell := Vector2i(x, y)
			var val: float = _noise.get_noise_2d(float(x), float(y))
			if val > 0.35:
				_wild_web_cells[cell] = 1  # Abandoned mainframe
			elif val < -0.35:
				_wild_web_cells[cell] = 2  # Wild corn patch
			elif absf(val) > 0.22:
				_wild_web_cells[cell] = 0  # Spam wasteland

func _generate_biome_ground() -> void:
	for y in range(MAP_SIZE.y):
		for x in range(MAP_SIZE.x):
			var cell := Vector2i(x, y)
			if not is_cell_owned(cell):
				ground_layer.set_cell(cell, 0, Vector2i(GroundAtlas.VOID, 0))
				continue
			
			var is_dark := (x + y) % 2 == 0
			var atlas_x := GroundAtlas.BASE_DARK if is_dark else GroundAtlas.BASE_LIGHT
			ground_layer.set_cell(cell, 0, Vector2i(atlas_x, 0))
	
	# Mark farm area on farm layer
	for y in range(8, 18):
		for x in range(4, 16):
			var cell := Vector2i(x, y)
			if is_cell_owned(cell):
				farm_layer.set_cell(cell, 0, Vector2i(GroundAtlas.FARM, 0))

func _place_fixed_structures() -> void:
	# House (4,4 to 6,5)
	for y in range(house_rect.size.y):
		for x in range(house_rect.size.x):
			var cell := Vector2i(house_rect.position.x + x, house_rect.position.y + y)
			if is_cell_owned(cell):
				build_layer.set_cell(cell, 0, BuildAtlas["HOUSE"])
	
	# Bunker (15,9)
	build_layer.set_cell(bunker_position, 0, BuildAtlas["BUNKER"])
	
	# Terminals (from bormotoon)
	terminal_positions = [
		Vector2i(19, 4),   # Comms
		Vector2i(19, 14),  # Archive
		Vector2i(5, 14),   # Pump
	]
	
	for pos in terminal_positions:
		if is_cell_owned(pos):
			build_layer.set_cell(pos, 0, BuildAtlas["TERMINAL"])
	
	# Shop and Workshop positions (from bormotoon)
	if is_cell_owned(shop_position):
		build_layer.set_cell(shop_position, 0, BuildAtlas["SHOP"])
	if is_cell_owned(workshop_position):
		build_layer.set_cell(workshop_position, 0, BuildAtlas["WORKSHOP"])

func _generate_perimeter_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = GameState.seed + 1000
	
	for y in range(1, MAP_SIZE.y - 1):
		for x in range(1, MAP_SIZE.x - 1):
			var on_perimeter := (y == 1 or y == MAP_SIZE.y - 2 or x == 1 or x == MAP_SIZE.x - 2)
			if on_perimeter and rng.randf() < 0.48:
				var cell := Vector2i(x, y)
				if is_cell_owned(cell) and build_layer.get_cell_source_id(cell) == -1:
					decor_layer.set_cell(cell, 0, DecorAtlas["TREE"])

func is_cell_owned(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= MAP_SIZE.x or cell.y >= MAP_SIZE.y:
		return false
	var plot_idx := get_plot_index(cell)
	return plot_idx < unlocked_plots.size() and unlocked_plots[plot_idx]

func get_plot_index(cell: Vector2i) -> int:
	return (cell.x / PLOT_W) + 4 * (cell.y / PLOT_H)

func get_plot_rect(plot_index: int) -> Rect2i:
	if plot_index < 0 or plot_index >= NUM_PLOTS:
		return Rect2i()
	var px := (plot_index % 4) * PLOT_W
	var py := (plot_index / 4) * PLOT_H
	return Rect2i(px, py, PLOT_W, PLOT_H)

func _sync_walkability() -> void:
	for y in range(MAP_SIZE.y):
		for x in range(MAP_SIZE.x):
			var cell := Vector2i(x, y)
			var is_solid := not is_cell_owned(cell)
			
			if build_layer.get_cell_source_id(cell) != -1:
				var atlas := build_layer.get_cell_atlas_coords(cell)
				if atlas == BuildAtlas["FACTORY"] or atlas == BuildAtlas["HOUSE"] or atlas == BuildAtlas["SHOP"] or atlas == BuildAtlas["WORKSHOP"] or atlas == BuildAtlas["ANTIVIRUS"]:
					is_solid = true
				elif cell == bunker_position:
					is_solid = true
				elif terminal_positions.has(cell):
					is_solid = true
			
			if decor_layer.get_cell_source_id(cell) != -1:
				is_solid = true
			
			astar.set_point_solid(cell, is_solid)

func unlock_plot(plot_index: int) -> bool:
	if plot_index < 0 or plot_index >= NUM_PLOTS:
		return false
	if unlocked_plots[plot_index]:
		return false
	
	# Check adjacency
	var adjacent := false
	var plot_rect := get_plot_rect(plot_index)
	var center := Vector2i(plot_rect.position.x + PLOT_W / 2, plot_rect.position.y + PLOT_H / 2)
	
	for other_idx in range(NUM_PLOTS):
		if unlocked_plots[other_idx]:
			var other_rect := get_plot_rect(other_idx)
			var other_center := Vector2i(other_rect.position.x + PLOT_W / 2, other_rect.position.y + PLOT_H / 2)
			var dist: int = absi(center.x - other_center.x) + absi(center.y - other_center.y)
			if dist <= max(PLOT_W, PLOT_H) + 5:
				adjacent = true
				break
	
	if not adjacent and plot_index != 0:
		EventBus.notification_requested.emit("Сначала открой соседний участок", true)
		return false
	
	var cost := _get_plot_cost(plot_index)
	if not GameState.spend_credits(cost):
		EventBus.notification_requested.emit("Не хватает кредитов", true)
		return false
	
	unlocked_plots[plot_index] = true
	GameState.unlocked_plots = unlocked_plots
	
	_reveal_plot_ground(plot_index)
	_sync_walkability()
	queue_redraw()
	
	EventBus.notification_requested.emit("Участок %d открыт" % (plot_index + 1), false)
	return true

func _get_plot_cost(plot_index: int) -> int:
	var costs := [0, 150, 280, 420, 600, 900, 1400, 2200]
	if plot_index < costs.size():
		return costs[plot_index]
	return int(costs[costs.size() - 1] * pow(1.5, plot_index - costs.size() + 1))

func _reveal_plot_ground(plot_index: int) -> void:
	var rect := get_plot_rect(plot_index)
	for y in range(rect.size.y):
		for x in range(rect.size.x):
			var cell := Vector2i(rect.position.x + x, rect.position.y + y)
			var is_dark := (cell.x + cell.y) % 2 == 0
			var atlas_x := GroundAtlas.BASE_DARK if is_dark else GroundAtlas.BASE_LIGHT
			ground_layer.set_cell(cell, 0, Vector2i(atlas_x, 0))
			
			if cell.x >= 4 and cell.x < 16 and cell.y >= 8 and cell.y < 18:
				farm_layer.set_cell(cell, 0, Vector2i(GroundAtlas.FARM, 0))
	queue_redraw()

func place_building(cell: Vector2i, building_type: int) -> bool:
	if not is_cell_owned(cell):
		return false
	
	var plot_idx := get_plot_index(cell)
	if plot_buildings[plot_idx] != -1:
		EventBus.notification_requested.emit("На этом участке уже есть здание", true)
		return false
	
	if building_type in [0, 1]:  # belt, factory
		if not factory_zone_rect.has_point(cell):
			EventBus.notification_requested.emit("Конвейеры и заводы только на заводской зоне", true)
			return false
	
	if building_type == 1:
		for existing in plot_buildings:
			if existing == 1:
				EventBus.notification_requested.emit("Уже есть завод", true)
				return false
	
	var building_data := _get_building_data(building_type)
	if building_data == null:
		return false
	
	if not GameState.spend_credits(building_data.cost):
		EventBus.notification_requested.emit("Не хватает кредитов", true)
		return false
	
	var atlas := _get_building_atlas(building_type)
	build_layer.set_cell(cell, 0, atlas)
	
	plot_buildings[plot_idx] = building_type
	GameState.plot_buildings = plot_buildings
	
	if building_type == 0:
		_add_conveyor_node(cell)
	elif building_type == 1:
		_add_factory_node(cell)
	
	_sync_walkability()
	queue_redraw()
	EventBus.notification_requested.emit("Построено: %s" % building_data.display_name, false)
	return true

func remove_building(cell: Vector2i) -> bool:
	if not is_cell_owned(cell):
		return false
	
	var source_id := build_layer.get_cell_source_id(cell)
	if source_id == -1:
		return false
	
	var atlas := build_layer.get_cell_atlas_coords(cell)
	var building_type := _get_building_type_from_atlas(atlas)
	if building_type >= 0:
		var building_data := _get_building_data(building_type)
		if building_data:
			GameState.add_credits(building_data.cost)
	
	build_layer.erase_cell(cell)
	
	var plot_idx := get_plot_index(cell)
	if plot_idx >= 0 and plot_idx < plot_buildings.size():
		plot_buildings[plot_idx] = -1
		GameState.plot_buildings = plot_buildings
	
	_remove_conveyor_node(cell)
	_remove_factory_node(cell)
	
	_sync_walkability()
	queue_redraw()
	EventBus.notification_requested.emit("Здание удалено", false)
	return true

func _get_building_atlas(building_type: int) -> Vector2i:
	match building_type:
		0: return BuildAtlas["BELT"]
		1: return BuildAtlas["FACTORY"]
		2: return BuildAtlas["TURRET"]
		3: return BuildAtlas["MINER"]
		4: return BuildAtlas["TOWER"]
		5: return BuildAtlas["SEED_SHOP"]
		6: return BuildAtlas["LAB"]
		7: return BuildAtlas["WORKSHOP"]
	return BuildAtlas["HOUSE"]

func _get_building_type_from_atlas(atlas: Vector2i) -> int:
	match atlas:
		BuildAtlas["BELT"]: return 0
		BuildAtlas["FACTORY"]: return 1
		BuildAtlas["TURRET"]: return 2
		BuildAtlas["MINER"]: return 3
		BuildAtlas["TOWER"]: return 4
		BuildAtlas["SEED_SHOP"]: return 5
		BuildAtlas["LAB"]: return 6
		BuildAtlas["WORKSHOP"]: return 7
	return -1

func _get_building_data(building_type: int) -> Resource:
	var data := preload("res://data/definitions/BuildingData.gd").new()
	match building_type:
		0:
			data.building_id = "belt"
			data.display_name = "Конвейер"
			data.cost = 2
		1:
			data.building_id = "factory"
			data.display_name = "Завод"
			data.cost = 8
		2:
			data.building_id = "turret"
			data.display_name = "Турель"
			data.cost = 45
		3:
			data.building_id = "miner"
			data.display_name = "Майнер"
			data.cost = 350
		4:
			data.building_id = "tower"
			data.display_name = "Башня"
			data.cost = 500
		5:
			data.building_id = "seed_shop"
			data.display_name = "Лавка семян"
			data.cost = 180
		6:
			data.building_id = "lab"
			data.display_name = "Лаборатория"
			data.cost = 400
		7:
			data.building_id = "workshop"
			data.display_name = "Мастерская"
			data.cost = 550
	return data

# Conveyor system integration
var conveyor_nodes: Dictionary = {}  # "x,y" -> {type: int, direction: Vector2i, item: int}
var factory_nodes: Dictionary = {}   # "x,y" -> {input_buffer: int, output_buffer: int, progress: float}

func _add_conveyor_node(cell: Vector2i) -> void:
	var key := "%d,%d" % [cell.x, cell.y]
	conveyor_nodes[key] = {"type": 0, "direction": Vector2i(1, 0), "item": -1}

func _remove_conveyor_node(cell: Vector2i) -> void:
	var key := "%d,%d" % [cell.x, cell.y]
	conveyor_nodes.erase(key)

func _add_factory_node(cell: Vector2i) -> void:
	var key := "%d,%d" % [cell.x, cell.y]
	factory_nodes[key] = {"input_buffer": 0, "output_buffer": 0, "progress": 0.0}

func _remove_factory_node(cell: Vector2i) -> void:
	var key := "%d,%d" % [cell.x, cell.y]
	factory_nodes.erase(key)

func get_conveyor_nodes() -> Dictionary:
	return conveyor_nodes

func get_factory_nodes() -> Dictionary:
	return factory_nodes

func find_path(start: Vector2i, end: Vector2i) -> Array[Vector2i]:
	if not astar.is_in_boundsv(start) or not astar.is_in_boundsv(end):
		return []
	if astar.is_point_solid(end):
		return []
	return astar.get_id_path(start, end)

func find_adjacent_walkable(target: Vector2i, from_cell: Vector2i) -> Vector2i:
	var dirs := [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]
	var best_cell := Vector2i(-1, -1)
	var best_dist := 999999
	for d in dirs:
		var cand: Vector2i = target + d
		if astar.is_in_boundsv(cand) and not astar.is_point_solid(cand):
			var dist: int = absi(cand.x - from_cell.x) + absi(cand.y - from_cell.y)
			if dist < best_dist:
				best_dist = dist
				best_cell = cand
	return best_cell

func world_to_cell(world_pos: Vector2) -> Vector2i:
	return Vector2i(floori(world_pos.x / float(TILE_SIZE)), floori(world_pos.y / float(TILE_SIZE)))

func cell_to_world(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * TILE_SIZE, cell.y * TILE_SIZE)

func get_biome_at(_cell: Vector2i) -> int:
	return GameState.biome_index

# ============================================================================
# Visual Rendering (_draw)
# ============================================================================

func _draw() -> void:
	var font := ThemeDB.fallback_font
	var biome: int = clampi(GameState.biome_index, 0, biome_colors.size() - 1)
	var accent: Color = biome_accent_colors[biome]
	
	# 1. Wild Web procedural details on unowned / outer cells
	_draw_wild_web()
	
	# 2. Factory zone border
	var fz_rect := Rect2(
		factory_zone_rect.position.x * TILE_SIZE,
		factory_zone_rect.position.y * TILE_SIZE,
		factory_zone_rect.size.x * TILE_SIZE,
		factory_zone_rect.size.y * TILE_SIZE
	)
	draw_rect(fz_rect, Color(1.0, 0.55, 0.2, 0.08), true)
	draw_rect(fz_rect, Color(1.0, 0.55, 0.2, 0.45), false, 1.5)
	if font != null:
		draw_string(font, fz_rect.position + Vector2(4, -4), "ЗАВОДСКАЯ ЗОНА", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("f8a852"))
	
	# 3. Farm soil & 4 crop growth stages
	_draw_farm_and_crops()
	
	# 4. Conveyors, factories, turrets
	_draw_automation_nodes()
	
	# 5. Fixed structures (House, Shop, Workshop, Bunker, 3 Terminals)
	_draw_fixed_structures(font, accent)
	
	# 6. Locked plots overlay
	_draw_locked_plots(font)
	
	# 7. Active click-to-move path
	_draw_move_path()

func _draw_wild_web() -> void:
	for cell: Vector2i in _wild_web_cells.keys():
		if is_cell_owned(cell):
			continue
		var kind: int = _wild_web_cells[cell]
		var pos := cell_to_world(cell)
		match kind:
			0:  # Spam wasteland
				draw_rect(Rect2(pos + Vector2(4, 4), Vector2(TILE_SIZE - 8, TILE_SIZE - 8)), Color(0.35, 0.12, 0.45, 0.28), true)
				draw_line(pos + Vector2(6, 16), pos + Vector2(TILE_SIZE - 6, 16), Color(0.75, 0.25, 0.85, 0.35), 1.0)
			1:  # Abandoned mainframe
				draw_rect(Rect2(pos + Vector2(5, 5), Vector2(TILE_SIZE - 10, TILE_SIZE - 10)), Color(0.12, 0.22, 0.32, 0.55), true)
				draw_rect(Rect2(pos + Vector2(5, 5), Vector2(TILE_SIZE - 10, TILE_SIZE - 10)), Color(0.2, 0.65, 0.8, 0.45), false, 1.0)
				draw_circle(pos + Vector2(16, 16), 3.0, Color(0.2, 0.85, 0.95, 0.55))
			2:  # Wild corn patch
				draw_circle(pos + Vector2(10, 18), 4.0, Color(0.2, 0.55, 0.3, 0.4))
				draw_circle(pos + Vector2(20, 14), 4.0, Color(0.85, 0.72, 0.2, 0.4))

func _draw_farm_and_crops() -> void:
	for key: String in GameState.tiles.keys():
		var tile: Dictionary = GameState.tiles[key]
		var parts := key.split(",")
		if parts.size() != 2:
			continue
		var cell := Vector2i(int(parts[0]), int(parts[1]))
		if not is_cell_owned(cell):
			continue
		var pos := cell_to_world(cell)
		
		# Draw tilled soil
		if tile.get("soil", false):
			draw_rect(Rect2(pos + Vector2(2, 2), Vector2(TILE_SIZE - 4, TILE_SIZE - 4)), Color("2b1e16"), true)
			draw_line(pos + Vector2(5, 10), pos + Vector2(TILE_SIZE - 5, 10), Color("3d2b20"), 1.5)
			draw_line(pos + Vector2(5, 18), pos + Vector2(TILE_SIZE - 5, 18), Color("3d2b20"), 1.5)
			draw_line(pos + Vector2(5, 25), pos + Vector2(TILE_SIZE - 5, 25), Color("3d2b20"), 1.5)
		
		# Draw 4 crop growth stages
		var growth: float = float(tile.get("growth", -1.0))
		if growth >= 0.0:
			var ratio := clampf(growth / GameState.GROW_TIME, 0.0, 1.0)
			var center := pos + Vector2(TILE_SIZE * 0.5, TILE_SIZE * 0.5)
			if ratio < 0.33:
				# Stage 1: tiny sprout
				draw_rect(Rect2(center - Vector2(2, 4), Vector2(4, 8)), Color("4ade80"), true)
				draw_circle(center - Vector2(3, 4), 2.5, Color("86efac"))
			elif ratio < 0.66:
				# Stage 2: medium stalk
				draw_rect(Rect2(center - Vector2(2, 8), Vector2(4, 14)), Color("22c55e"), true)
				draw_rect(Rect2(center - Vector2(7, 4), Vector2(14, 3)), Color("4ade80"), true)
			elif ratio < 1.0:
				# Stage 3: tall stalk with buds
				draw_rect(Rect2(center - Vector2(3, 11), Vector2(6, 20)), Color("16a34a"), true)
				draw_rect(Rect2(center - Vector2(9, 6), Vector2(18, 4)), Color("4ade80"), true)
				draw_circle(center + Vector2(4, -5), 3.0, Color("facc15"))
			else:
				# Stage 4: ripe golden crypto-corn
				draw_rect(Rect2(center - Vector2(3, 12), Vector2(6, 22)), Color("22c55e"), true)
				draw_rect(Rect2(center - Vector2(9, 4), Vector2(18, 4)), Color("4ade80"), true)
				draw_rect(Rect2(center - Vector2(5, 12), Vector2(10, 11)), Color("facc15"), true)
				draw_rect(Rect2(center - Vector2(5, 12), Vector2(10, 11)), Color("fef08a"), false, 1.0)

func _draw_automation_nodes() -> void:
	for key: String in GameState.conveyor_nodes.keys():
		var node: Dictionary = GameState.conveyor_nodes[key]
		var parts := key.split(",")
		if parts.size() != 2:
			continue
		var cell := Vector2i(int(parts[0]), int(parts[1]))
		var pos := cell_to_world(cell)
		var center := pos + Vector2(TILE_SIZE * 0.5, TILE_SIZE * 0.5)
		var node_type: String = node.get("type", "")
		
		match node_type:
			"belt":
				draw_rect(Rect2(pos + Vector2(2, 2), Vector2(TILE_SIZE - 4, TILE_SIZE - 4)), Color("1d3557"), true)
				draw_rect(Rect2(pos + Vector2(2, 2), Vector2(TILE_SIZE - 4, TILE_SIZE - 4)), Color("4ea8de"), false, 1.5)
				# Direction arrow
				var dir: Vector2i = node.get("dir", Vector2i.RIGHT)
				var d := Vector2(dir).normalized()
				var perp := Vector2(-d.y, d.x)
				var tip := center + d * 9.0
				var left := center - d * 5.0 + perp * 6.0
				var right := center - d * 5.0 - perp * 6.0
				draw_line(center - d * 8.0, tip, Color("64ecff"), 2.0)
				draw_polygon(PackedVector2Array([tip, left, right]), PackedColorArray([Color("64ecff"), Color("64ecff"), Color("64ecff")]))
				# Item on belt
				var item: int = int(node.get("item", GameState.ItemType.NONE))
				if item != GameState.ItemType.NONE:
					var item_color := Color("facc15")
					match item:
						GameState.ItemType.PATCH: item_color = Color("38bdf8")
						GameState.ItemType.CHIP: item_color = Color("f472b6")
						GameState.ItemType.AMMO: item_color = Color("ef4444")
					draw_circle(center, 5.0, item_color)
					draw_arc(center, 5.0, 0.0, TAU, 12, Color.WHITE, 1.0)
			"factory":
				draw_rect(Rect2(pos + Vector2(2, 2), Vector2(TILE_SIZE - 4, TILE_SIZE - 4)), Color("7c2d12"), true)
				draw_rect(Rect2(pos + Vector2(2, 2), Vector2(TILE_SIZE - 4, TILE_SIZE - 4)), Color("fb923c"), false, 2.0)
				draw_circle(center, 7.0, Color("fdba74"))
				draw_circle(center, 3.0, Color("7c2d12"))
			"turret":
				draw_rect(Rect2(pos + Vector2(3, 3), Vector2(TILE_SIZE - 6, TILE_SIZE - 6)), Color("450a0a"), true)
				draw_rect(Rect2(pos + Vector2(3, 3), Vector2(TILE_SIZE - 6, TILE_SIZE - 6)), Color("f87171"), false, 1.5)
				draw_circle(center, 7.0, Color("ef4444"))
				if int(node.get("ammo_buffer", 0)) > 0:
					draw_circle(pos + Vector2(TILE_SIZE - 7, 7), 3.0, Color("facc15"))
			"antivirus":
				draw_rect(Rect2(pos + Vector2(3, 3), Vector2(TILE_SIZE - 6, TILE_SIZE - 6)), Color("0a2a1a"), true)
				draw_rect(Rect2(pos + Vector2(3, 3), Vector2(TILE_SIZE - 6, TILE_SIZE - 6)), Color("4ade80"), false, 1.5)
				draw_circle(center, 7.0, Color("22c55e"))
				draw_arc(center, 28.0, 0.0, TAU, 24, Color(0.2, 0.9, 0.4, 0.35), 1.5)

func _draw_fixed_structures(font: Font, accent: Color) -> void:
	# House (4,4,3,2)
	var h_rect := Rect2(
		house_rect.position.x * TILE_SIZE,
		house_rect.position.y * TILE_SIZE,
		house_rect.size.x * TILE_SIZE,
		house_rect.size.y * TILE_SIZE
	)
	draw_rect(h_rect, Color("241f3d"), true)
	draw_rect(h_rect, accent, false, 2.0)
	draw_rect(Rect2(h_rect.position + Vector2(10, 14), Vector2(16, 14)), Color("64ecff"), true)
	if font != null:
		draw_string(font, h_rect.position + Vector2(8, 52), "ИЗБА", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("dbf8fc"))
	
	# Shop (8,4)
	if is_cell_owned(shop_position):
		var s_pos := cell_to_world(shop_position)
		draw_rect(Rect2(s_pos + Vector2(2, 2), Vector2(TILE_SIZE - 4, TILE_SIZE - 4)), Color("1e3a5f"), true)
		draw_rect(Rect2(s_pos + Vector2(2, 2), Vector2(TILE_SIZE - 4, TILE_SIZE - 4)), Color("60a5fa"), false, 2.0)
		if font != null:
			draw_string(font, s_pos + Vector2(-6, -4), "СЕЛЬПО (B)", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("93c5fd"))
	
	# Workshop (12,4)
	if is_cell_owned(workshop_position):
		var w_pos := cell_to_world(workshop_position)
		draw_rect(Rect2(w_pos + Vector2(2, 2), Vector2(TILE_SIZE - 4, TILE_SIZE - 4)), Color("312e81"), true)
		draw_rect(Rect2(w_pos + Vector2(2, 2), Vector2(TILE_SIZE - 4, TILE_SIZE - 4)), Color("a78bfa"), false, 2.0)
		if font != null:
			draw_string(font, w_pos + Vector2(-12, -4), "МАСТЕРСКАЯ", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("c4b5fd"))
	
	# Bunker (15,9)
	var b_pos := cell_to_world(bunker_position)
	draw_rect(Rect2(b_pos + Vector2(2, 2), Vector2(TILE_SIZE - 4, TILE_SIZE - 4)), Color("334155"), true)
	draw_rect(Rect2(b_pos + Vector2(2, 2), Vector2(TILE_SIZE - 4, TILE_SIZE - 4)), Color("94a3b8"), false, 2.0)
	if font != null:
		draw_string(font, b_pos + Vector2(-6, -4), "БУНКЕР", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("e2e8f0"))
	
	# 3 Terminals
	var terminal_names := ["КОММ", "АРХИВ", "НАСОС"]
	for i in range(terminal_positions.size()):
		var t_cell := terminal_positions[i]
		if not is_cell_owned(t_cell):
			continue
		var t_pos := cell_to_world(t_cell)
		var solved := GameState.solved_terminals.has(i)
		var t_color := Color("22c55e") if solved else Color("f59e0b")
		draw_rect(Rect2(t_pos + Vector2(3, 3), Vector2(TILE_SIZE - 6, TILE_SIZE - 6)), Color("1e293b"), true)
		draw_rect(Rect2(t_pos + Vector2(3, 3), Vector2(TILE_SIZE - 6, TILE_SIZE - 6)), t_color, false, 2.0)
		draw_circle(t_pos + Vector2(TILE_SIZE * 0.5, TILE_SIZE * 0.5), 5.0, t_color)
		if font != null:
			var label_text := "%s %s" % [terminal_names[i], "✓" if solved else "!"]
			draw_string(font, t_pos + Vector2(-6, -4), label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, t_color)

func _draw_locked_plots(font: Font) -> void:
	for i in range(NUM_PLOTS):
		if unlocked_plots[i]:
			continue
		var rect := get_plot_rect(i)
		var world_rect := Rect2(
			rect.position.x * TILE_SIZE,
			rect.position.y * TILE_SIZE,
			rect.size.x * TILE_SIZE,
			rect.size.y * TILE_SIZE
		)
		draw_rect(world_rect, Color(0.02, 0.04, 0.08, 0.62), true)
		draw_rect(world_rect, Color(0.25, 0.45, 0.6, 0.45), false, 2.0)
		if font != null:
			var center := world_rect.get_center()
			draw_string(font, center - Vector2(65, 0), "УЧАСТОК %d [L]" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("64a8c8"))

func _draw_move_path() -> void:
	if active_move_path.is_empty():
		return
	for i in range(active_move_path.size()):
		var c := active_move_path[i]
		var center := cell_to_world(c) + Vector2(TILE_SIZE * 0.5, TILE_SIZE * 0.5)
		if i == active_move_path.size() - 1:
			draw_arc(center, 9.0, 0.0, TAU, 16, Color("64ecff"), 2.0)
		else:
			draw_circle(center, 2.5, Color(0.39, 0.93, 1.0, 0.55))
