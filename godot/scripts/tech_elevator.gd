extends Node3D
class_name TechElevator
## Lightweight moving platform for the technology venue's annex.

const LOWER_Y := 0.28
const UPPER_Y := 4.30
const TRAVEL_SECONDS := 2.4
const DECK_TOP_OFFSET := 0.08

@onready var car: Node3D = $Car
var _moving := false


func travel_to_stop(stop: int, visitor: CharacterBody3D) -> void:
	if _moving or stop < 0 or stop > 1:
		return
	var target_y := UPPER_Y if stop == 1 else LOWER_Y
	if absf(car.position.y - target_y) < 0.03:
		return
	_moving = true
	var rides_car := _visitor_is_on_car(visitor)
	if rides_car:
		visitor.set_physics_process(false)
		visitor.velocity = Vector3.ZERO
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.set_parallel(true)
	tween.tween_property(car, "position:y", target_y, TRAVEL_SECONDS)
	if rides_car:
		tween.tween_property(visitor, "global_position:y", target_y + DECK_TOP_OFFSET, TRAVEL_SECONDS)
	tween.set_parallel(false)
	tween.tween_callback(_finish_trip.bind(visitor if rides_car else null))


func ride_to_stop(stop: int, visitor: CharacterBody3D) -> void:
	## The station button is a one-step interaction: call the lift, board, and ride
	## to the opposite floor without requiring a second hidden control.
	if _moving or stop < 0 or stop > 1 or visitor == null:
		return
	_moving = true
	visitor.set_physics_process(false)
	visitor.velocity = Vector3.ZERO
	var boarding_y := LOWER_Y if visitor.global_position.y < 2.2 else UPPER_Y
	if absf(car.position.y - boarding_y) > 0.03:
		var call_tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		call_tween.tween_property(car, "position:y", boarding_y, TRAVEL_SECONDS)
		call_tween.tween_callback(_board_visitor.bind(stop, visitor))
	else:
		_board_visitor(stop, visitor)


func ride_from_platform(visitor: CharacterBody3D) -> void:
	if visitor == null:
		return
	var stop := 1 if visitor.global_position.y < 2.2 else 0
	ride_to_stop(stop, visitor)


func _board_visitor(stop: int, visitor: CharacterBody3D) -> void:
	if visitor == null or not is_instance_valid(visitor):
		_moving = false
		return
	var deck_position := car.global_position + Vector3(0.0, DECK_TOP_OFFSET, 0.0)
	var board_tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	board_tween.tween_property(visitor, "global_position", deck_position, 0.45)
	board_tween.tween_callback(_depart_with_visitor.bind(stop, visitor))


func _depart_with_visitor(stop: int, visitor: CharacterBody3D) -> void:
	if visitor == null or not is_instance_valid(visitor):
		_moving = false
		return
	var target_y := UPPER_Y if stop == 1 else LOWER_Y
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.set_parallel(true)
	tween.tween_property(car, "position:y", target_y, TRAVEL_SECONDS)
	tween.tween_property(visitor, "global_position:y", target_y + DECK_TOP_OFFSET, TRAVEL_SECONDS)
	tween.set_parallel(false)
	tween.tween_callback(_finish_trip.bind(visitor))


func _visitor_is_on_car(visitor: CharacterBody3D) -> bool:
	if visitor == null or not is_instance_valid(visitor):
		return false
	var local := car.to_local(visitor.global_position)
	return absf(local.x) <= 0.92 and absf(local.z) <= 0.78 and absf(local.y) <= 0.75


func _finish_trip(visitor: CharacterBody3D) -> void:
	if visitor != null and is_instance_valid(visitor):
		visitor.velocity = Vector3.ZERO
		visitor.set_physics_process(true)
	_moving = false
