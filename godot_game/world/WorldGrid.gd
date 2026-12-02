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

# Atlas coordinates for different tile types
enum GroundAtlas {
	VOID = 0,
	BASE_LIGHT = 1,
	BASE_DARK = 2,
	FARM = 3,
}

# Build atlas coordinates (x, y) in the atlas texture
const BuildAtlas: Dictionary = {
	"HOUSE": Vector2i(0, 0),
	"BUNKER": Vector2i(1, 0),
	"TERMINAL": Vector2i(2, 0),
	"SHOP": Vector2i(3, 0),
	"WORKSHOP": Vector2i(4, 0),
	"BELT": Vector2i(5, 0),
	"FACTORY": Vector2i(6, 0),
	"TURRET": Vector2i(7, 0),
	"MINER": Vector2i(8, 0),
	"TOWER": Vector2i(9, 0),
	"SEED_SHOP": Vector2i(10, 0),
	"LAB": Vector2i(11, 0),
}

const DecorAtlas: Dictionary = {
	"TREE": Vector2i(0, 1),
}

# Preload BuildingData
@onready var building_data_preload: Resource = preload("res://data/definitions/BuildingData.gd").new()

func _ready() -> void:
	# Set static instance for global access
	instance = self
	
	_setup_tilesets()
	_setup_astar()
	_generate_biome_ground()
	_place_fixed_structures()
	_generate_perimeter_trees()
	_sync_walkability()
	
	# Connect to GameState signals
	GameState.unlocked_plots = unlocked_plots
	GameState.plot_buildings = plot_buildings

func _setup_tilesets() -> void:
	# Create a simple TileSet programmatically for visualization
	var tileset = TileSet.new()
	
	# Create a single tile source with colored textures
	var tile_source = TileSetAtlasSource.new()
	tile_source.texture = _create_atlas_texture()
	tile_source.margins = Vector2i(0, 0)
	tile_source.separation = Vector2i(0, 0)
	tile_source.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	tileset.add_source(tile_source, 0)
	
	# Assign to all layers
	ground_layer.tile_set = tileset.duplicate()
	farm_layer.tile_set = tileset.duplicate()
	build_layer.tile_set = tileset.duplicate()
	decor_layer.tile_set = tileset.duplicate()

