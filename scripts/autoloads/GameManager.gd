## GameManager.gd
## Global singleton for game state, signals, and cross-system communication.
extends Node

signal game_started
signal game_paused(is_paused: bool)
signal mass_gained(amount: float)

enum GameState { MENU, PLAYING, PAUSED }

var state: GameState = GameState.MENU
var score: int = 0
var depth_reached: int = 0
var mass_collected: float = 0.0


func start_game() -> void:
	score = 0
	depth_reached = 0
	mass_collected = 0.0
	state = GameState.PLAYING
	game_started.emit()


func add_mass(amount: float) -> void:
	mass_collected += amount
	mass_gained.emit(amount)


func set_paused(paused: bool) -> void:
	if state == GameState.PLAYING and paused:
		state = GameState.PAUSED
	elif state == GameState.PAUSED and not paused:
		state = GameState.PLAYING
	get_tree().paused = paused
	game_paused.emit(paused)


func add_score(points: int) -> void:
	score += points


func update_depth(y: int) -> void:
	if y > depth_reached:
		depth_reached = y
