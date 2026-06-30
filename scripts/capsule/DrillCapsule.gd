## DrillCapsule.gd
## Player-controlled drill capsule.
## Click and drag to define the thrust vector; the capsule rotates toward movement.
## Collision resolved manually against WorldGrid — no physics bodies needed.
class_name DrillCapsule
extends CharacterBody2D

# ── Tunable ──────────────────────────────────────────────────────────────────

@export var max_speed: float = 80.0
@export var gravity: float = 60.0
@export var drill_power: float = 30.0  ## damage per second at the drill tip

## Assigned by Main.gd so the capsule can query the tile grid.
var world_grid: WorldGrid = null

# ── Visual constants (px, TILE_SIZE = 4) ─────────────────────────────────────

const BODY_RADIUS: float     = 8.0
const DRILL_LENGTH: float    = 14.4
const DRILL_TIP_WIDTH: float = 8.4
const COLLISION_SKIN: float  = 0.1   # inset for circumference collision probes

const COLOR_BODY   := Color(0.60, 0.65, 0.70)
const COLOR_DRILL  := Color(0.85, 0.55, 0.20)
const COLOR_WINDOW := Color(0.75, 0.88, 1.0)

# ── Vibration ─────────────────────────────────────────────────────────────────

const VIBRATION_AMP: float = 0.9   ## max pixel shake perpendicular to drill axis
var _vibration_offset: Vector2 = Vector2.ZERO
var _is_drilling_solid: bool = false

# ── Input / thrust ────────────────────────────────────────────────────────────

var _drag_active: bool   = false
var _drag_start: Vector2 = Vector2.ZERO
var _thrust: Vector2     = Vector2.ZERO

# ── Orientation ───────────────────────────────────────────────────────────────

var _facing_angle: float = PI * 0.5   # PI/2 = pointing down


# ── Godot callbacks ───────────────────────────────────────────────────────────

func _process(_delta: float) -> void:
	_update_rotation()
	_update_vibration()
	queue_redraw()


func _draw() -> void:
	var draw_offset := _vibration_offset
	draw_circle(draw_offset, BODY_RADIUS, COLOR_BODY)
	draw_circle(draw_offset + Vector2(0.0, -BODY_RADIUS * 0.4), BODY_RADIUS * 0.35, COLOR_WINDOW)
	_draw_drill_tip(draw_offset)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		_handle_mouse_button(event as InputEventMouseButton)
	elif event is InputEventMouseMotion and _drag_active:
		_handle_mouse_motion(event as InputEventMouseMotion)


func _physics_process(delta: float) -> void:
	_apply_gravity(delta)
	_apply_thrust(delta)
	_resolve_collision(delta)
	_process_drilling(delta)


# ── Visual helpers ────────────────────────────────────────────────────────────

func _update_rotation() -> void:
	# Local +Y is forward, so subtract PI/2 to align with _facing_angle.
	rotation = _facing_angle - PI * 0.5


func _update_vibration() -> void:
	if _is_drilling_solid:
		var perp_dir := Vector2.from_angle(_facing_angle + PI * 0.5)
		_vibration_offset = perp_dir * randf_range(-VIBRATION_AMP, VIBRATION_AMP)
	else:
		_vibration_offset = _vibration_offset.lerp(Vector2.ZERO, 0.4)


func _draw_drill_tip(draw_offset: Vector2) -> void:
	# Overlaps the circle body slightly (base starts at 70% of radius).
	var tip_base := draw_offset + Vector2(0.0, BODY_RADIUS * 0.7)
	draw_colored_polygon(PackedVector2Array([
		tip_base + Vector2(0.0,             DRILL_LENGTH),
		tip_base + Vector2( DRILL_TIP_WIDTH, 0.0),
		tip_base + Vector2(-DRILL_TIP_WIDTH, 0.0),
	]), COLOR_DRILL)


# ── Input handlers ────────────────────────────────────────────────────────────

func _handle_mouse_button(mb: InputEventMouseButton) -> void:
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if mb.pressed:
		_drag_active = true
		_drag_start  = mb.position
		_thrust      = Vector2.ZERO
	else:
		_drag_active = false
		_thrust      = Vector2.ZERO
		velocity     = Vector2.ZERO


func _handle_mouse_motion(mm: InputEventMouseMotion) -> void:
	_thrust = (mm.position - _drag_start).limit_length(max_speed)
	if _thrust.length() > 0.5:
		_facing_angle = _thrust.angle()


# ── Physics helpers ───────────────────────────────────────────────────────────

func _apply_gravity(delta: float) -> void:
	velocity.y += gravity * delta


func _apply_thrust(delta: float) -> void:
	if _drag_active:
		velocity = _thrust
	else:
		velocity.x = move_toward(velocity.x, 0.0, max_speed * 4.0 * delta)


func _resolve_collision(delta: float) -> void:
	var motion := velocity * delta

	var candidate_x := position + Vector2(motion.x, 0.0)
	if motion.x != 0.0 and _leading_edge_overlaps_solid(candidate_x, Vector2(sign(motion.x), 0.0)):
		velocity.x = 0.0
	else:
		position.x = candidate_x.x

	var candidate_y := position + Vector2(0.0, motion.y)
	if motion.y != 0.0 and _leading_edge_overlaps_solid(candidate_y, Vector2(0.0, sign(motion.y))):
		velocity.y = 0.0
	else:
		position.y = candidate_y.y


func _process_drilling(delta: float) -> void:
	_is_drilling_solid = false
	if world_grid == null or not _drag_active or _thrust.length() <= 1.0:
		return

	var drill_dir := Vector2.from_angle(_facing_angle)
	var perp_dir  := Vector2.from_angle(_facing_angle + PI * 0.5)
	var visited_cells := {}

	# Axial probes: evenly spaced from 50% of radius out to the drill tip.
	var probe_start := BODY_RADIUS * 0.5
	var probe_range := BODY_RADIUS * 0.5 + DRILL_LENGTH
	for i in range(5):
		var reach := probe_start + i * probe_range / 4.0
		_damage_probe(position + drill_dir * reach, visited_cells, delta)

	# Lateral probes at the circle edge so the body face also drills.
	for lateral: float in [-BODY_RADIUS * 0.65, BODY_RADIUS * 0.65]:
		_damage_probe(position + drill_dir * BODY_RADIUS + perp_dir * lateral, visited_cells, delta)


func _damage_probe(probe: Vector2, visited_cells: Dictionary, delta: float) -> void:
	var grid_pos := world_grid.world_to_grid(probe)
	if visited_cells.has(grid_pos):
		return
	visited_cells[grid_pos] = true
	if WorldGrid.is_solid(world_grid.get_tile(grid_pos.x, grid_pos.y)):
		_is_drilling_solid = true
	world_grid.damage_tile(grid_pos.x, grid_pos.y, drill_power * delta)


## Returns true if the leading semicircle of the body at `pos` overlaps any solid tile.
## Probes 5 points across the half of the circumference facing `move_dir` (every 45°).
## Checking only the leading edge prevents corner-snagging when sliding along a wall.
func _leading_edge_overlaps_solid(pos: Vector2, move_dir: Vector2) -> bool:
	if world_grid == null:
		return false
	var r          := BODY_RADIUS - COLLISION_SKIN
	var base_angle := move_dir.angle()
	for i in range(5):
		var angle    := base_angle - PI * 0.5 + i * (PI * 0.25)  # sweep −90° to +90°
		var grid_pos := world_grid.world_to_grid(pos + Vector2.from_angle(angle) * r)
		if WorldGrid.is_solid(world_grid.get_tile(grid_pos.x, grid_pos.y)):
			return true
	return false
