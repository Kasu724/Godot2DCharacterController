extends "res://scripts/player/states/airborne_state.gd"


func physics_update(delta: float) -> StringName:
	if player.wall_jump_timer <= 0.0:
		return AIRBORNE
	return super.physics_update(delta)
