extends "res://tests/ShiftRun.gd"

# Run headless. The dummy driver still mixes PCM on a real-time thread.
var panel
var sound
var calls := []
var capture := AudioEffectCapture.new()

func _initialize() -> void:
	path = "user://sound-%d.cfg" % OS.get_process_id()
	slot = "user://sound-%d.json" % OS.get_process_id()
	var legacy := ConfigFile.new()
	legacy.set_value("drive","Master audio",3)
	legacy.set_value("sound","Radio",-100)
	legacy.set_value("sound","Weather","bad")
	legacy.save(path)
	await _load_drive()
	panel = prefs.mixer
	capture.buffer_length = 2.0
	AudioServer.add_bus_effect(0,capture)
	var ok := await _mix()
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	if ok:
		ok = await _on_road()
	if not ok:
		push_error("Sound failure at "+stage)
	paused = false
	Input.action_release("move_forward")
	await _cleanup()
	var deadline := Time.get_ticks_msec()+450
	while Time.get_ticks_msec()<deadline:
		await process_frame
	DirAccess.remove_absolute(path)
	if ok:
		print("SOUND_OK ", "touch" if touch else "desktop")
	quit(0 if ok else 1)

func _press(at: Vector2) -> void:
	for down in [true,false]:
		if touch:
			_finger(4,at,down)
		else:
			var mouse := InputEventMouseButton.new()
			mouse.button_index = MOUSE_BUTTON_LEFT
			mouse.position = at
			mouse.pressed = down
			root.push_input(mouse,true)
	await process_frame
	await process_frame

func _button(button: Button) -> void:
	await _press(button.get_global_rect().get_center())

func _level(i: int) -> float:
	return AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(panel.BUSES[i]))

func _peak(i: int, bypass_button := false, radar: AudioStreamPlayer = null) -> float:
	var until := Time.get_ticks_msec()+180
	while Time.get_ticks_msec()<until:
		await process_frame
	capture.clear_buffer()
	if radar:
		radar.play()
	elif bypass_button:
		# Exercise the bus itself even though Test refuses muted channels.
		panel.preview.bus = panel.BUSES[i]
		panel.preview.play()
	else:
		await _button(panel.listen[i])
	until = Time.get_ticks_msec()+500
	while Time.get_ticks_msec()<until:
		await process_frame
	var frames := capture.get_frames_available()
	if frames==0:
		return -1
	var peak := 0.0
	for sample in capture.get_buffer(frames):
		peak = maxf(peak,absf(sample.x))
	return peak

