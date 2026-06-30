## DrillCapsule.gd
## Player-controlled drill capsule.
## Click and drag to define the thrust vector; the capsule rotates toward movement.
## Collision resolved manually against WorldGrid — no physics bodies needed.
class_name DrillCapsule
extends CharacterBody2D

# ── Tunable ──────────────────────────────────────────────────────────────────

@export var max_speed: float = 40.0
@export var gravity: float = 60.0
@export var drill_power: float = 30.0  ## damage per second at the drill tip

## Assigned by Main.gd so the capsule can query the tile grid.
var world_grid: WorldGrid = null

# ── Visual constants (px, TILE_SIZE = 4) ─────────────────────────────────────

const BODY_RADIUS: float  = 8.0
const DRILL_LEN: float    = 14.4
const DRILL_TIP_W: float  = 8.4
const _SKIN: float        = 0.1   # inset for circumference collision probes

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
	var off := _vibration_offset
	draw_circle(off, BODY_RADIUS, COLOR_BODY)
	draw_circle(off + Vector2(0.0, -BODY_RADIUS * 0.4), BODY_RADIUS * 0.35, COLOR_WINDOW)
	_draw_drill_tip(off)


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
		var perp := Vector2.from_angle(_facing_angle + PI * 0.5)
		_vibration_offset = perp * randf_range(-VIBRATION_AMP, VIBRATION_AMP)
	else:
		_vibration_offset = _vibration_offset.lerp(Vector2.ZERO, 0.4)


func _draw_drill_tip(off: Vector2) -> void:
	# Overlaps the circle body slightly (base starts at 70% of radius).
	var tip_base := off + Vector2(0.0, BODY_RADIUS * 0.7)
	draw_colored_polygon(PackedVector2Array([
		tip_base + Vector2(0.0,          DRILL_LEN),
		tip_base + Vector2( DRILL_TIP_W, 0.0),
		tip_base + Vector2(-DRILL_TIP_W, 0.0),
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
		velocity.x = _thrust.x
		velocity.y = _thrust.y
	else:
		velocity.x = move_toward(velocity.x, 0.0, max_speed * 4.0 * delta)


func _resolve_collision(delta: float) -> void:
	var motion := velocity * delta

	var candidate_x := position + Vector2(motion.x, 0.0)
	if _overlaps_solid(candidate_x):
		velocity.x = 0.0
	else:
		position.x = candidate_x.x

	var candidate_y := position + Vector2(0.0, motion.y)
	if _overlaps_solid(candidate_y):
		velocity.y = 0.0
	else:
		position.y = candidate_y.y


func _process_drilling(delta: float) -> void:
	_is_drilling_solid = false
	if world_grid == null or not _drag_active or _thrust.length() <= 1.0:
		return

	var drill_dir := Vector2.from_angle(_facing_angle)
	var perp      := Vector2.from_angle(_facing_angle + PI * 0.5)
	var damaged   := {}

	# Axial probes: from 50% of radius outward to the tip.
	for i in range(5):
		var t := (BODY_RADIUS * 0.5) + i * (BODY_RADIUS * 0.5 + DRILL_LEN) / 4.0
		_damage_probe(position + drill_dir * t, damaged, delta)

	# Lateral probes at the circle edge so the body face also drills.
	for lateral: float in [-BODY_RADIUS * 0.65, BODY_RADIUS * 0.65]:
		_damage_probe(position + drill_dir * BODY_RADIUS + perp * lateral, damaged, delta)


func _damage_probe(probe: Vector2, damaged: Dictionary, delta: float) -> void:
	var gp := world_grid.world_to_grid(probe)
	if damaged.has(gp):
		return
	damaged[gp] = true
	if WorldGrid.is_solid(world_grid.get_tile(gp.x, gp.y)):
		_is_drilling_solid = true
	world_grid.damage_tile(gp.x, gp.y, drill_power * delta)


## Returns true if the circle body at `pos` overlaps any solid tile.
## Checks 8 points on the circumference (cardinal + diagonal).
func _overlaps_solid(pos: Vector2) -> bool:
	if world_grid == null:
		return false
	var r := BODY_RADIUS - _SKIN
	var d := r * 0.707   # cos/sin 45°
	for p: Vector2 in [
		pos + Vector2(  0.0,   -r),
		pos + Vector2(  0.0,    r),
		pos + Vector2(   -r,  0.0),
		pos + Vector2(    r,  0.0),
		pos + Vector2(   -d,   -d),
		pos + Vector2(    d,   -d),
		pos + Vector2(   -d,    d),
		pos + Vector2(    d,    d),
	]:
		var gp := world_grid.world_to_grid(p)
		if WorldGrid.is_solid(world_grid.get_tile(gp.x, gp.y)):
			return true
	return false
