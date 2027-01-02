extends Node

signal notice(message: String)
signal car_recalled

const Router = preload("res://core/ControlRouter.gd")
@onready var router: Router = $"../Session/ControlRouter"
@onready var controls = $"../Session/GameInput"
@onready var player: CharacterBody3D = $"../World/Player"
@onready var car = $"../World/Hatchback"
@onready var rig = $"../CameraRig"
var seated := false
var lift_first := false
var reverse_blocked := false
var _steer_input := 0.0
var _throttle := 0.0
var ticket := 0
var activity: Callable
var activity_hint: Callable


func _ready() -> void:
	router.mode_changed.connect(func(_old,_new):
		reverse_blocked = false
		reset_inputs())
	controls.pause_changed.connect(func(_paused): reset_inputs())
	controls.interact_pressed.connect(request)
	controls.vehicle_input.connect(_drive)
	controls.shift_requested.connect(func(direction):
		if seated and not ticket and not car.freeze and car.gearbox:
			car.gearbox.shift(direction,car.forward_speed()))
	controls.recovery_requested.connect(_recover)
	controls.speed_provider = func(): return car.linear_velocity.length()


func reset_inputs() -> void:
	_steer_input = 0
	_throttle = 0


func _drive(turn: float, pedal: float, brake: bool) -> void:
	if seated and router.active_actor() == Router.Actor.VEHICLE:
		if controls.challenge=="countdown" or car.freeze:
			reset_inputs()
			car.park()
			return
		var speed: float = car.linear_velocity.slide(Vector3.UP).length()
		var dt := get_physics_process_delta_time()
		# The same filter in both directions makes equal taps cancel cleanly.
		var tune: Dictionary = car.handling
		# Keep the full parking lock and fade in the road tune above 8 m/s.
		var blend := smoothstep(8,30,speed)
		var response := lerpf(19,13,smoothstep(8,50,speed))*lerpf(1,tune.response,blend)
		if brake:
			_steer_input = 0
		else:
			_steer_input = lerpf(_steer_input,turn,1-exp(-response*dt))
			if absf(_steer_input)<0.001:
				_steer_input = 0
		var lock := minf(1,car.steering_range(speed)*lerpf(1,tune.lock,blend))
		var steering: float = turn if brake else _steer_input*lock
		# Feather the initial throttle, while keeping braking and lift-off immediate.
		_throttle = move_toward(_throttle,pedal,dt*tune.pedal) if pedal>0 else 0.0
		var boost := Input.is_action_pressed("sprint") or Input.is_action_pressed("pad_boost")
		# Keep braking through rest until the driver lifts. Retain this
		# across pause so a held trigger cannot reverse on resume.
		if not lift_first or pedal>=0:
			reverse_blocked = false
		elif car.forward_speed()>0.08 or controls.hold_stop:
			reverse_blocked = true
		car.drive(steering, _throttle if pedal>0 else pedal, brake, boost, controls.hold_stop or reverse_blocked)


func _slow() -> bool:
	return car.linear_velocity.length() < 0.5 and car.angular_velocity.length() < 0.5


func _ray(a: Vector3, b: Vector3, mask := 7) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(a, b, mask)
	query.exclude = [player.get_rid()]
	query.hit_from_inside = true
	return player.get_world_3d().direct_space_state.intersect_ray(query)


func _near_door() -> bool:
	var origin := player.global_position + Vector3.UP * 0.95
	for name in ["RightDoor", "LeftDoor"]:
		var door: Vector3 = car.get_node(name).global_position
		if origin.distance_to(door) <= 2.0 and _ray(origin, door).is_empty():
			return true
	return false


func request() -> void:
	if ticket or controls.challenge in ["countdown","night_wire"]:
		return
	if not seated and activity.is_valid() and activity.call():
		return
	if not _slow():
		notice.emit("Stop the car first")
		return
	if car.global_basis.y.y < 0.7:
		notice.emit("Recover the car before exiting" if seated else "Car is not upright")
		return
	if seated:
		ticket = router.begin_transfer(Router.Actor.PLAYER)
		car.park()
	elif _near_door():
		ticket = router.begin_transfer(Router.Actor.VEHICLE)
	else:
		notice.emit("Move within 2 m of a clear side door")
	if ticket:
		notice.emit("")
		# Hold exclusive ownership for one physics interval.
		player.set_physics_process(false)
		player.velocity = Vector3.ZERO
		get_tree().physics_frame.connect(_finish, CONNECT_ONE_SHOT)


func _physics_process(_delta: float) -> void:
	if seated:
		player.global_position = car.get_node("DriverSeat").global_position


func _finish() -> void:
	var valid: bool = _slow() and car.global_basis.y.y >= 0.7 and not get_tree().paused
	if seated:
		var point := _exit_point() if valid else Vector3.INF
		valid = point.is_finite()
		if not valid and not get_tree().paused:
			notice.emit("No safe exit  /  Move to open ground")
		if valid:
			player.global_position = point
			player.get_node("CollisionShape3D").disabled = false
			# Let the physics server synchronize the capsule outside the chassis.
			get_tree().physics_frame.connect(_restore_contact, CONNECT_ONE_SHOT)
			player.show()
			rig.follow(player.get_node("FollowTarget"))
			seated = false
	else:
		valid = valid and _near_door()
		if valid:
			_seat()
	player.set_physics_process(not seated)
	router.finish_transfer(ticket, valid)
	ticket = 0


