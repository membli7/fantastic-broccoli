extends "res://tests/DistrictRun.gd"

const Look = preload("res://actors/DriverLook.gd")
var touch := "--touch" in OS.get_cmdline_user_args()
var prefs
var panel
var saved := "user://test-look-%d.cfg" % OS.get_process_id()

func _initialize() -> void:
	slot = "user://wardrobe-run-%d.json" % OS.get_process_id()
	await _scene()
	prefs = main.get_node("DriveSettings")
	panel = prefs.wardrobe
	panel.path = saved
	var ok := await _check()
	paused = false
	await _cleanup()
	if FileAccess.file_exists(saved):
		DirAccess.remove_absolute(saved)
	if ok:
		print("WARDROBE_OK ", "touch" if touch else "desktop")
	else:
		push_error("Wardrobe failed at "+stage)
	quit(0 if ok else 1)

func _press(at: Vector2) -> void:
	for down in [true,false]:
		if touch:
			var tap := InputEventScreenTouch.new()
			tap.pressed = down
			tap.position = at
			root.push_input(tap,true)
		else:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = down
			click.position = at
			root.push_input(click,true)
	await process_frame
	await process_frame

func _tap(button: Button) -> void:
	await _press(button.get_global_rect().get_center())

func _open() -> bool:
	if touch:
		var pad = main.find_child("TouchDrive",true,false)
		await _press(pad.buttons[-5][0].get_center())
	else:
		await _tap(prefs.wardrobe_button)
	return panel.is_visible_in_tree() and panel.studio and panel.preview.code==player.runner.code and paused

func _framed() -> bool:
	var camera: Camera3D = panel.studio.get_camera_3d()
	var bounds := Rect2(Vector2.ZERO,panel.studio.size).grow(-5)
	for mesh in panel.preview.find_children("*","MeshInstance3D",true,false):
		var box: AABB = mesh.get_aabb()
		for i in 8:
			var pixel := camera.unproject_position(mesh.global_transform*box.get_endpoint(i))
			if not bounds.has_point(pixel):
				print("Preview out of bounds ",pixel," for ",panel.preview.code)
				return false
	return true

func _check() -> bool:
	stage = "all style codes"
	for value in Look.COUNT:
		if Look.pack(Look.unpack(value))!=value:
			return false
	if Look.save_style(Look.COUNT,saved)==OK or Look.save_style(-1,saved)==OK:
		return false
	var cfg := ConfigFile.new()
	cfg.set_value("driver","style_v1","bad")
	if cfg.save(saved)!=OK or Look.read_style(saved)!=0:
		return false
	stage = "start offline"
	if main.get_node("Convoy").peer or panel.studio!=null:
		return false
	var original: int = player.runner.code
	var game_camera := root.get_camera_3d()
	var capsule = player.get_node("CollisionShape3D").shape
	transfer.controls._pause(true)
	await process_frame
	stage = "open"
	if not await _open():
		return false
	if panel.studio.world_3d==root.world_3d or panel.studio.get_camera_3d()==null:
		return false
	stage = "bounds"
	for button in panel.buttons:
		if not Rect2(0,0,1280,720).encloses(button.get_global_rect()):
			return false
	stage = "rotate and cancel"
	var initial: float = panel.preview.rotation.y
	await _tap(panel.turn_button)
	if is_equal_approx(panel.preview.rotation.y,initial):
		return false
	await _tap(panel.next[0])
	if panel.preview.code==original or player.runner.code!=original:
		return false
	var old_view: WeakRef = weakref(panel.studio)
	await _tap(panel.cancel_button)
	if old_view.get_ref() or panel.visible or player.runner.code!=original or not paused:
		return false
	stage = "edit all categories"
	if not await _open():
		return false
	await _tap(panel.reset_button)
	for i in Look.OPTIONS.size():
		await _tap(panel.prev[i])
		if panel.draft[i]!=Look.OPTIONS[i].size()-1:
			return false
		for j in Look.OPTIONS[i].size():
			await _tap(panel.next[i])
			if panel.draft[i]!=j or panel.preview.find_children("*","MeshInstance3D",true,false).size()!=5:
				return false
		if not _framed():
			return false
	stage = "full rotation"
	for i in 8:
		await _tap(panel.turn_button)
		if not _framed():
			return false
	if panel.preview.code!=Look.COUNT-1:
		return false
	stage = "failed save leaves style alone"
	panel.path = saved+"/invalid"
	await _tap(panel.save_button)
	if not panel.visible or player.runner.code!=original or not "Could not save" in panel.notice.text:
		return false
	stage = "save and reload"
	player.runner.pose(0.38)
	panel.path = saved
	await _tap(panel.save_button)
	if player.runner.code!=Look.COUNT-1 or Look.read_style(saved)!=player.runner.code or panel.studio:
		return false
	if not is_equal_approx(player.runner.legs[0].rotation.x,0.38) or not is_equal_approx(player.runner.arms[1].rotation.x,0.38*0.85):
		return false
	if root.get_camera_3d()!=game_camera or capsule!=player.get_node("CollisionShape3D").shape:
		return false
	stage = "enter and resume from unsaved preview"
	transfer.controls._pause(false)
	await _enter()
	transfer.controls._pause(true)
	await process_frame
	if not await _open():
		return false
	await _tap(panel.reset_button)
	transfer.controls._pause(false)
	await process_frame
	await process_frame
	if not transfer.seated or player.runner.code!=Look.COUNT-1 or panel.studio or panel.visible:
		return false
	transfer.request()
	for tick in 12:
		await physics_frame
	return not transfer.seated and player.runner.code==Look.COUNT-1 and root.get_camera_3d()==game_camera
