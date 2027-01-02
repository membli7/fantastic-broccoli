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
var recall_allowed: Callable
var challenge := ""
var pause_on_focus_loss := true
var pad_device := -1
var hold_stop := false
# Keep the touch stick separate so lifting it never releases a held pedal.
var touch_pedal := 0.0
var _jump := false
var _interact := false
var _holding := false
var _elapsed := 0.0
var _recapture := false


func _ready() -> void:
	router.mode_changed.connect(_reset)
	Input.joy_connection_changed.connect(_pad_connection)


func _pad_connection(device: int, connected: bool) -> void:
	if not connected and device == pad_device:
		pad_device = -1
		_pause(true)


func _reset(_previous := 0, _current := 0) -> void:
	hold_stop = false
	touch_pedal = 0.0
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
	if (event is InputEventJoypadButton and event.pressed) or (event is InputEventJoypadMotion and absf(event.axis_value)>0.2):
		pad_device = event.device
	elif (event is InputEventKey and event.pressed) or event is InputEventScreenTouch:
		pad_device = -1
	if event.is_action_pressed("pause_game"):
		_pause(not get_tree().paused)
		get_viewport().set_input_as_handled()
	if event.is_action_released("recover_car"):
		_holding = false
		_elapsed = 0.0


func can_recall() -> bool:
	return challenge == "" and router.active_actor() == Router.Actor.PLAYER and recall_allowed.is_valid() and recall_allowed.call()


func recovery_progress() -> float:
	return _elapsed / HOLD_SECONDS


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
	if challenge == "" and event.is_action_pressed("recover_car") and (actor == Router.Actor.VEHICLE or can_recall()):
		_holding = true


func _physics_process(delta: float) -> void:
	if get_tree().paused or router.active_actor() == Router.Actor.NONE:
		_holding = false
		_elapsed = 0.0
		return
	if challenge != "" or (_holding and router.active_actor() == Router.Actor.PLAYER and not can_recall()):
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
	var orbit := Input.get_vector("pad_look_left","pad_look_right","pad_look_up","pad_look_down")
	if not orbit.is_zero_approx():
		look.emit(orbit * 750.0 * delta)
	var x := Input.get_axis("move_left", "move_right")
	var y := Input.get_axis("move_forward", "move_back")
	match router.active_actor():
		Router.Actor.PLAYER:
			var jump := _jump
			_jump = false
			var stick := Input.get_vector("pad_left","pad_right","pad_up","pad_down")
			foot_input.emit((Vector2(x, y)+stick).limit_length(), Input.is_action_pressed("sprint"), jump)
		Router.Actor.VEHICLE:
			# Separate triggers from walking. Brake wins even when a second thumb
			# is holding gas or nitro, without selecting reverse at a stop.
			var gas := maxf(Input.get_action_strength("move_forward"),Input.get_action_strength("pad_gas"))
			var brake := maxf(Input.get_action_strength("move_back"),Input.get_action_strength("pad_brake"))
			gas = maxf(gas,touch_pedal)
			brake = maxf(brake,-touch_pedal)
			hold_stop = gas>0 and brake>0
			var steering := clampf(x+Input.get_axis("pad_left","pad_right"),-1,1)
			vehicle_input.emit(steering, -brake if brake>0 else gas, Input.is_action_pressed("handbrake"))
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