func _create_atlas_texture() -> ImageTexture:
	# Create a texture atlas with colored tiles
	var atlas_size = Vector2i(16 * TILE_SIZE, 2 * TILE_SIZE)
	var image = Image.create(atlas_size.x, atlas_size.y, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	
	# Ground tiles (row 0)
	_draw_tile(image, 0, 0, Color("080d14"))  # VOID
	_draw_tile(image, 1, 0, Color("101c28"))  # BASE_LIGHT (biome 0)
	_draw_tile(image, 2, 0, Color("142533"))  # BASE_DARK (biome 0 lightened)
	_draw_tile(image, 3, 0, Color("1d3542"))  # FARM
	
	# Build tiles (row 0 continued)
	_draw_tile(image, 4, 0, Color("2c2745"))  # HOUSE
	_draw_tile(image, 5, 0, Color("555770"))  # BUNKER
	_draw_tile(image, 6, 0, Color("e0a852"))  # TERMINAL
	_draw_tile(image, 7, 0, Color("28324d"))  # SHOP/WORKSHOP
	_draw_tile(image, 8, 0, Color("4488ff"))  # BELT
	_draw_tile(image, 9, 0, Color("ff8844"))  # FACTORY
	_draw_tile(image, 10, 0, Color("ff4444")) # TURRET
	_draw_tile(image, 11, 0, Color("44ff44")) # MINER
	_draw_tile(image, 12, 0, Color("aaaaff")) # TOWER
	_draw_tile(image, 13, 0, Color("ffaa44")) # SEED_SHOP
	_draw_tile(image, 14, 0, Color("aa44ff")) # LAB
	
	# Decor tiles (row 1)
	_draw_tile(image, 0, 1, Color("245544"))  # TREE
	
	return ImageTexture.create_from_image(image)

func _draw_tile(image: Image, x: int, y: int, color: Color) -> void:
	var rect = Rect2i(x * TILE_SIZE, y * TILE_SIZE, TILE_SIZE, TILE_SIZE)
	image.fill_rect(rect, color)

func _setup_astar() -> void:
	astar.region = Rect2i(Vector2i(0, 0), MAP_SIZE)
	astar.cell_size = Vector2i(TILE_SIZE, TILE_SIZE)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	astar.update()

func _generate_biome_ground() -> void:
	var biome = GameState.biome_index
	var base_color = biome_colors[biome]
	var dark_color = base_color.lightened(0.045)
	
	# Use a deterministic pattern based on seed
	var rng = RandomNumberGenerator.new()
	rng.seed = GameState.seed
	
	for y in range(MAP_SIZE.y):
		for x in range(MAP_SIZE.x):
			var cell = Vector2i(x, y)
			var owned = is_cell_owned(cell)
			
			if not owned:
				# Unowned cells - dark void
				ground_layer.set_cell(cell, 0, Vector2i(GroundAtlas.VOID, 0))
				continue
			
			# Checkerboard pattern for owned cells
			var is_dark = (x + y) % 2 == 0
			var atlas_x = GroundAtlas.BASE_DARK if is_dark else GroundAtlas.BASE_LIGHT
			ground_layer.set_cell(cell, 0, Vector2i(atlas_x, 0))
	
	# Mark farm area on farm layer
	for y in range(8, 18):
		for x in range(4, 16):
			if is_cell_owned(Vector2i(x, y)):
				farm_layer.set_cell(Vector2i(x, y), 0, Vector2i(GroundAtlas.FARM, 0))

func _place_fixed_structures() -> void:
	# House
	for y in range(house_rect.size.y):
		for x in range(house_rect.size.x):
			var cell = Vector2i(house_rect.position.x + x, house_rect.position.y + y)
			if is_cell_owned(cell):
				build_layer.set_cell(cell, 0, BuildAtlas["HOUSE"])
	
	# Bunker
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
	
	# Shop, Workshop positions (from bormotoon)
	var shop_pos = Vector2i(8, 4)
	var workshop_pos = Vector2i(12, 4)
	if is_cell_owned(shop_pos):
		build_layer.set_cell(shop_pos, 0, BuildAtlas["SHOP"])
	if is_cell_owned(workshop_pos):
		build_layer.set_cell(workshop_pos, 0, BuildAtlas["WORKSHOP"])

func _generate_perimeter_trees() -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = GameState.seed + 1000
	
	for y in range(1, MAP_SIZE.y - 1):
		for x in range(1, MAP_SIZE.x - 1):
			# Perimeter only
			var on_perimeter = (y == 1 or y == MAP_SIZE.y - 2 or x == 1 or x == MAP_SIZE.x - 2)
			if on_perimeter and rng.randf() < 0.48:
				var cell = Vector2i(x, y)
				if is_cell_owned(cell) and build_layer.get_cell_source_id(cell) == -1:
					decor_layer.set_cell(cell, 0, DecorAtlas["TREE"])

func is_cell_owned(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= MAP_SIZE.x or cell.y >= MAP_SIZE.y:
		return false
	var plot_idx = get_plot_index(cell)
	return plot_idx < unlocked_plots.size() and unlocked_plots[plot_idx]

func get_plot_index(cell: Vector2i) -> int:
	return (cell.x / PLOT_W) + 4 * (cell.y / PLOT_H)

func get_plot_rect(plot_index: int) -> Rect2i:
	if plot_index < 0 or plot_index >= NUM_PLOTS:
		return Rect2i()
	var px = (plot_index % 4) * PLOT_W
	var py = (plot_index / 4) * PLOT_H
	return Rect2i(px, py, PLOT_W, PLOT_H)

func _sync_walkability() -> void:
	for y in range(MAP_SIZE.y):
		for x in range(MAP_SIZE.x):
			var cell = Vector2i(x, y)
			var is_solid = not is_cell_owned(cell)
			
			# Check for buildings on build layer
			if build_layer.get_cell_source_id(cell) != -1:
				var atlas = build_layer.get_cell_atlas_coords(cell)
				# Factory blocks movement
				if atlas == BuildAtlas["FACTORY"]:
					is_solid = true
				# Bunker blocks
				elif cell == bunker_position:
					is_solid = true
				# Terminals block
				elif terminal_positions.has(cell):
					is_solid = true
			
			astar.set_point_solid(cell, is_solid)

func unlock_plot(plot_index: int) -> bool:
	if plot_index < 0 or plot_index >= NUM_PLOTS:
		return false
	if unlocked_plots[plot_index]:
		return false
	
	# Check adjacency
	var adjacent = false
	var plot_rect = get_plot_rect(plot_index)
	var center = Vector2i(plot_rect.position.x + PLOT_W / 2, plot_rect.position.y + PLOT_H / 2)
	
	for other_idx in range(NUM_PLOTS):
		if unlocked_plots[other_idx]:
			var other_rect = get_plot_rect(other_idx)
			var other_center = Vector2i(other_rect.position.x + PLOT_W / 2, other_rect.position.y + PLOT_H / 2)
			var dist = abs(center.x - other_center.x) + abs(center.y - other_center.y)
			if dist <= max(PLOT_W, PLOT_H) + 5:
				adjacent = true
				break
	
	if not adjacent and plot_index != 0:
		EventBus.notification_requested.emit("Сначала открой соседний участок", true)
		return false
	
	var cost = _get_plot_cost(plot_index)
	if not GameState.spend_credits(cost):
		EventBus.notification_requested.emit("Не хватает кредитов", true)
		return false
	
	unlocked_plots[plot_index] = true
	GameState.unlocked_plots = unlocked_plots
	
	# Reveal ground for new plot
	_reveal_plot_ground(plot_index)
	_sync_walkability()
	
	EventBus.notification_requested.emit("Участок %d открыт" % (plot_index + 1), false)
	return true

func _get_plot_cost(plot_index: int) -> int:
	var costs = [0, 150, 280, 420, 600, 900, 1400, 2200]
	if plot_index < costs.size():
		return costs[plot_index]
	return costs[costs.size() - 1] * pow(1.5, plot_index - costs.size() + 1)

func _reveal_plot_ground(plot_index: int) -> void:
	var rect = get_plot_rect(plot_index)
	var biome = GameState.biome_index
	var base_color = biome_colors[biome]
	var dark_color = base_color.lightened(0.045)
	
	for y in range(rect.size.y):
		for x in range(rect.size.x):
			var cell = Vector2i(rect.position.x + x, rect.position.y + y)
			var is_dark = (cell.x + cell.y) % 2 == 0
			var atlas_x = GroundAtlas.BASE_DARK if is_dark else GroundAtlas.BASE_LIGHT
			ground_layer.set_cell(cell, 0, Vector2i(atlas_x, 0))
			
			# Add farm texture if in farm area
			if cell.x >= 4 and cell.x < 16 and cell.y >= 8 and cell.y < 18:
				farm_layer.set_cell(cell, 0, Vector2i(GroundAtlas.FARM, 0))

func place_building(cell: Vector2i, building_type: int) -> bool:
	if not is_cell_owned(cell):
		return false
	
	var plot_idx = get_plot_index(cell)
	if plot_buildings[plot_idx] != -1:
		EventBus.notification_requested.emit("На этом участке уже есть здание", true)
		return false
	
	# Check if cell is in factory zone for factory/belt
	if building_type in [0, 1]:  # belt, factory
		if not factory_zone_rect.has_point(cell):
			EventBus.notification_requested.emit("Конвейеры и заводы только на заводской зоне", true)
			return false
	
	var building_data = _get_building_data(building_type)
	if building_data == null:
		return false
	
	if not GameState.spend_credits(building_data.cost):
		EventBus.notification_requested.emit("Не хватает кредитов", true)
		return false
	
	# Place building visual
	var atlas = _get_building_atlas(building_type)
	build_layer.set_cell(cell, 0, atlas)
	
	# Track building
	if building_type == 1:  # factory
		# Only one factory allowed
		for existing in plot_buildings:
			if existing == 1:
				EventBus.notification_requested.emit("Уже есть завод", true)
				return false
	
	plot_buildings[plot_idx] = building_type
	GameState.plot_buildings = plot_buildings
	
	# Add to conveyor system if belt or factory
	if building_type == 0:  # belt
		_add_conveyor_node(cell)
	elif building_type == 1:  # factory
		_add_factory_node(cell)
	elif building_type == 2:  # turret
		# Turret handled by entity system
		pass
	
	_sync_walkability()
	EventBus.notification_requested.emit("Построено: %s" % building_data.display_name, false)
	return true

func remove_building(cell: Vector2i) -> bool:
	if not is_cell_owned(cell):
		return false
	
	var source_id = build_layer.get_cell_source_id(cell)
	if source_id == -1:
		return false
	
	var atlas = build_layer.get_cell_atlas_coords(cell)
	
	# Refund cost
	var building_type = _get_building_type_from_atlas(atlas)
	if building_type >= 0:
		var building_data = _get_building_data(building_type)
		if building_data:
			var refund = building_data.cost
			GameState.add_credits(refund)
	
	build_layer.erase_cell(cell)
	
	var plot_idx = get_plot_index(cell)
	if plot_idx >= 0 and plot_idx < plot_buildings.size():
		plot_buildings[plot_idx] = -1
		GameState.plot_buildings = plot_buildings
	
	# Remove from conveyor system
	_remove_conveyor_node(cell)
	_remove_factory_node(cell)
	
	_sync_walkability()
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
	return Vector2i(0, 0)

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
	var data = preload("res://data/definitions/BuildingData.gd").new()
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
	var key = "%d,%d" % [cell.x, cell.y]
	conveyor_nodes[key] = {"type": 0, "direction": Vector2i(1, 0), "item": -1}

func _remove_conveyor_node(cell: Vector2i) -> void:
	var key = "%d,%d" % [cell.x, cell.y]
	conveyor_nodes.erase(key)

func _add_factory_node(cell: Vector2i) -> void:
	var key = "%d,%d" % [cell.x, cell.y]
	factory_nodes[key] = {"input_buffer": 0, "output_buffer": 0, "progress": 0.0}

func _remove_factory_node(cell: Vector2i) -> void:
	var key = "%d,%d" % [cell.x, cell.y]
	factory_nodes.erase(key)

func get_conveyor_nodes() -> Dictionary:
	return conveyor_nodes

func get_factory_nodes() -> Dictionary:
	return factory_nodes

func find_path(start: Vector2i, end: Vector2i) -> Array[Vector2i]:
	if not astar.has_point(start) or not astar.has_point(end):
		return []
	var path = astar.get_id_path(start, end)
	if path.is_empty():
		return []
	# Convert point IDs to Vector2i
	var result = []
	for id in path:
		result.append(astar.get_point_position(id))
	return result

func world_to_cell(world_pos: Vector2) -> Vector2i:
	return Vector2i(int(world_pos.x / TILE_SIZE), int(world_pos.y / TILE_SIZE))

func cell_to_world(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * TILE_SIZE, cell.y * TILE_SIZE)

func get_biome_at(cell: Vector2i) -> int:
	return GameState.biome_index