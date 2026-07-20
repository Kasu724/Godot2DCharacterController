extends "res://scripts/player/player_state.gd"


func physics_update(delta: float) -> StringName:
	if not should_wall_slide():
		player.is_wall_sliding = false
		return surface_state()
	player.is_wall_sliding = true
	player.velocity.y = player.wall_slide_speed
	apply_vertical_motion(delta)
	apply_horizontal_motion(delta)
	return &""


func after_move() -> void:
	if player.is_on_floor():
		player.change_state(GROUNDED)