func _seat() -> void:
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	player.add_collision_exception_with(car)
	player.get_node("CollisionShape3D").disabled = true
	player.hide()
	player.global_position = car.get_node("DriverSeat").global_position
	rig.follow(car.get_node("FollowTarget"), car)
	seated = true


func restore_driver() -> void:
	var restoration := router.begin_transfer(Router.Actor.VEHICLE)
	if restoration:
		_seat()
		router.finish_transfer(restoration, true)


func reset_event_player(point: Vector3) -> void:
	player.add_collision_exception_with(car)
	player.global_position = point
	player.velocity = Vector3.ZERO
	player.get_node("CollisionShape3D").disabled = false
	player.show()
	player.set_physics_process(true)
	if not get_tree().physics_frame.is_connected(_restore_contact):
		get_tree().physics_frame.connect(_restore_contact, CONNECT_ONE_SHOT)
	seated = false
	router.recover_on_foot()
	rig.follow(player.get_node("FollowTarget"))


func _restore_contact() -> void:
	if not seated:
		player.remove_collision_exception_with(car)


func _binding(action: StringName) -> String:
	if controls.pad_device>=0:
		if action=="interact":
			return "Y"
		if action=="recover_car":
			return "D-pad down"
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			if event.physical_keycode:
				return OS.get_keycode_string(event.physical_keycode)
			return event.as_text()
	return "Unbound"


func hint() -> String:
	if controls.challenge in ["passing","countdown","night_wire"]:
		return ""
	if ticket:
		return ""
	if seated:
		if not _slow():
			return ""
		var recovery := "Hold %s 2s  Recover" % _binding("recover_car")
		if controls.challenge in ["relay","last_light","heist"]:
			return "%s  Exit" % _binding("interact")
		if car.global_basis.y.y < 0.7:
			return recovery
		return "%s  Exit    /    %s" % [_binding("interact"), recovery]
	if controls.recovery_progress() > 0 and controls.can_recall():
		return "Recalling car   /   %d%%" % int(controls.recovery_progress()*100)
	if activity_hint.is_valid():
		var action: String = activity_hint.call()
		if action != "":
			return "%s  %s" % [_binding("interact"),action]
	if _slow() and car.global_basis.y.y >= 0.7 and _near_door():
		return "%s  Enter %s" % [_binding("interact"),car.MODELS[car.model]]
	if controls.can_recall():
		var key := "More > Recall" if $"../YardHUD".touch_active and controls.pad_device<0 else _binding("recover_car")
		return "Hold %s 2s   /   Recall car" % key
	return ""


func _recover() -> void:
	if (not seated and not controls.can_recall()) or ticket or not _slow() or car.linear_velocity.length() > 0.05:
		return
	var yard := $"../World/District"
	var bays := ["RecoverySpawn", "CarSpawn"] if seated else ["CarSpawn", "RecoverySpawn"]
	for id in bays:
		var marker := yard.get_node(id) as Marker3D
		var pose := marker.global_transform.translated(Vector3.UP * 0.64)
		if not _free(pose):
			continue
		car.park()
		car.global_transform = pose
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
		car.sleeping = false
		if seated:
			player.global_position = car.get_node("DriverSeat").global_position
			rig.follow(car.get_node("FollowTarget"), car)
			notice.emit("Car recovered")
		else:
			notice.emit("Car recalled   /   Junction Garage")
			car_recalled.emit()
		return
	notice.emit("Recovery blocked  /  Both spaces are occupied")


func _free(pose: Transform3D) -> bool:
	var space := player.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.2, 1.95, 4.5)
	query.shape = box
	query.transform = pose.translated(Vector3.UP * 0.36)
	query.collision_mask = 7
	if seated:
		query.exclude = [car.get_rid(), player.get_rid()]
	else:
		query.exclude = [car.get_rid()]
	if not space.intersect_shape(query, 1).is_empty():
		return false
	for wheel in car.rays:
		var top: Vector3 = pose * wheel.position
		var ground := _ray(top, top + Vector3.DOWN, 1)
		if ground.is_empty() or ground.normal.y < 0.97 or absf(top.y - ground.position.y - 0.64) > 0.05:
			return false
	return true


func _exit_point() -> Vector3:
	var shape := player.get_node("CollisionShape3D") as CollisionShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape.shape
	query.exclude = [player.get_rid()]
	query.collision_mask = 7
	var space := player.get_world_3d().direct_space_state
	for door in ["RightDoor", "LeftDoor", "RearDoor"]:
		var start: Vector3 = car.get_node(door).global_position
		var outward: Vector3 = car.global_basis.z if door == "RearDoor" else car.global_basis.x
		if door == "LeftDoor":
			outward = -outward
		var end := start + outward * 0.85
		if not _ray(start, end).is_empty():
			continue
		var ground := _ray(end + Vector3.UP * 0.3, end + Vector3.DOWN * 1.25, 1)
		if ground.is_empty() or ground.normal.y < 0.75:
			continue
		var point: Vector3 = ground.position + Vector3.UP * 0.045
		query.transform = Transform3D(Basis.IDENTITY, point + shape.position)
		if space.intersect_shape(query, 1).is_empty():
			return point
	return Vector3.INF
