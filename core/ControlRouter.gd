extends Node

## Only the current transfer ticket can commit or cancel an interaction.
enum Mode { ON_FOOT, ENTERING, DRIVING, EXITING }
enum Actor { NONE, PLAYER, VEHICLE }

signal mode_changed(previous: Mode, current: Mode)

var _mode := Mode.ON_FOOT
var _ticket := 0


func active_actor() -> Actor:
	match _mode:
		Mode.ON_FOOT:
			return Actor.PLAYER
		Mode.DRIVING:
			return Actor.VEHICLE
	return Actor.NONE


func begin_transfer(target: Actor) -> int:
	if target == Actor.VEHICLE and _mode == Mode.ON_FOOT:
		_ticket += 1
		_change(Mode.ENTERING)
	elif target == Actor.PLAYER and _mode == Mode.DRIVING:
		_ticket += 1
		_change(Mode.EXITING)
	else:
		return 0
	return _ticket


func finish_transfer(ticket: int, success: bool) -> bool:
	if ticket != _ticket:
		return false
	match _mode:
		Mode.ENTERING:
			_change(Mode.DRIVING if success else Mode.ON_FOOT)
		Mode.EXITING:
			_change(Mode.ON_FOOT if success else Mode.DRIVING)
		_:
			return false
	return true


func recover_on_foot() -> void:
	# World must first place the player at a validated fallback.
	_ticket += 1
	if _mode != Mode.ON_FOOT:
		_change(Mode.ON_FOOT)


func _change(next: Mode) -> void:
	var previous := _mode
	_mode = next
	mode_changed.emit(previous, next)
