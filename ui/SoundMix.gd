extends ColorRect

const DriveAudio = preload("res://core/DriveAudio.gd")
const BUSES := ["Master","Vehicle","Traffic","Weather","Radio","Action","Race cues"]
const DETAILS := ["All game sound","Engine, tyres, impacts and wind","City, passing traffic and radar","Rain and thunder","Night Wire music","Sirens, helicopter and pulse cannon","Starts, upshifts and braking points"]
const ICE := Color("66efd2")
const PAPER := Color("f4f6ea")
const INK := Color("081822")
var levels := [5,5,5,5,5,5,5]
var buttons: Array[Button] = []
var less: Array[Button] = []
var more: Array[Button] = []
var listen: Array[Button] = []
var status := Label.new()
var preview := AudioStreamPlayer.new()
var focus_button: Button
var reset_button: Button
var back_button: Button

func _ready() -> void:
	color = INK
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()
	preview.stream = DriveAudio.tone(DriveAudio.Cue.SHIFT)
	preview.volume_db = -12
	add_child(preview)
	for i in BUSES.size():
		var y := 100+70*i
		less.append(_button("−",Vector2(485,y),80,_change.bind(i,-1)))
		more.append(_button("+",Vector2(918,y),80,_change.bind(i,1)))
		listen.append(_button("Test",Vector2(1018,y),154,_listen.bind(i)))
	reset_button = _button("Full mix",Vector2(108,618),210,_preset.bind(false))
	focus_button = _button("Race focus",Vector2(334,618),220,_preset.bind(true))
	back_button = _button("Back",Vector2(1018,618),154,hide,true)
	status.position = Vector2(578,620)
	status.size = Vector2(425,56)
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.add_theme_font_size_override("font_size",17)
	status.modulate = Color("ffbf61")
	add_child(status)
	visibility_changed.connect(_visibility)

func _button(title: String,at: Vector2,width: float,action: Callable,primary := false) -> Button:
	var button := Button.new()
	button.position = at
	button.size = Vector2(width,58)
	button.text = title
	button.add_theme_font_size_override("font_size",22)
	for state in ["normal","hover","pressed"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(9)
		style.bg_color = ICE if primary else Color("193948")
		if state!="normal":
			style.bg_color = style.bg_color.lightened(0.2)
		button.add_theme_stylebox_override(state,style)
		button.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",INK if primary else PAPER)
	button.pressed.connect(action)
	buttons.append(button)
	add_child(button)
	return button

func _visibility() -> void:
	if is_visible_in_tree():
		status.text = "Changes save on this device."
		less[0].grab_focus()
		queue_redraw()
	else:
		preview.stop()

func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_string(font,Vector2(108,61),"JUNCTION   /   SOUND MIX",HORIZONTAL_ALIGNMENT_LEFT,-1,30,ICE)
	draw_string(font,Vector2(594,59),"Presets keep your master level. Test plays a short tone.",HORIZONTAL_ALIGNMENT_RIGHT,578,18,PAPER)
	for i in BUSES.size():
		var y := 100+70*i
		var tint := ICE if i==0 else (Color("ffbf61") if i==6 else PAPER)
		draw_string(font,Vector2(109,y+23),BUSES[i],HORIZONTAL_ALIGNMENT_LEFT,-1,23,tint)
		draw_string(font,Vector2(109,y+48),DETAILS[i],HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("99bacb"))
		for j in 5:
			draw_rect(Rect2(588+j*45,y+20,39,18),tint if levels[i]>j else Color("244150"))
		draw_string(font,Vector2(819,y+36),"%d%%" % (20*levels[i]) if levels[i] else "Off",HORIZONTAL_ALIGNMENT_CENTER,85,20,tint)

func restore(config: ConfigFile,master: int) -> void:
	levels[0] = master
	for i in range(1,BUSES.size()):
		var value = config.get_value("sound",BUSES[i],5)
		levels[i] = value if value is int and value in range(6) else 5

func write(config: ConfigFile) -> void:
	for i in range(1,BUSES.size()):
		config.set_value("sound",BUSES[i],levels[i])

func apply() -> void:
	for i in BUSES.size():
		var index := AudioServer.get_bus_index(BUSES[i])
		AudioServer.set_bus_volume_linear(index,levels[i]/5.0)
	queue_redraw()

func _save() -> void:
	var prefs = get_parent()
	prefs.choices[prefs.AUDIO] = levels[0]
	apply()
	prefs.refresh_captions()
	status.text = "Saved" if prefs.save_preferences() else "Save failed. Active for this session only."

func _change(i: int,step: int) -> void:
	levels[i] = clampi(levels[i]+step,0,5)
	_save()

func _preset(focus: bool) -> void:
	var values := [5,3,1,1,4,5] if focus else [5,5,5,5,5,5]
	for i in values.size():
		levels[i+1] = values[i]
	_save()

func _listen(i: int) -> void:
	preview.stop()
	if not levels[0] or not levels[i]:
		status.text = ("Master" if not levels[0] else BUSES[i])+" is off."
		return
	status.text = "Testing "+BUSES[i]
	preview.bus = BUSES[i]
	preview.play()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventScreenTouch:
		return
	get_viewport().set_input_as_handled()
	if event.pressed and not event.canceled:
		for button in buttons:
			if button.get_global_rect().has_point(event.position):
				button.pressed.emit()
				return