func _mix() -> bool:
	stage = "legacy settings and malformed optional levels"
	if not is_equal_approx(_level(0),0.6) or _level(3)!=1 or _level(4)!=1:
		return false
	transfer.controls._pause(true)
	for i in 4:
		await process_frame
	stage = "opening sound mix"
	if touch:
		await _press(pad.buttons[-15][0].get_center())
	else:
		await _button(prefs.buttons[5])
	if not panel.is_visible_in_tree() or not paused:
		return false
	stage = "control bounds"
	for button in panel.buttons:
		var rect: Rect2 = button.get_global_rect()
		if not Rect2(0,0,1280,720).encloses(rect):
			return false
		for other in panel.buttons:
			if other!=button and rect.intersects(other.get_global_rect()):
				return false
	stage = "routing"
	for i in 7:
		if AudioServer.get_bus_index(panel.BUSES[i])<0:
			return false
		await _button(panel.less[i])
		if not is_equal_approx(_level(i),0.4 if i==0 else 0.8):
			return false
		await _button(panel.more[i])
	stage = "radar chime follows traffic volume"
	hud.traffic_view(1)
	var radar = hud.radar
	# The actual radar player is suspended in pause menus.
	transfer.controls._pause(false)
	var audible := await _peak(2,false,radar.chime)
	transfer.controls._pause(true)
	panel.show()
	await process_frame
	for i in 5:
		await _button(panel.less[2])
	transfer.controls._pause(false)
	var silent := await _peak(2,false,radar.chime)
	transfer.controls._pause(true)
	panel.show()
	await process_frame
	print("Radar peak %.5f, Traffic off %.5f" % [audible,silent])
	if audible<0.02 or silent<0 or silent>0.0001:
		return false
	stage = "focus preset and preview"
	await _button(panel.focus_button)
	if panel.levels!=[3,5,3,1,1,4,5]:
		return false
	var signal_peak := await _peak(6)
	var music_peak := await _peak(4)
	print("Master output peak, race cue %.5f radio %.5f" % [signal_peak,music_peak])
	if signal_peak<0.03 or absf(music_peak/signal_peak-0.2)>0.03:
		return false
	await _button(panel.less[4])
	await _button(panel.listen[4])
	if _level(4)>0.0001 or panel.preview.playing or not "off" in panel.status.text:
		return false
	stage = "muted radio and independent race cues"
	var muted := await _peak(4,true)
	var isolated := await _peak(6)
	print("Radio off %.5f race cue %.5f" % [muted,isolated])
	if muted<0 or muted>0.0001 or absf(isolated-signal_peak)>0.003:
		return false
	for i in 3:
		await _button(panel.less[0])
	await _button(panel.reset_button)
	if _level(0)>0.0001 or _level(4)!=1 or panel.levels[0]!=0:
		return false
	await _button(panel.more[0])
	await _button(panel.focus_button)
	var saved: String = prefs.path
	prefs.path = path+"/no-file"
	await _button(panel.less[1])
	if not "failed" in panel.status.text:
		return false
	prefs.path = saved
	await _button(panel.more[1])
	await _button(panel.back_button)
	if panel.visible or not paused:
		return false
	stage = "save other settings and reload"
	prefs.cycle(2)
	transfer.controls._pause(false)
	await _cleanup()
	await _load_drive()
	panel = prefs.mixer
	print("Reloaded ",panel.levels)
	return panel.levels==[1,5,3,1,1,4,5] and prefs.choices[2]==1 and is_equal_approx(_level(0),0.2)

func _on_road() -> bool:
	stage = "enable normally skipped soundscape"
	sound = job.drive_audio
	sound.setup()
	sound.sounded.connect(func(kind): calls.append(kind))
	var life = job.police.life
	var night = job.story.night
	if not life.engine:
		life._soundscape()
	if not night.hiss:
		night._weather()
	if life.engine.motor.bus!=&"Vehicle" or life.impact.bus!=&"Vehicle" or night.hiss.bus!=&"Weather" or night.thunder.bus!=&"Weather":
		return false
	stage = "A2 launch and manual shift cues"
	box.change_mode(true,0)
	await _key(KEY_B)
	await _key(KEY_6)
	_pedal(KEY_W,true)
	for i in 445:
		await physics_frame
	print("Race cue sequence ",calls," at ",car.forward_speed()*3.6," km/h")
	if calls!=[0,0,0,1,2] or not sound.wind.playing or not job.jobs.running():
		return false
	_shift(KEY_L)
	for i in 145:
		await physics_frame
	if calls!=[0,0,0,1,2,2]:
		return false
	stage = "speed and tunnel"
	_pedal(KEY_W,false)
	var slow: float = sound.wind.volume_linear
	await _key(KEY_Q)
	await _enter()
	life.motorway.course_closed = true
	box.change_mode(false,0)
	job.events._place_car(Vector3(57,0.64,-1380),0,false)
	car.linear_velocity = Vector3.FORWARD*50
	for i in 40:
		await physics_frame
	var fast: float = sound.wind.volume_linear
	if fast<=slow or sound.cover!=0:
		return false
	for i in 130:
		await physics_frame
	print("Wind slow %.4f fast %.4f covered %.4f rain %.1f dB" % [slow,fast,sound.wind.volume_linear,night.hiss.volume_db])
	if sound.cover!=1 or sound.wind.volume_linear>=fast or not AudioServer.is_bus_effect_enabled(sound.vehicle_bus,0) or night.hiss.volume_db> -42:
		return false
	job.events._place_car(Vector3(57,0.64,-2220),0,false)
	for i in 30:
		await physics_frame
	return not sound.wind.playing and sound.cover==0 and not AudioServer.is_bus_effect_enabled(sound.vehicle_bus,0) and night.hiss.volume_db== -25
