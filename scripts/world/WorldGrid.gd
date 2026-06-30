## WorldGrid.gd
## Manages and renders a 2D grid of tiles (voxel-style).
## Rendering is done via _draw() for performance — no per-tile nodes.
class_name WorldGrid
extends Node2D

const TILE_SIZE: int = 4

# --- Tile Types ---

enum TileType {
	AIR,
	EXCAVATED,   ## Passable dark void left behind after digging
	GRASS,
	DIRT,
	STONE,
	DEEP_STONE,  ## Darker stone layer, mid-depth
	OBSIDIAN,    ## Dense purple rock, deepest layer
	COAL,
	IRON_ORE,
	GOLD_ORE,
	BEDROCK,
}

## Static data per tile type: display name, base color, hardness, friction, weight, mass.
## hardness: damage points required to break (0 = indestructible or passable)
## friction:  surface friction coefficient (0.0–1.0)
## weight:    relative heaviness (affects physics / collapse)
## mass:      kg equivalent per tile unit
const TILE_DATA: Dictionary = {
	TileType.AIR:      { "name": "Air",       "color": Color(0.518, 0.667, 0.911, 1.0), "hardness": 0,  "friction": 0.00, "weight": 0,   "mass": 0.0   },
	TileType.EXCAVATED:{ "name": "Excavated", "color": Color(0.31764707, 0.20784314, 0.20784314),    "hardness": 0,  "friction": 0.00, "weight": 0,   "mass": 0.0   },
	TileType.GRASS:    { "name": "Grass",     "color": Color(0.22, 0.62, 0.22),          "hardness": 1,  "friction": 0.70, "weight": 10,  "mass": 4.0   },
	TileType.DIRT:     { "name": "Dirt",      "color": Color(0.50, 0.34, 0.18),          "hardness": 2,  "friction": 0.60, "weight": 20,  "mass": 8.0  },
	TileType.STONE:      { "name": "Stone",      "color": Color(0.48, 0.48, 0.50),          "hardness": 8,  "friction": 0.50, "weight": 80,  "mass": 15.0  },
	TileType.DEEP_STONE: { "name": "Deep Stone", "color": Color(0.28, 0.30, 0.38),          "hardness": 16, "friction": 0.50, "weight": 120, "mass": 22.0  },
	TileType.OBSIDIAN:   { "name": "Obsidian",   "color": Color(0.30, 0.10, 0.38),          "hardness": 30, "friction": 0.45, "weight": 200, "mass": 35.0  },
	TileType.COAL:       { "name": "Coal",        "color": Color(0.18, 0.18, 0.20),          "hardness": 4,  "friction": 0.45, "weight": 60,  "mass": 8.0   },
	TileType.IRON_ORE: { "name": "Iron Ore",  "color": Color(0.72, 0.42, 0.28),          "hardness": 45, "friction": 0.55, "weight": 120, "mass": 100.0 },
	TileType.GOLD_ORE: { "name": "Gold Ore",  "color": Color(0.92, 0.80, 0.10),          "hardness": 30, "friction": 0.40, "weight": 180, "mass": 150.0 },
	TileType.BEDROCK:  { "name": "Bedrock",   "color": Color(0.12, 0.12, 0.14),          "hardness": 0,  "friction": 0.80, "weight": 999, "mass": 999.0 },
}

# --- Grid Configuration ---

@export var grid_width: int = 150
@export var grid_height: int = 500

## Tile border darkness (0 = no border, 0.2 = subtle border).
@export_range(0.0, 0.5) var border_alpha: float = 00.0

var _grid: Array[Array] = []

# --- Terrain noise ---

## Surface noise: bumpy grass/dirt boundary.
var _surface_noise: FastNoiseLite
## Depth noise: smooth underground layer transitions.
var _depth_noise: FastNoiseLite

const SURFACE_AMPLITUDE: int = 8   ## ±tiles variation on the grass row
const DIRT_AMPLITUDE: int    = 3   ## ±tiles variation on dirt thickness
const DEEP_STONE_AMPLITUDE: int = 14  ## ±tiles variation on DEEP_STONE transition
const OBSIDIAN_AMPLITUDE: int   = 10  ## ±tiles variation on OBSIDIAN transition

# --- Signals ---

signal tile_changed(grid_pos: Vector2i, new_type: TileType)
signal tile_excavated(grid_pos: Vector2i, tile_type: TileType, mass: float)

# --- Damage state ---

## Accumulated drill damage per tile. Key: Vector2i, Value: float.
var _tile_damage: Dictionary = {}

# --- Lifecycle ---

func _ready() -> void:
	randomize()
	_generate_world()
	queue_redraw()


func _draw() -> void:
	for y in range(grid_height):
		for x in range(grid_width):
			_draw_tile(x, y)


