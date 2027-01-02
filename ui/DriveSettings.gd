extends CanvasLayer

const AUDIO := 5
const TRAFFIC := 8
const LIGHTS := 9
const REDUCED := 10
const REVERSE := 11
var mixer := preload("res://ui/SoundMix.gd").new()
var path := "user://drive.cfg"
const NAMES := ["Field of view", "Look speed", "Vertical look", "Boost zoom", "Frame limit", "Master audio", "Anti-aliasing", "Transmission", "Traffic view", "Headlights", "Reduced effects", "Reverse"]
const OPTIONS := [[55,60,65,70,75,80,85], [50,75,100,125,150,200], ["Normal","Inverted"], ["Off","On"], [30,45,60,90,120,144], [0,20,40,60,80,100], ["Off","2x","4x"], ["Automatic","Manual"], ["Mirror","Radar","Off"], ["Auto","Low","High"], ["Off","On"], ["Hold","Lift first"]]
var choices := [2,2,0,1,2,5,0,0,0,0,0,0]
var mobile := OS.has_feature("android") or "--touch" in OS.get_cmdline_user_args()
var convoy := preload("res://ui/ConvoyPanel.gd").new()
var convoy_button: Button
var wardrobe := preload("res://ui/Wardrobe.gd").new()
var wardrobe_button: Button
var buttons: Array[Button] = []
@onready var rig = $"../CameraRig"
@onready var controls = $"../Session/GameInput"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 24
	visible = false
	if mobile:
		choices[4] = 0
		choices[TRAFFIC] = 1
	var config := ConfigFile.new()
	if config.load(path)==OK:
		for i in choices.size():
			var value = config.get_value("drive",NAMES[i],choices[i])
			if value is int and value>=0 and value<OPTIONS[i].size():
				choices[i] = value
	mixer.restore(config,choices[AUDIO])
	controls.pause_changed.connect(set_visible)
	if not mobile:
		var shade := ColorRect.new()
		shade.color = Color("06141ee0")
		add_child(shade)
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var stack := VBoxContainer.new()
		add_child(stack)
		stack.set_anchors_preset(Control.PRESET_CENTER)
		stack.offset_left = -222
		stack.offset_top = -345
		stack.offset_right = 222
		stack.offset_bottom = 284
		var title := Label.new()
		title.text = "NAIROBI   /   DRIVER SETTINGS"
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.modulate = Color("5ce6cd")
		title.add_theme_font_size_override("font_size",24)
		stack.add_child(title)
		for i in choices.size()+3:
			var button := Button.new()
			button.custom_minimum_size = Vector2(444,38)
			button.add_theme_font_size_override("font_size",20)
			stack.add_child(button)
			if i==choices.size():
				convoy_button = button
				button.text = "LAN    /    Night Convoy    /    Pad Y"
				button.pressed.connect(convoy.show)
			elif i==choices.size()+1:
				wardrobe_button = button
				button.text = "Driver style"
				button.pressed.connect(wardrobe.show)
			elif i==choices.size()+2:
				button.text = "Resume    /    Esc"
				button.pressed.connect(controls._pause.bind(false))
			else:
				button.pressed.connect(cycle.bind(i))
				buttons.append(button)
		mixer.visibility_changed.connect(func():
			stack.visible = not mixer.visible
			if visible and not mixer.visible:
				buttons[AUDIO].grab_focus())
		convoy.visibility_changed.connect(func(): stack.visible = not convoy.visible)
		wardrobe.visibility_changed.connect(func(): stack.visible = not wardrobe.visible)
		visibility_changed.connect(func():
			if visible: buttons[0].grab_focus())
	convoy.net = $"../Convoy"
	add_child(convoy)
	wardrobe.player = $"../World/Player/Runner"
	add_child(wardrobe)
	add_child(mixer)
	controls.pause_changed.connect(func(_paused):
		convoy.hide()
		wardrobe.hide()
		mixer.hide())
	apply.call_deferred()

func _input(event: InputEvent) -> void:
	if not visible or convoy.visible or mixer.visible or wardrobe.visible:
		return
	if event is InputEventJoypadButton and event.is_action_pressed("interact"):
		controls.pad_device = event.device
		convoy.show()
		get_viewport().set_input_as_handled()

func _unhandled_key_input(event: InputEvent) -> void:
	if get_tree().paused or not event is InputEventKey or not event.pressed or event.echo:
		return
	var lights_key: bool = event.physical_keycode==KEY_I or event.keycode==KEY_I
	if lights_key or event.physical_keycode==KEY_M or event.keycode==KEY_M:
		var job = get_node_or_null("../BeforeKickoff")
		if job and job.transfer.seated and not job.jobs.menu and not job.story.menu and not job.story.mobile:
			cycle(LIGHTS if lights_key else TRAFFIC)
			if lights_key:
				job.transfer.notice.emit(caption(LIGHTS))
			get_viewport().set_input_as_handled()

func caption(i: int) -> String:
	if i==AUDIO:
		return "Sound mix    /    %d%%" % OPTIONS[AUDIO][choices[AUDIO]]
	if i==3 and choices[REDUCED]==1 and choices[3]==1:
		return "Boost zoom    /    On (paused)"
	var suffix: String = {0:"°",1:"%",4:" FPS",AUDIO:"%"}.get(i,"")
	return "%s    /    %s%s" % [NAMES[i],OPTIONS[i][choices[i]],suffix]

func cycle(i: int) -> void:
	if i==AUDIO:
		mixer.show()
		return
	choices[i] = (choices[i]+1)%OPTIONS[i].size()
	apply()
	if not save_preferences():
		push_warning("Could not save driving preferences")

func save_preferences() -> bool:
	var config := ConfigFile.new()
	for k in choices.size():
		config.set_value("drive",NAMES[k],choices[k])
	mixer.write(config)
	return config.save(path)==OK

func apply() -> void:
	rig.base_fov = float(OPTIONS[0][choices[0]])
	rig.look_scale = Vector2(1,1 if choices[2]==0 else -1)*float(OPTIONS[1][choices[1]])/100.0
	rig.boost_zoom = choices[3]==1
	Engine.max_fps = OPTIONS[4][choices[4]]
	mixer.apply()
	get_viewport().msaa_3d = choices[6]
	var car = $"../World/Hatchback"
	$"../Transfer".lift_first = choices[REVERSE]==1
	car.reduced_effects = choices[REDUCED]==1
	car.gearbox.change_mode(choices[7]==1,car.forward_speed())
	$"../YardHUD".traffic_view(choices[TRAFFIC])
	var job = get_node_or_null("../BeforeKickoff")
	if job:
		job.lights.mode = choices[LIGHTS]
	refresh_captions()

func refresh_captions() -> void:
	for i in buttons.size():
		buttons[i].text = caption(i)
