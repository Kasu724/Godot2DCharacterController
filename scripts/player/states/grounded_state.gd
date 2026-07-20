extends "res://scripts/player/player_state.gd"


func physics_update(delta: float) -> StringName:
	player.is_wall_sliding = false
	apply_vertical_motion(delta)
	apply_horizontal_motion(delta)
	return &""


func after_move() -> void:
	if not player.is_on_floor():
		player.change_state(AIRBORNE)
