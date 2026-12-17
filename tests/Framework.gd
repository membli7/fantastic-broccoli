extends SceneTree

const Router = preload("res://core/ControlRouter.gd")
const PLAYER = Router.Actor.PLAYER
const VEHICLE = Router.Actor.VEHICLE
const NONE = Router.Actor.NONE
var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _initialize() -> void:
	var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	var main := scene.instantiate()
	var district := main.get_node("World/District")
	main.get_node("BeforeKickoff").free()
	district.free()
	var fixture := (load("res://tests/TestYard.tscn") as PackedScene).instantiate()
	fixture.name = "District"
	main.get_node("World").add_child(fixture)
	main.get_node("World").move_child(fixture, 0)
	root.add_child(main)
	check(main.has_node("World"), "Missing world")
	check(main.find_children("*", "Camera3D").size() == 1, "Expected one camera")
	check(main.get_node("CameraRig/SpringArm3D/Camera3D").current, "Camera inactive")
	var router := main.get_node("Session/ControlRouter") as Router
	check(router.active_actor() == PLAYER, "Initial control")
	check(router.begin_transfer(PLAYER) == 0, "Invalid exit")
	var cancelled := router.begin_transfer(VEHICLE)
	check(router.finish_transfer(cancelled, false), "Cancel entry")
	check(router.active_actor() == PLAYER, "Entry rollback")
	for cycle in range(20):
		var entry := router.begin_transfer(VEHICLE)
		check(entry > 0 and router.active_actor() == NONE, "Entering")
		check(router.begin_transfer(VEHICLE) == 0, "Repeated entry")
		check(not router.finish_transfer(cancelled, true), "Stale callback")
		check(router.finish_transfer(entry, true), "Commit entry")
		check(not router.finish_transfer(entry, true), "Duplicate commit")
		check(router.active_actor() == VEHICLE, "Driving")
		var blocked := router.begin_transfer(PLAYER)
		check(router.active_actor() == NONE, "Exiting")
		check(router.finish_transfer(blocked, false), "Cancel exit")
		check(router.active_actor() == VEHICLE, "Exit rollback")
		var leaving := router.begin_transfer(PLAYER)
		check(router.finish_transfer(leaving, true), "Commit exit")
		check(router.active_actor() == PLAYER, "On foot")
	var pending := router.begin_transfer(VEHICLE)
	router.recover_on_foot()
	check(not router.finish_transfer(pending, true), "Invalidated ticket")
	check(router.active_actor() == PLAYER, "Recovery")
	# The physics server must have synchronized the newly added bodies.
	await physics_frame
	await physics_frame
	verify_yard(main.get_node("World/District"))
	verify_input(main, router)
	await verify_character(main)
	await verify_vehicle(main)
	await verify_transfer(main, router)
	await stress_loop(main, router)
	main.queue_free()
	await process_frame
	await process_frame
	await verify_estate(scene)
	await verify_job(scene)
	if failures == 0:
		print("FRAMEWORK_CHECK_OK")
		# Windows release templates can suppress stdout. Use a separate receipt.
		if "--standalone-check" in OS.get_cmdline_user_args():
			var path := OS.get_executable_path().get_base_dir().path_join("standalone-result.txt")
			var receipt := FileAccess.open(path, FileAccess.WRITE)
			receipt.store_line("FRAMEWORK_CHECK_OK")
			receipt.close()
	quit(1 if failures else 0)


func verify_yard(yard: Node3D) -> void:
	var space := yard.get_world_3d().direct_space_state
	check(yard.global_transform.is_equal_approx(Transform3D.IDENTITY), "Yard scale or origin")
	check(yard.get_node("Sun").is_visible_in_tree(), "Missing sun")
	for wall in ["North", "South", "East", "West", "Divider"]:
		var body := yard.get_node(wall) as StaticBody3D
		var offset := Vector3.FORWARD if wall in ["North", "South"] else Vector3.RIGHT
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			body.global_position - offset, body.global_position + offset, 1))
		check(hit.get("collider") == body, "Missing collision on " + wall)
	var start := Vector3(-21.5, 0.5, 4)
	var west := space.intersect_ray(PhysicsRayQueryParameters3D.create(start, start + Vector3.LEFT*4, 1))
	var east := space.intersect_ray(PhysicsRayQueryParameters3D.create(start, start + Vector3.RIGHT*4, 1))
	check(not west.is_empty() and not east.is_empty() and
		absf(east.position.x - west.position.x - 3.0) < 0.01, "Passage width")
	for z in [2.1, 1.9, -3.0, -7.9, -8.1, -10.0]:
		var surface := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			Vector3(10, 4, z), Vector3(10, -1, z), 1))
		var height := clampf((2.0 - z) * 0.2, 0, 2)
		check(not surface.is_empty() and absf(surface.position.y - height) < 0.01,
			"Ramp height at z=%s" % z)
	for id in ["PlayerSpawn", "CarSpawn", "RecoverySpawn", "Bay01"]:
		var point: Vector3 = Vector3(-13, 0, -10) if id == "Bay01" else yard.get_node(id).global_position
		var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			point + Vector3.UP, point + Vector3.DOWN, 1))
		check(floor_hit.get("collider") == yard.get_node("Ground") and
			floor_hit.position.distance_to(point) < 0.01, "Floor at " + id)
		var envelope := BoxShape3D.new()
		envelope.size = Vector3(0.9, 2, 0.9) if id == "PlayerSpawn" else Vector3(2.2, 2, 4.5)
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = envelope
		query.transform = Transform3D(Basis.IDENTITY, point + Vector3.UP * 1.05)
		if id == "PlayerSpawn":
			query.exclude = [yard.get_node("../Player").get_rid()]
		elif id == "CarSpawn":
			query.exclude = [yard.get_node("../Hatchback").get_rid()]
		query.collision_mask = 7
		check(space.intersect_shape(query).is_empty(), "Obstructed " + id)