func _draw_tile(x: int, y: int) -> void:
	var rect  := Rect2(x * TILE_SIZE, y * TILE_SIZE, TILE_SIZE, TILE_SIZE)
	var color : Color = TILE_DATA[_grid[y][x]]["color"]
	draw_rect(rect, color)
	if border_alpha > 0.0:
		draw_rect(rect, Color(0.0, 0.0, 0.0, border_alpha), false)

# --- World Generation ---

## Blob counts and tile sizes per ore type.
## Each blob grows organically from a random nucleus via frontier expansion.
@export_range(1, 100) var coal_max_blobs: int = 5
@export_range(1, 100) var coal_min_tiles: int = 4
@export_range(1, 200) var coal_max_tiles: int = 14

@export_range(1, 100) var iron_max_blobs: int = 5
@export_range(1, 100) var iron_min_tiles: int = 3
@export_range(1, 200) var iron_max_tiles: int = 10

@export_range(1, 100) var gold_max_blobs: int = 5
@export_range(1, 100) var gold_min_tiles: int = 2
@export_range(1, 200) var gold_max_tiles: int = 7

func _generate_world() -> void:
	_surface_noise = FastNoiseLite.new()
	_surface_noise.seed = randi()
	_surface_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_surface_noise.frequency = 0.018

	_depth_noise = FastNoiseLite.new()
	_depth_noise.seed = randi()
	_depth_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_depth_noise.frequency = 0.008   ## smoother underground boundaries

	_grid.clear()
	for y in range(grid_height):
		var row: Array[int] = []
		for x in range(grid_width):
			row.append(_base_tile_at(x, y))
		_grid.append(row)
	_place_ore_clusters()


func _surface_row(x: int) -> int:
	return grid_height / 4 + int(_surface_noise.get_noise_2d(float(x), 0.0) * SURFACE_AMPLITUDE)

func _dirt_end_row(x: int) -> int:
	var thickness := 4 + int((_surface_noise.get_noise_2d(float(x), 500.0) * 0.5 + 0.5) * DIRT_AMPLITUDE)
	return _surface_row(x) + thickness

func _deep_stone_row(x: int) -> int:
	var base := int(grid_height * 0.55)
	return base + int(_depth_noise.get_noise_2d(float(x), 0.0) * DEEP_STONE_AMPLITUDE)

func _obsidian_row(x: int) -> int:
	var base := int(grid_height * 0.78)
	return base + int(_depth_noise.get_noise_2d(float(x), 500.0) * OBSIDIAN_AMPLITUDE)


func _base_tile_at(x: int, y: int) -> TileType:
	var surface_y := _surface_row(x)
	if y < surface_y:
		return TileType.AIR
	if y == surface_y:
		return TileType.GRASS
	if y <= _dirt_end_row(x):
		return TileType.DIRT
	if y >= grid_height - 1:
		return TileType.BEDROCK
	if y >= _obsidian_row(x):
		return TileType.OBSIDIAN
	if y >= _deep_stone_row(x):
		return TileType.DEEP_STONE
	return TileType.STONE


## Places ore blobs by growing organically from random nuclei.
## Each blob expands tile-by-tile from a frontier of candidates — no noise needed.
func _place_ore_clusters() -> void:
	var soil_end: int = grid_height / 4 + 5
	var underground_end: int = grid_height - 1
	var ud: int = underground_end - soil_end  # underground depth in tiles

	# Coal — shallow to mid (depth 0%–80%)
	_place_ore_blobs(TileType.COAL, coal_max_blobs, coal_min_tiles, coal_max_tiles,
		soil_end, soil_end + int(0.8 * ud))
	# Iron — mid to deep (depth 20%–100%)
	_place_ore_blobs(TileType.IRON_ORE, iron_max_blobs, iron_min_tiles, iron_max_tiles,
		soil_end + int(0.2 * ud), underground_end)
	# Gold — deepest (depth 50%–100%)
	_place_ore_blobs(TileType.GOLD_ORE, gold_max_blobs, gold_min_tiles, gold_max_tiles,
		soil_end + int(0.5 * ud), underground_end)


## Spawns `max_blobs` blobs of `tile_type` within the y range [min_y, max_y].
func _place_ore_blobs(tile_type: TileType, max_blobs: int, min_tiles: int, max_tiles: int, min_y: int, max_y: int) -> void:
	for _i in range(max_blobs):
		var cx: int = randi_range(0, grid_width - 1)
		var cy: int = randi_range(min_y, max_y)
		_grow_blob(cx, cy, randi_range(min_tiles, max_tiles), tile_type)


## Returns true for any base rock that ore blobs can replace.
static func _is_rock(tile: TileType) -> bool:
	return tile == TileType.STONE or tile == TileType.DEEP_STONE or tile == TileType.OBSIDIAN


