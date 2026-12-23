extends Node

const Router = preload("res://core/ControlRouter.gd")
const HOLD_SECONDS := 2.0
const STOP_EPSILON := 0.05

signal look(delta_pixels: Vector2)
signal distance_pressed
signal pause_changed(paused: bool)
signal foot_input(movement: Vector2, sprint: bool, jump: bool)
signal vehicle_input(steering: float, throttle_brake: float, handbrake: bool)
signal shift_requested(direction: int)
signal interact_pressed
signal recovery_requested

@onready var router: Router = $"../ControlRouter"
# The vehicle supplies its speed in m/s when available. Unknown speed blocks recovery.
var speed_provider: Callable
var challenge := ""
var pause_on_focus_loss := true
var _jump := false
var _interact := false
var _holding := false
var _elapsed := 0.0
var _recapture := false


func _ready() -> void:
	router.mode_changed.connect(_reset)


func _reset(_previous := 0, _current := 0) -> void:
	_jump = false
	_interact = false
	_holding = false
	_elapsed = 0.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and pause_on_focus_loss:
		_pause(true)


func _pause(value: bool) -> void:
	if get_tree().paused == value:
		return
	_reset()
	if value:
		_recapture = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif _recapture:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().paused = value
	pause_changed.emit(value)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		_pause(not get_tree().paused)
		get_viewport().set_input_as_handled()
	if event.is_action_released("recover_car"):
		_holding = false
		_elapsed = 0.0


func _unhandled_input(event: InputEvent) -> void:
	var actor := router.active_actor()
	if get_tree().paused or actor == Router.Actor.NONE:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look.emit(event.screen_relative)
	if actor==Router.Actor.VEHICLE and challenge!="countdown":
		if event.is_action_pressed("gear_up"):
			shift_requested.emit(1)
		elif event.is_action_pressed("gear_down"):
			shift_requested.emit(-1)
	if event.is_action_pressed("camera_distance"):
		distance_pressed.emit()
	if event.is_action_pressed("interact"):
		_interact = true
	if actor == Router.Actor.PLAYER and event.is_action_pressed("jump"):
		_jump = true
	if actor == Router.Actor.VEHICLE and challenge == "" and event.is_action_pressed("recover_car"):
		_holding = true


func _physics_process(delta: float) -> void:
	if get_tree().paused or router.active_actor() == Router.Actor.NONE:
		return
	if challenge != "":
		_holding = false
		_elapsed = 0.0
	if challenge=="countdown" and router.active_actor()==Router.Actor.PLAYER:
		foot_input.emit(Vector2.ZERO,false,false)
		_jump = false
		_interact = false
		return
	if challenge == "passing":
		_jump = false
		_interact = false
		return
	if _interact:
		_interact = false
		interact_pressed.emit()
	var x := Input.get_axis("move_left", "move_right")
	var y := Input.get_axis("move_forward", "move_back")
	match router.active_actor():
		Router.Actor.PLAYER:
			var jump := _jump
			_jump = false
			foot_input.emit(Vector2(x, y).limit_length(), Input.is_action_pressed("sprint"), jump)
		Router.Actor.VEHICLE:
			vehicle_input.emit(x, -y, Input.is_action_pressed("handbrake"))
			if _holding:
				var speed := float(speed_provider.call()) if speed_provider.is_valid() else INF
				if not is_finite(speed) or absf(speed) > STOP_EPSILON:
					_elapsed = 0.0
					return
				_elapsed += delta
				if _elapsed + 0.000001 >= HOLD_SECONDS:
					_holding = false
					_elapsed = 0.0
					recovery_requested.emit()