func send_key(code: Key, down := true, repeat := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	event.echo = repeat
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func verify_input(main: Node, router: Router) -> void:
	var controls = main.get_node("Session/GameInput")
	var live_speed: Callable = controls.speed_provider
	controls.speed_provider = Callable()
	var camera := main.get_node("CameraRig/SpringArm3D/Camera3D") as Camera3D
	var foot := []
	var drive := []
	var hits := {"interact": 0, "recover": 0, "speed": 0.0}
	controls.foot_input.connect(func(v, sprint, jump): foot.append([v, sprint, jump]))
	controls.vehicle_input.connect(func(x, y, brake): drive.append([x, y, brake]))
	controls.interact_pressed.connect(func(): hits.interact += 1)
	controls.recovery_requested.connect(func(): hits.recover += 1)
	const DT := 1.0 / 60
	for code in [KEY_W, KEY_A, KEY_SHIFT, KEY_SPACE, KEY_E]:
		send_key(code)
	controls._physics_process(DT)
	send_key(KEY_E, true, true)
	send_key(KEY_SPACE, true, true)
	controls._physics_process(DT)
	check(foot.size() == 2 and drive.is_empty(), "Exclusive foot input")
	check(foot[0][0].is_equal_approx(Vector2(-1,-1).normalized()) and foot[0][1], "Sprint diagonal")
	check(foot[0][2] and not foot[1][2] and hits.interact == 1, "Jump and interact once")
	for code in [KEY_W, KEY_A, KEY_SHIFT, KEY_SPACE, KEY_E]:
		send_key(code, false)
	var arm := camera.get_parent() as SpringArm3D
	var original := arm.spring_length
	send_key(KEY_C)
	send_key(KEY_C, false)
	check(arm.spring_length < original, "Near camera")
	send_key(KEY_C)
	send_key(KEY_C, false)
	check(arm.spring_length == original, "Restore camera")
	var before := camera.global_transform
	if DisplayServer.get_name() == "headless":
		controls.look.emit(Vector2(30, 15))
	else:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		root.push_input(click)
		check(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "Mouse capture")
		var motion := InputEventMouseMotion.new()
		motion.screen_relative = Vector2(30, 15)
		motion.relative = motion.screen_relative
		root.push_input(motion)
	check(not camera.global_transform.is_equal_approx(before), "Mouse orbit")
	send_key(KEY_ESCAPE)
	send_key(KEY_ESCAPE, false)
	check(paused and main.get_node("PauseNotice").visible, "Pause")
	send_key(KEY_E)
	controls._physics_process(DT)
	check(foot.size() == 2, "No paused dispatch")
	send_key(KEY_ESCAPE)
	send_key(KEY_ESCAPE, false)
	controls._physics_process(DT)
	check(not paused and hits.interact == 1, "Resume without queued interaction")
	send_key(KEY_E, false)
	var ticket := router.begin_transfer(VEHICLE)
	send_key(KEY_E)
	send_key(KEY_E, false)
	controls._physics_process(DT)
	check(foot.size() == 3 and drive.is_empty(), "Transfer locks input")
	router.finish_transfer(ticket, true)
	for code in [KEY_S, KEY_D, KEY_SPACE, KEY_R]:
		send_key(code)
	for i in 121:
		controls._physics_process(DT)
	check(drive[0] == [1.0, -1.0, true] and foot.size() == 3, "Reverse, steer and handbrake")
	check(hits.recover == 0 and hits.interact == 1, "Missing speed and transfer lock")
	for code in [KEY_S, KEY_D, KEY_SPACE]:
		send_key(code, false)
	controls.speed_provider = func(): return hits.speed
	for i in 90:
		controls._physics_process(DT)
	send_key(KEY_R, false)
	send_key(KEY_R)
	for i in 60:
		controls._physics_process(DT)
	check(hits.recover == 0, "Release resets timer")
	hits.speed = -1.0
	controls._physics_process(DT)
	hits.speed = 0.0
	for i in 119:
		controls._physics_process(DT)
	check(hits.recover == 0, "Moving resets timer")
	controls._physics_process(DT)
	check(hits.recover == 1, "Stopped for two seconds")
	for i in 121:
		controls._physics_process(DT)
	check(hits.recover == 1, "Only one recovery per hold")
	controls.speed_provider = live_speed
	send_key(KEY_R, false)
	router.recover_on_foot()
	controls.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(paused and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Focus loss")
	send_key(KEY_ESCAPE)
	send_key(KEY_ESCAPE, false)
	check(not paused, "Resume after focus loss")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func ticks(count: int) -> void:
	for i in count:
		await physics_frame


func verify_character(main: Node) -> void:
	var player := main.get_node("World/Player") as CharacterBody3D
	var rig := main.get_node("CameraRig") as Node3D
	var arm := rig.get_node("SpringArm3D") as SpringArm3D
	var camera := arm.get_node("Camera3D") as Camera3D
	var controls := main.get_node("Session/GameInput")
	rig.rotation.y = 0
	arm.rotation.x = -0.25
	await ticks(4)
	check(player.is_on_floor() and player.global_position.distance_to(Vector3(-7,0,-10)) < 0.02, "Grounded at spawn")
	send_key(KEY_S)
	await ticks(30)
	check(absf(player.velocity.z - 4.0) < 0.02, "Walk speed")
	send_key(KEY_SHIFT)
	await ticks(30)
	check(absf(player.velocity.z - 7.0) < 0.02, "Sprint speed")
	controls.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var stopped := player.global_position
	await ticks(6)
	check(paused and player.global_position == stopped, "Focus loss freezes player")
	send_key(KEY_S, false)
	send_key(KEY_SHIFT, false)
	send_key(KEY_ESCAPE)
	send_key(KEY_ESCAPE, false)
	await ticks(18)
	send_key(KEY_SPACE)
	send_key(KEY_SPACE, false)
	await ticks(17)
	var peak := player.global_position.y
	check(not player.is_on_floor() and peak > 0.8, "Jump height")
	send_key(KEY_SPACE)
	send_key(KEY_SPACE, false)
	await ticks(26)
	check(player.is_on_floor() and absf(player.global_position.y) < 0.01, "Landed without double jump")
	player.global_position = Vector3(10, 0, 3)
	send_key(KEY_W)
	await ticks(96)
	check(player.is_on_floor() and absf(player.global_position.y - 1) < 0.12, "Ramp ascent")
	await ticks(86)
	send_key(KEY_W, false)
	check(player.is_on_floor() and absf(player.global_position.y - 2) < 0.02, "Ramp landing")
	send_key(KEY_S)
	await ticks(218)
	send_key(KEY_S, false)
	check(player.is_on_floor() and absf(player.global_position.y) < 0.01, "Ramp descent")
	await ticks(12)
	player.global_position = Vector3(-7, 0, -13)
	send_key(KEY_W)
	await ticks(50)
	send_key(KEY_W, false)
	check(player.is_on_wall() and absf(player.global_position.z + 15.16) < 0.03, "Wall contact")
	player.global_position = Vector3(-7, 0, -13)
	rig.rotation.y = PI
	await ticks(6)
	var shortened := arm.get_hit_length()
	check(shortened < 3 and camera.global_position.z > -15.5, "Camera clears sign")
	player.global_position = Vector3(-7, 0, -15.15)
	await ticks(6)
	check(camera.global_position.z > -15.5 and not player.get_node("Runner").visible, "Collapsed arm hides avatar")
	player.global_position = Vector3.ZERO
	await ticks(6)
	check(player.get_node("Runner").visible and arm.get_hit_length() > 4.95, "Camera returns to full length")
	check(rig.global_position.distance_to(player.get_node("FollowTarget").global_position) < 0.01, "Camera follows")
	print("Character jump sample %.3f m, obstructed arm %.3f m" % [peak, shortened])


func place_car(car: RigidBody3D, position: Vector3, pitch := 0.0) -> void:
	car.global_transform = Transform3D(Basis(Vector3.RIGHT, pitch), position)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.sleeping = false


func verify_vehicle(main: Node) -> void:
	var car = main.get_node("World/Hatchback")
	check(car.get_node("DriverSeat").position.x > 0, "Right-hand seat")
	for marker in ["RightDoor", "LeftDoor", "RearDoor"]:
		check(car.get_node(marker) is Marker3D, marker)
	check(car.contacts == 4 and absf(car.position.y - 0.62) < 0.03, "Suspension height")
	check(car.position.distance_to(Vector3(-10,0.62,-10)) < 0.04, "Parked spawn")
	car.drive(0, 1, false)
	await ticks(90)
	var speed: float = car.forward_speed()
	print("Speed after 1.5 s: ", speed)
	check(speed > 4.5 and speed < 7.5 and car.position.z > -7, "Acceleration")
	car.drive(0, -1, false)
	await ticks(50)
	print("After braking: ", car.forward_speed())
	check(absf(car.forward_speed()) < 0.12, "Brake before reverse")
	await ticks(60)
	check(car.forward_speed() < -1, "Reverse from rest")
	car.drive(0, 0, false)
	await ticks(10)
	var coasting: float = car.forward_speed()
	car.drive(0, -1, false)
	await ticks(10)
	check(car.forward_speed() < coasting, "Resume reverse without braking")
	car.park()
	await ticks(60)
	check(car.linear_velocity.length() < 0.05, "Parking brake stops car")
	for side in [-1, 1]:
		place_car(car, Vector3(-10,0.64,6))
		car.drive(side, 1, false)
		await ticks(105)
		var sideways: float = car.linear_velocity.dot(car.global_basis.x)
		print("Turn ", side, " at ", car.position, " lateral speed ", sideways)
		check((car.position.x + 10) * side > 1 and -car.global_basis.z.x * side > 0.3, "Steer both ways")
		check(absf(sideways) < 1.5 and car.contacts == 4, "Cornering grip")
		car.park()
		await ticks(60)
	place_car(car, Vector3(10,1.65,-3), atan(0.2))
	await ticks(90)
	var start: Vector3 = car.position
	await ticks(300)
	print("Ramp start ", start, " drift ", start.distance_to(car.position))
	check(car.contacts == 4 and absf(start.z + 3) < 0.1, "Settled on ramp")
	check(start.distance_to(car.position) < 0.05 and car.linear_velocity.length() < 0.05, "Ramp parking brake")
	place_car(car, Vector3(10,0.64,5))
	await ticks(30)
	car.drive(0, 1, false)
	await ticks(100)
	var approach: Vector3 = car.position
	car.park()
	await ticks(120)
	var parked: Vector3 = car.position
	await ticks(300)
	print("Ramp approach ", approach, " stopped ", parked, " drift ", parked.distance_to(car.position))
	check(approach.z < 1 and approach.y > 0.8, "Drive onto ramp")
	check(parked.z < 0 and parked.z > -6.5 and car.contacts == 4, "Stop on incline")
	check(parked.distance_to(car.position) < 0.05 and car.linear_velocity.length() < 0.05, "Hold after uphill stop")


func interact() -> void:
	send_key(KEY_E)
	send_key(KEY_E, false)
	await ticks(4)


func barrier(world: Node, pos: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.52, 2.4, 0.52)
	collider.shape = box
	wall.add_child(collider)
	world.add_child(wall)
	wall.position = pos
	return wall


func verify_transfer(main: Node, router: Router) -> void:
	var hud = main.get_node("YardHUD")
	var world := main.get_node("World")
	var car = world.get_node("Hatchback")
	var player := world.get_node("Player") as CharacterBody3D
	var rig = main.get_node("CameraRig")
	var capsule := player.get_node("CollisionShape3D") as CollisionShape3D
	place_car(car, Vector3(0,0.64,5))
	await ticks(40)
	await interact()
	check(router.active_actor() == PLAYER, "Distant entry denied")
	player.global_position = Vector3(2.3,0,4.79)
	var screen := barrier(world, Vector3(1.5,1,4.79))
	await ticks(3)
	await interact()
	check(router.active_actor() == PLAYER, "Occluded door denied")
	screen.queue_free()
	await ticks(3)
	await interact()
	check(router.active_actor() == VEHICLE and capsule.disabled and not player.visible, "Enter via E")
	check(rig.target == car.get_node("FollowTarget"), "Vehicle view")
	send_key(KEY_W)
	await ticks(35)
	await interact()
	check(car.forward_speed() > 1 and router.active_actor() == VEHICLE, "Moving exit refused")
	check(hud.speed.visible and hud.speed.text.ends_with(" km/h") and absf(hud.speed.text.to_int() - car.linear_velocity.length()*3.6) < 1.1, "Displayed speed")
	check(hud.prompt.text.contains("Stop"), "Moving exit warning")
	send_key(KEY_W, false)
	send_key(KEY_SPACE)
	await ticks(60)
	send_key(KEY_SPACE, false)
	await interact()
	check(router.active_actor() == PLAYER and player.visible and not capsule.disabled, "Exit via E")
	check(car.linear_velocity.length() < 0.05 and not player.get_collision_exceptions().has(car), "Exit leaves parked car stable and restores contact")
	check(car.to_local(player.global_position).x > 1 and rig.target == player.get_node("FollowTarget"), "Right exit and camera")
	await interact()
	var right := barrier(world, car.to_global(Vector3(1.77,0.4,-0.21)))
	await ticks(3)
	await interact()
	check(car.to_local(player.global_position).x < -1, "Left fallback")
	await interact()
	var left := barrier(world, car.to_global(Vector3(-1.77,0.4,-0.21)))
	var rear := barrier(world, car.to_global(Vector3(0,0.4,2.86)))
	await ticks(3)
	await interact()
	check(router.active_actor() == VEHICLE and capsule.disabled, "Remain seated with all exits blocked")
	check(hud.prompt.text.contains("No safe exit"), "Blocked exit feedback")
	rear.queue_free()
	await ticks(3)
	await interact()
	check(router.active_actor() == PLAYER and car.to_local(player.global_position).z > 2, "Rear fallback")
	right.queue_free()
	left.queue_free()
	print("Transfer checks finished")
	await ticks(5)
	await verify_feedback(main)


func hold_recovery() -> void:
	send_key(KEY_R)
	await ticks(125)
	send_key(KEY_R, false)
	await ticks(5)


func verify_feedback(main: Node) -> void:
	var hud = main.get_node("YardHUD")
	var world := main.get_node("World")
	var player := world.get_node("Player") as CharacterBody3D
	var car := world.get_node("Hatchback") as RigidBody3D
	var parked := car.global_position
	player.global_position = car.to_global(Vector3(1.77,-0.61,-0.21))
	await ticks(6)
	check(hud.prompt.visible and hud.prompt.text.contains("Enter hatchback") and not hud.speed.visible, "On-foot prompt")
	send_key(KEY_D)
	await ticks(100)
	send_key(KEY_D, false)
	await ticks(15)
	check(player.global_position.distance_to(parked) > 5 and not hud.prompt.visible, "Walk away clears prompt")
	check(car.is_inside_tree() and car.global_position.distance_to(parked) < 0.05, "Parked car persists")
	player.global_position = car.to_global(Vector3(1.77,-0.61,-0.21))
	await ticks(5)
	await interact()
	check(hud.speed.visible and hud.prompt.text == "E  Exit    /    Hold R 2s  Recover", "Stopped driver prompt")
	var bounds := main.get_viewport().get_visible_rect()
	var prompt_box: Rect2 = hud.prompt.get_global_rect()
	var speed_box: Rect2 = hud.speed.get_global_rect()
	print("HUD bounds ", bounds, " prompt ", prompt_box, " speed ", speed_box)
	check(bounds.encloses(prompt_box) and bounds.encloses(speed_box) and not prompt_box.intersects(speed_box), "HUD fits viewport")
	var primary := barrier(world, Vector3(0,1,10))
	var backup := barrier(world, Vector3(-10,1,-10))
	await hold_recovery()
	check(hud.prompt.text.contains("Recovery blocked") and car.global_position.distance_to(parked) < 0.05, "No free recovery spot")
	backup.queue_free()
	await hold_recovery()
	check(car.global_position.distance_to(Vector3(-10,0.62,-10)) < 0.06, "Fallback to empty bay")
	primary.queue_free()
	await hold_recovery()
	check(car.global_position.distance_to(Vector3(0,0.62,10)) < 0.06, "Preferred recovery spot")
	check(hud.prompt.text == "Car recovered" and hud.speed.visible and not player.visible, "Recovery retains driver")
	await interact()
	check(player.visible and not hud.speed.visible, "Exit after recovery")
	print("Feedback checks finished")


func stress_loop(main: Node, router: Router) -> void:
	var car := main.get_node("World/Hatchback") as RigidBody3D
	var player := main.get_node("World/Player") as CharacterBody3D
	var camera := root.get_camera_3d()
	var rig := main.get_node("CameraRig")
	var capsule := player.get_node("CollisionShape3D") as CollisionShape3D
	var controls := main.get_node("Session/GameInput")
	var original := car.global_position
	var start_failures := failures
	for cycle in 20:
		send_key(KEY_E)
		await ticks(1)
		if cycle == 0:
			send_key(KEY_E, false)
			send_key(KEY_E)
		else:
			send_key(KEY_E, true, true)
		await ticks(5)
		send_key(KEY_E, false)
		check(router.active_actor() == VEHICLE and capsule.disabled and not player.visible, "Cycle %d entry" % cycle)
		check(rig.get("target") == car.get_node("FollowTarget") and root.get_camera_3d() == camera, "Driving view")
		if cycle == 0:
			controls.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			await interact()
			check(paused and router.active_actor() == VEHICLE, "Focus loss prevents exit")
			send_key(KEY_ESCAPE)
			send_key(KEY_ESCAPE, false)
		await interact()
		check(router.active_actor() == PLAYER and not capsule.disabled and player.visible, "Cycle %d exit" % cycle)
		check(rig.get("target") == player.get_node("FollowTarget") and root.get_camera_3d() == camera, "Walking view")
		check(car.global_position.distance_to(original) < 0.05, "Unintended vehicle movement")
		check(main.find_children("*", "CharacterBody3D").size() == 1 and current_scene == null and main.is_inside_tree(), "Persistent test world")
	print("20 physical cycles, rapid/held E and focus loss failures: ", failures - start_failures)
	# Walk away facing away from the parked car, then retrace the route.
	rig.rotation.y = -PI/2
	send_key(KEY_W)
	await ticks(155)
	send_key(KEY_W, false)
	await ticks(12)
	check(camera.is_position_behind(car.global_position) and car.is_inside_tree(), "Out-of-sight persistence")
	send_key(KEY_S)
	await ticks(155)
	send_key(KEY_S, false)
	await ticks(12)
	check(car.global_position.distance_to(original) < 0.05 and player.global_position.distance_to(original) < 2.3, "Return to parked car")
	place_car(car, Vector3(10,1.65,-3), atan(0.2))
	await ticks(60)
	player.global_position = Vector3(11.77,1.06,-3.21)
	await ticks(12)
	await interact()
	check(router.active_actor() == VEHICLE, "Enter on slope")
	await interact()
	check(router.active_actor() == PLAYER and player.is_on_floor(), "Grounded ramp exit")
	await interact()
	check(router.active_actor() == VEHICLE, "Reenter on slope")
	car.global_transform = Transform3D(Basis(Vector3.FORWARD, PI), Vector3(-4,1.1,2))
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.sleeping = false
	await ticks(160)
	check(car.global_basis.y.y < -0.8, "Roof-down fixture")
	await interact()
	check(router.active_actor() == VEHICLE, "No upside-down exit")
	await hold_recovery()
	check(car.global_basis.y.y > 0.98 and car.global_position.distance_to(original) < 0.1, "Rollover recovery")
	await interact()
	check(router.active_actor() == PLAYER, "Recovered exit")
	print("Stress suite complete. Total failures: ", failures)


func verify_estate(scene: PackedScene) -> void:
	var main := scene.instantiate()
	main.get_node("BeforeKickoff").free()
	root.add_child(main)
	await ticks(12)
	var district := main.get_node("World/District")
	var player := main.get_node("World/Player") as CharacterBody3D
	var car := main.get_node("World/Hatchback") as RigidBody3D
	var rig := main.get_node("CameraRig") as Node3D
	check(player.global_position.distance_to(Vector3(46.3,0,-85.21)) < 0.1, "Estate spawn")
	await interact()
	check(not player.visible, "Enter at garage")
	send_key(KEY_W)
	await ticks(90)
	send_key(KEY_W, false)
	send_key(KEY_SPACE)
	await ticks(65)
	send_key(KEY_SPACE, false)
	check(car.position.z < -88, "Drive out of garage")
	await interact()
	check(player.visible, "Exit at garage")
	main.get_node("Session/GameInput").set_physics_process(false)
	player.global_position = Vector3(42,0.02,-97)
	var route: PackedVector2Array = district.get("route")
	await lap(car,route,1)
	await lap(car,route,-1)
	var life = district.get_node("StreetLife")
	check(life.buses.size() == 8 and life.walkers.size() == 10, "Street population")
	check(life.crossing_count > 0 and life.yields > 0, "Pedestrian crossings and traffic yielding")
	for bus in life.buses:
		for other in life.buses:
			if bus.body != other.body and bus.lane == other.lane:
				check(bus.body.position.distance_to(other.body.position)>5.3, "Traffic spacing")
	place_car(car,Vector3(308,0.64,-250))
	car.call("park")
	rig.rotation.y = 0
	for stairs in [true,false]:
		player.global_position = Vector3(305,0.03,-250)
		player.velocity = Vector3.ZERO
		await ticks(5)
		var waypoints := [Vector2(297,250)]
		if stairs:
			waypoints.append_array([Vector2(297,224),Vector2(280,224),Vector2(245,205)])
		else:
			waypoints.append_array([Vector2(297,242),Vector2(306,242),Vector2(306,205),Vector2(245,205)])
		await walk_path(player,waypoints,"stairs" if stairs else "ramp")
		check(absf(player.position.y - 1.2) < 0.1, "Pitch elevation")
	await walk_path(player,[Vector2(210,192),Vector2(180,192),Vector2(68,192),Vector2(68,110)],"west exit and sidewalk")
	await verify_traffic(life,car)
	print("DISTRICT_CHECK_FINISHED failures=", failures)
	main.queue_free()
	await ticks(3)


func verify_traffic(life: Node, car: RigidBody3D) -> void:
	var bus: RigidBody3D = life.buses[0].body
	for other in life.buses.slice(1):
		other.body.queue_free()
	life.buses.resize(1)
	await ticks(3)
	place_car(car,bus.position+Vector3.UP*0.6)
	var saved := car.position
	life.clear_restored_positions()
	check(car.position == saved and bus.position.distance_to(saved)>7,"Clear traffic around restored car")
	place_car(car,Vector3(57,0.62,-180))
	car.call("park")
	place_car(bus,Vector3(57,0.02,-155))
	bus.linear_velocity = Vector3.FORWARD*8
	var signalled := false
	for tick in 300:
		var before := bus.linear_velocity.length()
		await physics_frame
		if bus.position.z < -165 and before > 1 and bus.linear_velocity.length() < before-0.015:
			signalled = signalled or bus.get_node("BrakeLights").visible
	check(signalled,"Approaching traffic signals braking")
	check(bus.position.z > -175 and bus.linear_velocity.length()<0.25 and absf(car.position.z+180)<0.1,"Traffic brakes behind parked hatchback")
	car.contact_monitor = true
	car.max_contacts_reported = 12
	car.call("configure",0,0)
	for kind in ["rear","head-on","side"]:
		place_car(bus,Vector3(57,0.02,-155))
		bus.linear_velocity = Vector3.FORWARD*5
		var start := Vector3(57,0.62,-144)
		var direction := Vector3.FORWARD
		if kind == "head-on":
			start.z = -166
			direction = Vector3.BACK
		elif kind == "side":
			start = Vector3(66,0.62,-157)
			direction = Vector3.LEFT
		place_car(car,start)
		car.rotation.y = atan2(-direction.x,-direction.z)
		car.linear_velocity = direction*17
		car.call("drive",0,1,false)
		var hit := false
		var closing := 0.0
		for tick in 75:
			await physics_frame
			if bus in car.get_colliding_bodies():
				hit = true
				closing = (car.linear_velocity-bus.linear_velocity).dot(direction)
				break
		car.call("park")
		await ticks(8)
		print("Traffic ",kind," contact=",hit," closing=",closing," gap=",(bus.position-car.position).dot(direction))
		check(hit and closing<2.0 and (bus.position-car.position).dot(direction)>2.5,kind+" collision stops penetration")
	check(car.get("damage")>0, "Traffic impacts damage the hatchback")

func job_scene(scene: PackedScene, path: String) -> Node:
	var game := scene.instantiate()
	game.get_node("BeforeKickoff").set("slot",path)
	root.add_child(game)
	await ticks(12)
	return game


func reload_game(game: Node, scene: PackedScene, path: String) -> Node:
	game.queue_free()
	await ticks(3)
	return await job_scene(scene,path)


func job_action(game: Node, point: Vector3) -> void:
	var player := game.get_node("World/Player") as CharacterBody3D
	player.global_position = point
	await ticks(5)
	await interact()


func verify_job(scene: PackedScene) -> void:
	var path := "user://phase3-test-%d.json" % Time.get_ticks_usec()
	var game := await job_scene(scene,path)
	var job = game.get_node("BeforeKickoff")
	check(job.step == 0, "Fresh job")
	await job_action(game,Vector3(43,0,-80))
	check(job.step == 1, "Accept")
	await job_action(game,Vector3(43,0,-75))
	check(job.step == 2 and not job.ball.visible, "Collect")
	game = await reload_game(game,scene,path)
	job = game.get_node("BeforeKickoff")
	check(job.step == 2 and not job.ball.visible and job.player.position.distance_to(Vector3(43,0,-75)) < 0.2, "Restore carrying ball")
	await job_action(game,Vector3(46.3,0,-85.21))
	check(job.transfer.seated, "Driver save")
	place_car(job.car,Vector3(306,0.64,-250))
	await ticks(40)
	check(job.step == 3 and job.checkpoint(), "Market approach")
	game = await reload_game(game,scene,path)
	job = game.get_node("BeforeKickoff")
	check(job.transfer.seated and job.car.position.distance_to(Vector3(306,0.62,-250)) < 0.15, "Restore seated at market")
	await interact()
	check(not job.transfer.seated, "Exit at market")
	game.get_node("Session/GameInput").set_physics_process(false)
	game.get_node("CameraRig").rotation.y = 0
	await walk_path(job.player,[Vector2(308,246),Vector2(303,246),Vector2(303,250),Vector2(297,250),Vector2(297,224),Vector2(282,224)],"mission approach")
	game.get_node("Session/GameInput").set_physics_process(true)
	check(job.step == 4 and job.ksh == 0, "Pitch entry")
	game = await reload_game(game,scene,path)
	job = game.get_node("BeforeKickoff")
	check(job.step == 4 and job.car.position.distance_to(Vector3(306,0.62,-250)) < 0.15, "Before handover")
	game.get_node("Session/GameInput").set_physics_process(false)
	game.get_node("CameraRig").rotation.y = 0
	await walk_path(job.player,[Vector2(278,224),Vector2(270,210)],"mission handover")
	game.get_node("Session/GameInput").set_physics_process(true)
	var before := FileAccess.get_file_as_string(path)
	job.store.path = path + "/unwritable.json"
	await interact()
	check(job.step == 4 and not job.paid and job.ksh == 0 and FileAccess.get_file_as_string(path) == before, "Failed transaction grants nothing")
	job.store.path = path
	await interact()
	await interact()
	check(job.step == 5 and job.ksh == 500 and job.reputation == 10, "Payout once")
	game = await reload_game(game,scene,path)
	job = game.get_node("BeforeKickoff")
	await interact()
	check(job.paid and job.ksh == 500 and job.reputation == 10 and job.step == 5, "Reward persisted")
	print("Mission reload and delivery checks complete")
	await job_action(game,Vector3(43,0,-80))
	await job_action(game,Vector3(43,0,-75))
	await job_action(game,Vector3(304.3,0,-250))
	await ticks(5)
	await interact()
	await job_action(game,Vector3(282,1.25,-224))
	await job_action(game,Vector3(269,1.23,-210))
	check(job.step == 5 and job.best_ms > 0 and job.ksh == 500 and job.reputation == 10, "Replay cannot pay again")
	check(job.checkpoint(), "Backup checkpoint")
	game = await verify_events(game,scene,path)
	job = game.get_node("BeforeKickoff")
	check(job.checkpoint(), "Event backup checkpoint")
	var broken := FileAccess.open(path,FileAccess.WRITE)
	broken.store_string("{damaged")
	broken.close()
	game = await reload_game(game,scene,path)
	job = game.get_node("BeforeKickoff")
	check(job.store.recovered and job.ksh == 500 and job.step == 5, "Corrupt save fallback")
	for field in ["vehicle","spawn","player"]:
		var record: Dictionary = job._snapshot()
		record[field] = "missing"
		check(job.store.save(record), "Invalid location fixture")
		game = await reload_game(game,scene,path)
		job = game.get_node("BeforeKickoff")
		check(job.ksh == 500 and job.player.position.distance_to(Vector3(46.3,0,-85.21)) < 0.2, "Garage fallback "+field)
	var future := FileAccess.open(path,FileAccess.WRITE)
	future.store_string('{"schema":99}')
	future.close()
	game = await reload_game(game,scene,path)
	job = game.get_node("BeforeKickoff")
	check(job.store.locked and not job.checkpoint() and FileAccess.get_file_as_string(path) == '{"schema":99}', "Future version protected")
	game.queue_free()
	await ticks(3)
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)
	print("MISSION_CHECK_FINISHED failures=",failures)


func event_key(code: Key) -> void:
	send_key(code)
	send_key(code,false)
	await ticks(4)


func verify_events(game: Node, scene: PackedScene, path: String) -> Node:
	var job = game.get_node("BeforeKickoff")
	var events = job.events
	var parked: Vector3 = job.car.position
	await job_action(game,Vector3(264,1.24,-205))
	check(events.active == "passing" and job.car.freeze,"Start passing")
	for i in 5:
		var angle := atan2(events.gate.position.z+205,12)
		var code := KEY_A if angle > 0 else KEY_D
		if absf(angle) > 0.01:
			send_key(code)
			await ticks(roundi(absf(angle)*60/0.68))
			send_key(code,false)
		send_key(KEY_SPACE)
		await ticks(53)
		send_key(KEY_SPACE,false)
		await ticks(144)
	check(events.attempts == 5 and events.score == 5 and events.passing_best == 5,"Five aimed physical passes")
	print("Passing result ", events.result)
	await event_key(KEY_T)
	check(events.attempts == 0 and events.score == 0 and events.result == "", "Restart passing")
	for i in 5:
		send_key(KEY_SPACE)
		await ticks(2)
		send_key(KEY_SPACE,false)
		await ticks(145)
	check(events.attempts == 5 and events.score == 0 and events.passing_best == 5,"Weak passes preserve best")
	await event_key(KEY_Q)
	print("Pitch return ",job.car.position," expected ", parked, " active ", events.active)
	check(events.active == "" and not job.car.freeze and job.car.position.distance_to(parked) < 0.2,"Return from pitch")
	game = await reload_game(game,scene,path)
	job = game.get_node("BeforeKickoff")
	events = job.events
	check(events.passing_best == 5 and events.active == "", "Reload passing best")
	await job_action(game,Vector3(297,0.02,-250))
	check(events.active == "relay", "Start relay")
	job.player.position = Vector3(303,0.02,-242)
	await ticks(4)
	check(events.stage == 0, "Reject skipped gate")
	job.player.position = Vector3(297,0.02,-242)
	await ticks(4)
	check(events.stage == 1 and job.checkpoint(), "Market gate")
	game = await reload_game(game,scene,path)
	job = game.get_node("BeforeKickoff")
	events = job.events
	check(events.active == "relay" and events.stage == 0 and events.seconds < 1, "Interrupted relay restarts")
	var first_time := 0
	for lap_index in 3:
		var inputs := game.get_node("Session/GameInput")
		inputs.set_physics_process(false)
		game.get_node("CameraRig").rotation.y = 0
		await walk_path(job.player,[Vector2(297,242),Vector2(303,242),Vector2(306.3,254.21)],"relay run")
		inputs.set_physics_process(true)
		await interact()
		print("Relay run ",lap_index," stage ",events.stage," seat ",job.transfer.seated," car ",job.car.position," velocity ",job.car.linear_velocity)
		check(events.stage == 3 and job.transfer.seated, "Relay driver")
		if lap_index == 0:
			await event_key(KEY_T)
			check(events.stage == 0 and not job.transfer.seated and job.player.position.distance_to(Vector3(297,0,-250)) < 0.1, "Retry resets driver and car")
			continue
		if lap_index == 2:
			await ticks(100)
		inputs.set_physics_process(false)
		await relay_drive(job.car)
		inputs.set_physics_process(true)
		check(events.stage == 5, "Driving gates")
		await interact()
		check(events.stage == 6, "Park and dismount")
		inputs.set_physics_process(false)
		game.get_node("CameraRig").rotation.y = 0
		await walk_path(job.player,[Vector2(197,302),Vector2(187,297)],"relay finish")
		inputs.set_physics_process(true)
		print("Relay result ",events.result)
		check(events.result != "", "Relay finished on foot")
		if lap_index == 1:
			first_time = events.relay_ms
			await event_key(KEY_T)
		else:
			check(events.relay_ms == first_time and events.seconds*1000 > first_time,"Slower retry keeps personal best")
	check(events.relay_ms > 0 and events.result != "", "Finish relay")
	var best: int = events.relay_ms
	await event_key(KEY_Q)
	game = await reload_game(game,scene,path)
	job = game.get_node("BeforeKickoff")
	check(job.events.relay_ms == best and best > 0 and job.events.passing_best == 5 and job.ksh == 500, "Both records persisted")
	print("CHALLENGE_CHECK_FINISHED failures=",failures)
	return game


func relay_drive(car: RigidBody3D) -> void:
	var path := Curve2D.new()
	for point in [Vector2(308,254),Vector2(310,261),Vector2(317,266),Vector2(324,271),Vector2(327,279),Vector2(326,289),Vector2(321,297),Vector2(310,302),Vector2(204,302)]:
		path.add_point(point)
	var length := path.get_baked_length()
	for i in 2200:
		var point := Vector2(car.position.x,-car.position.z)
		var progress := path.get_closest_offset(point)
		if progress >= length - 3.5:
			break
		var goal := path.sample_baked(minf(progress+7,length))
		var heading := Vector2(-car.global_basis.z.x,car.global_basis.z.z)
		var error := heading.angle_to(goal-point)
		car.call("drive",clampf(-error*2.6,-1,1),clampf((8.5-car.linear_velocity.length())*0.7,0,1),false)
		await physics_frame
	car.call("park")
	await ticks(90)
	print("Relay parked ",car.position)


func walk_path(player: CharacterBody3D, points: Array, label: String) -> void:
	for goal in points:
		var destination := Vector2(goal.x,-goal.y)
		var timeout := int(destination.distance_to(Vector2(player.position.x,player.position.z))*12)+90
		for j in timeout:
			var diff := destination - Vector2(player.position.x,player.position.z)
			if diff.length() < 0.35:
				break
			player.call("take_input",diff.normalized(),true,false)
			await physics_frame
		if destination.distance_to(Vector2(player.position.x,player.position.z)) > 0.5:
			check(false, "%s blocked at %s toward %s" % [label,player.position,goal])
			return
		await ticks(16)
	print("Walked ",label," to ",player.position)


func lap(car: RigidBody3D, points: PackedVector2Array, direction: int) -> void:
	var curve := Curve2D.new()
	curve.add_point(Vector2(60,110))
	for j in points.size():
		curve.add_point(points[posmod(13+j if direction == 1 else 12-j,points.size())])
	curve.add_point(Vector2(60,110))
	var length := curve.get_baked_length()
	place_car(car,Vector3(60-direction*3,0.64,-110),0)
	if direction == -1:
		car.rotation.y = PI
	car.call("park")
	await ticks(12)
	var distance := 0.0
	var worst := 0.0
	var count := 0
	while distance < length-2 and count < 11000:
		var position := Vector2(car.position.x,-car.position.z)
		var nearest := curve.get_closest_offset(position)
		if nearest > distance and nearest < distance+12:
			distance = nearest
		var ahead := minf(distance+8,length-0.1)
		var heading := (curve.sample_baked(ahead)-curve.sample_baked(ahead-0.5)).normalized()
		var goal := curve.sample_baked(ahead) + Vector2(-heading.y,heading.x)*3
		var forward := Vector2(-car.global_basis.z.x,car.global_basis.z.z)
		var error := forward.angle_to(goal-position)
		car.call("drive",clampf(-error*2.6,-1,1),clampf((8.5-car.linear_velocity.length())*0.7,0,1),false)
		var deviation := position.distance_to(curve.sample_baked(distance))
		worst = maxf(worst,deviation)
		if deviation > 6.4 or car.global_basis.y.y < 0.85:
			break
		count += 1
		await physics_frame
	car.call("park")
	print("Lap ",direction," progress ",distance," of ",length," max offset ",worst," ticks ",count," at ",car.position)
	check(distance >= length-2 and worst <= 6.4, "Complete road loop %d" % direction)
	await ticks(90)
