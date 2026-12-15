extends Node

const Router = preload("res://core/ControlRouter.gd")
@onready var router: Router = $"../Session/ControlRouter"
@onready var controls = $"../Session/GameInput"
@onready var player: CharacterBody3D = $"../World/Player"
@onready var car = $"../World/Hatchback"
@onready var rig = $"../CameraRig"
var seated := false
var ticket := 0


func _ready() -> void:
	controls.interact_pressed.connect(request)
	controls.vehicle_input.connect(_drive)
	controls.speed_provider = func(): return car.linear_velocity.length()


func _drive(turn: float, pedal: float, brake: bool) -> void:
	if seated and router.active_actor() == Router.Actor.VEHICLE:
		car.drive(turn, pedal, brake)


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
	if ticket or not _slow() or car.global_basis.y.y < 0.7:
		return
	if seated:
		ticket = router.begin_transfer(Router.Actor.PLAYER)
		car.park()
	elif _near_door():
		ticket = router.begin_transfer(Router.Actor.VEHICLE)
	if ticket:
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
			player.add_collision_exception_with(car)
			player.get_node("CollisionShape3D").disabled = true
			player.hide()
			player.global_position = car.get_node("DriverSeat").global_position
			rig.follow(car.get_node("FollowTarget"), car)
			seated = true
	player.set_physics_process(not seated)
	router.finish_transfer(ticket, valid)
	ticket = 0


func _restore_contact() -> void:
	if not seated:
		player.remove_collision_exception_with(car)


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
