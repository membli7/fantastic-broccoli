extends SceneTree

# Real wall-clock samples from the exported yard with the normal FPS cap.
func _initialize() -> void:
	var main := (load("res://Main.tscn") as PackedScene).instantiate()
	main.get_node("World/District").free()
	var fixture := (load("res://tests/TestYard.tscn") as PackedScene).instantiate()
	fixture.name = "District"
	main.get_node("World").add_child(fixture)
	main.get_node("World").move_child(fixture, 0)
	root.add_child(main)
	var car := main.get_node("World/Hatchback") as RigidBody3D
	var player := main.get_node("World/Player") as CharacterBody3D
	await physics_frame
	await physics_frame
	player.global_position = Vector3(-8.3, 0.02, -9.79)
	for i in 45:
		await process_frame
	await physics_frame
	main.get_node("Transfer").request()
	for i in 15:
		await process_frame
	if paused or player.visible:
		push_error("Benchmark requires an active driver")
		quit(1)
		return
	var samples: Array[float] = []
	var begin := Time.get_ticks_usec()
	var last := begin
	var start := car.global_position
	Input.action_press("move_forward")
	for i in 180:
		if i == 40:
			Input.action_press("move_right")
		if i == 85:
			Input.action_release("move_forward")
			Input.action_release("move_right")
			Input.action_press("handbrake")
		await process_frame
		if paused:
			push_error("Benchmark interrupted by pause")
			quit(1)
			return
		var now := Time.get_ticks_usec()
		samples.append((now - last) / 1000.0)
		last = now
	Input.action_release("handbrake")
	samples.sort()
	if start.distance_to(car.global_position) < 2:
		push_error("Benchmark car did not move")
		quit(1)
		return
	print("YARD_TIMING_OK 180 frames | %.2f fps | p95 %.2f ms | max %.2f ms" % [
		180000000.0 / (last - begin), samples[170], samples.back()])
	print("Displacement ", car.global_position - start, " final forward ", -car.global_basis.z)
	quit()