## Grows one organic blob starting from (cx, cy).
## Randomly expands into neighboring rock tiles until tile_count is reached.
func _grow_blob(cx: int, cy: int, tile_count: int, tile_type: TileType) -> void:
	if not _in_bounds(cx, cy) or not _is_rock(_grid[cy][cx]):
		return

	# visited tracks both placed tiles and tiles already queued in frontier
	var visited := {}
	var frontier: Array[Vector2i] = []

	_grid[cy][cx] = tile_type
	visited[Vector2i(cx, cy)] = true
	_blob_push_neighbors(cx, cy, frontier, visited)

	var remaining: int = tile_count - 1
	while remaining > 0 and frontier.size() > 0:
		var idx: int = randi() % frontier.size()
		var pos: Vector2i = frontier[idx]
		frontier.remove_at(idx)
		if not _in_bounds(pos.x, pos.y) or not _is_rock(_grid[pos.y][pos.x]):
			continue
		_grid[pos.y][pos.x] = tile_type
		_blob_push_neighbors(pos.x, pos.y, frontier, visited)
		remaining -= 1

	# Seal any isolated rock pixels left enclosed inside the blob.
	_fill_blob_holes(visited, tile_type)


## Fills rock tiles that are enclosed (≥3 ore neighbors) within the blob region.
## Two passes handle gaps up to ~2 tiles wide.
func _fill_blob_holes(visited: Dictionary, tile_type: TileType) -> void:
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for _pass in range(2):
		var to_fill: Array[Vector2i] = []
		for pos: Vector2i in visited:
			if not _in_bounds(pos.x, pos.y):
				continue
			if _grid[pos.y][pos.x] != tile_type:
				continue
			for d: Vector2i in dirs:
				var npos := Vector2i(pos.x + d.x, pos.y + d.y)
				if visited.has(npos) or not _in_bounds(npos.x, npos.y):
					continue
				if not _is_rock(_grid[npos.y][npos.x]):
					continue
				var enclosed: int = 0
				for d2: Vector2i in dirs:
					var nn := Vector2i(npos.x + d2.x, npos.y + d2.y)
					if not _in_bounds(nn.x, nn.y) or _grid[nn.y][nn.x] == tile_type:
						enclosed += 1
				if enclosed >= 3:
					to_fill.append(npos)
		for p: Vector2i in to_fill:
			if _is_rock(_grid[p.y][p.x]):
				_grid[p.y][p.x] = tile_type
				visited[p] = true


## Adds the 4-directional neighbors of (x, y) to the frontier if not yet visited.
func _blob_push_neighbors(x: int, y: int, frontier: Array[Vector2i], visited: Dictionary) -> void:
	for offset in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var npos := Vector2i(x + offset.x, y + offset.y)
		if not visited.has(npos):
			visited[npos] = true
			frontier.append(npos)

# --- Public API ---

func get_tile(x: int, y: int) -> TileType:
	if not _in_bounds(x, y):
		return TileType.AIR
	return _grid[y][x]


func set_tile(x: int, y: int, tile_type: TileType) -> void:
	if not _in_bounds(x, y):
		return
	_grid[y][x] = tile_type
	queue_redraw()
	tile_changed.emit(Vector2i(x, y), tile_type)


## Removes a tile. Returns false for indestructible or already-open tiles.
func break_tile(x: int, y: int) -> bool:
	var current: TileType = get_tile(x, y)
	if current == TileType.AIR or current == TileType.EXCAVATED or current == TileType.BEDROCK:
		return false
	set_tile(x, y, TileType.EXCAVATED)
	return true


## Applies drill damage to a tile. Removes it when fully damaged, leaving EXCAVATED void.
## Does nothing on AIR, EXCAVATED, or BEDROCK.
func damage_tile(x: int, y: int, amount: float) -> void:
	var tile := get_tile(x, y)
	if tile == TileType.AIR or tile == TileType.EXCAVATED or tile == TileType.BEDROCK:
		return
	var hardness: float = TILE_DATA[tile]["hardness"]
	var pos := Vector2i(x, y)
	_tile_damage[pos] = _tile_damage.get(pos, 0.0) + amount
	if _tile_damage[pos] >= hardness:
		var mass: float = TILE_DATA[tile]["mass"]
		_tile_damage.erase(pos)
		set_tile(x, y, TileType.EXCAVATED)
		tile_excavated.emit(pos, tile, mass)


## Returns true for any tile that physically blocks movement.
## AIR and EXCAVATED are both passable; everything else is solid.
static func is_solid(tile: TileType) -> bool:
	return tile != TileType.AIR and tile != TileType.EXCAVATED


func world_to_grid(world_pos: Vector2) -> Vector2i:
	return Vector2i(int(world_pos.x / TILE_SIZE), int(world_pos.y / TILE_SIZE))


func grid_to_world_center(grid_pos: Vector2i) -> Vector2:
	return Vector2(
		grid_pos.x * TILE_SIZE + TILE_SIZE * 0.5,
		grid_pos.y * TILE_SIZE + TILE_SIZE * 0.5
	)

# --- Private Helpers ---

func _in_bounds(x: int, y: int) -> bool:
	return x >= 0 and x < grid_width and y >= 0 and y < grid_height
