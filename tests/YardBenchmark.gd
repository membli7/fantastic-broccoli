extends SceneTree

# Real wall-clock samples from the exported yard with the normal FPS cap.
func _initialize() -> void:
	var main := (load("res://Main.tscn") as PackedScene).instantiate()
	main.get_node("Session/GameInput").pause_on_focus_loss = false
	main.get_node("World/District").free()
	main.get_node("BeforeKickoff").free()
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
	main.queue_free()
	await process_frame
	await process_frame
	await district_preview()
	quit()


func district_preview() -> void:
	var main := (load("res://Main.tscn") as PackedScene).instantiate()
	main.get_node("Session/GameInput").pause_on_focus_loss = false
	var preview_slot := "user://preview-%d.json" % Time.get_ticks_usec()
	main.get_node("BeforeKickoff").set("slot",preview_slot)
	root.add_child(main)
	await physics_frame
	for i in 8:
		await RenderingServer.frame_post_draw
	var folder := OS.get_environment("NAIROBI_PREVIEW")
	var mission_frame := root.get_texture().get_image()
	if mission_frame.save_png(folder.path_join("kickoff.png")) != OK:
		push_error("Mission preview failed")
	var job = main.get_node("BeforeKickoff")
	job.step = 5
	job.paid = true
	for id in ["passing","relay"]:
		job.player.global_position = job.events.PITCH if id == "passing" else job.events.MARKET
		job.events.interact()
		for i in 8:
			await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(folder.path_join(id+".png")) != OK:
			push_error("Challenge preview failed")
		job.events.leave()
		await physics_frame
	job.step = 0
	job.events.tick(0)
	await physics_frame
	job.events._place_car(Vector3(48,0.64,-85),0,true)
	job.set_physics_process(false)
	job.marker.hide()
	var camera_node := root.get_camera_3d()
	var rig_node := main.get_node("CameraRig")
	var pose := camera_node.transform
	rig_node.set_physics_process(false)
	camera_node.reparent(main)
	main.get_node("YardHUD").hide()
	for shot in ["body","apartments","matatu"]:
		camera_node.position = Vector3(51.7,1.46,-88.5) if shot=="body" else Vector3(76,3.6,-94)
		camera_node.look_at(Vector3(48,0.72,-85) if shot=="body" else Vector3(98,6,-119))
		if shot=="matatu":
			var van = job.district.get_node("StreetLife").buses[0].body
			camera_node.position = van.to_global(Vector3(4.4,1.6,-8.4))
			camera_node.look_at(van.position+Vector3.UP*1.2)
		for i in 10:
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join(shot+".png"))
	camera_node.reparent(rig_node.get_node("SpringArm3D"))
	camera_node.transform = pose
	rig_node.set_physics_process(true)
	main.get_node("YardHUD").show()
	job.set_physics_process(true)
	for mode in ["garage_menu","grid","blackout"]:
		await physics_frame
		if mode=="garage_menu":
			job.story.garage.text = job.story._menu_text()
			job.story.garage.show()
		elif mode=="grid":
			job.story.garage.hide()
			job.story._start_race()
		else:
			job.story._start_chase(true)
		for i in 36:
			await RenderingServer.frame_post_draw
		if mode=="blackout" and job.car.position.distance_to(job.story.BRIDGE)>6:
			push_error("Chase did not resume on bridge")
		if root.get_texture().get_image().save_png(folder.path_join(mode+".png")) != OK:
			push_error("Night preview failed")
	job.story.leave()
	main.get_node("BeforeKickoff").marker.hide()
	main.get_node("BeforeKickoff").set_physics_process(false)
	var camera := root.get_camera_3d()
	var rig := main.get_node("CameraRig")
	rig.set_physics_process(false)
	camera.reparent(main)
	camera.current = true
	print("Saving views to ",folder)
	main.get_node("YardHUD").hide()
	var views := {
		"estate": [Vector3(296,342,80),Vector3(200,0,-161)],
		"market": [Vector3(341,32,-265),Vector3(282,3,-229)],
		"bridge": [Vector3(171,6,-302),Vector3(226,3,-305)],
		"garage": [Vector3(67,5,-98),Vector3(49,1,-83)]
	}
	for id in views:
		camera.global_position = views[id][0]
		camera.look_at(views[id][1])
		for i in 6:
			await RenderingServer.frame_post_draw
		if id == "market":
			var timings: Array[float] = []
			var last := Time.get_ticks_usec()
			for i in 90:
				await RenderingServer.frame_post_draw
				var now := Time.get_ticks_usec()
				timings.append((now-last)/1000.0)
				last = now
			timings.sort()
			print("Market overview 90 frames p95 %.2f ms, max %.2f ms" % [timings[85],timings.back()])
		var frame := root.get_texture().get_image()
		if frame.save_png(folder.path_join(id+".png")) != OK:
			push_error("Failed to save district preview")
	main.queue_free()
	for i in 8:
		await process_frame
	print("DISTRICT_PREVIEW_OK")
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(preview_slot+suffix):
			DirAccess.remove_absolute(preview_slot+suffix)
