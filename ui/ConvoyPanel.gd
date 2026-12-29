extends ColorRect

var net
var address := ""
var address_label := Label.new()
var state := Label.new()
var standings := Label.new()
var drift := Label.new()
var grid_line := Label.new()
var addresses := Label.new()
var host_button: Button
var join_button: Button
var leave_button: Button
var pad_help := Label.new()
var keys: Array[Button] = []
var keypad: Array[Button] = []

func _ready() -> void:
	color = Color("071622")
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()
	var title := Label.new()
	_label(title,42,30)
	title.text = "LAN   /   NIGHT CONVOY"
	title.modulate = Color("5ce6cd")
	_label(grid_line,92,19)
	_label(state,148,24)
	state.modulate = Color("ffca63")
	_label(addresses,193,20)
	_label(address_label,259,26)
	_label(standings,636,18)
	_label(drift,670,18)
	drift.modulate = Color("ffca63")
	standings.modulate = Color("5ce6cd")
	add_child(pad_help)
	pad_help.position = Vector2(997,329)
	pad_help.add_theme_font_size_override("font_size",18)
	pad_help.add_theme_constant_override("line_spacing",12)
	pad_help.modulate = Color("a9d8e5")
	pad_help.text = "CONTROLLER\nD-pad    Move\nA    Select\nX    Delete\nY    Add dot\nRB    Focus Join\nB    Back"
	for i in 12:
		var digit: String = ["1","2","3","4","5","6","7","8","9",".","0","DEL"][i]
		keypad.append(_button(digit,Vector2(359+(i%3)*122,320+(i/3)*80),112,_edit.bind(digit)))
	host_button = _button("Host",Vector2(757,320),208,_session.bind(net.host))
	join_button = _button("Join",Vector2(757,400),208,_session.bind(_join))
	leave_button = _button("Leave",Vector2(757,480),208,_session.bind(net.leave))
	_button("Back",Vector2(757,560),208,_back)
	visibility_changed.connect(_refresh)

func _label(label: Label,y: float,font_size: int) -> void:
	add_child(label)
	label.position = Vector2(0,y)
	label.size = Vector2(1280,40)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",font_size)

func _button(caption: String,at: Vector2,width: int,action: Callable) -> Button:
	var button := Button.new()
	add_child(button)
	button.text = caption
	button.position = at
	button.size = Vector2(width,70)
	button.add_theme_font_size_override("font_size",24)
	button.pressed.connect(action)
	keys.append(button)
	return button

func _back() -> void:
	hide()
	if get_parent().convoy_button:
		get_parent().convoy_button.grab_focus()

func _session(action: Callable) -> void:
	# Two taps can arrive before the next idle frame. Lock the controls now.
	action.call()
	_sync_controls()
	keys.back().grab_focus()

func _join() -> void:
	net.join(address)

func _refresh() -> void:
	if not is_visible_in_tree():
		return
	pad_help.visible = get_parent().controls.pad_device>=0
	var ips := PackedStringArray()
	for ip in IP.get_local_addresses():
		if not ip.contains(":") and not ip.begins_with("127."):
			ips.append(ip)
	addresses.text = "This device   /   "+(",   ".join(ips) if not ips.is_empty() else "No LAN IPv4 network")
	_sync_controls()
	_process(0)
	if net.peer:
		keys.back().grab_focus()
	else:
		host_button.grab_focus()

func _process(_dt: float) -> void:
	if not is_visible_in_tree():
		return
	if net.grid.heat:
		var phase := "Live" if net.grid.live() else "Final"
		grid_line.text = "A2 LAUNCH   /   Heat %d   /   %s   /   %s" % [net.grid.heat,phase,net.grid.standings()]
	elif net.grid.ready_count:
		grid_line.text = "A2 LAUNCH   /   %d ready   /   Join at Junction Garage" % net.grid.ready_count
	else:
		grid_line.text = "Trusted Wi-Fi   •   2–3 ghost drivers   •   Jobs → Radio    /    6  Race together    /    7  Drift for points"
	standings.text = "RIDGE 400   /   A1 before the first bridge   •   Cross either end at speed"
	if not net.scores.is_empty():
		standings.text = "RIDGE 400   /   "+net.standings()
	drift.text = "NEON WEAVE   /   "+(net.weave_board if net.weave_board!="" else "Start any time   •   Best score per driver this session")
	state.text = net.status
	if net.peer:
		state.text += "    /    %d of 3 visible in session" % (1+net.riders.size())
	# A host can also go offline while the panel is open.
	if host_button.disabled!=(net.peer!=null):
		_sync_controls()

func _sync_controls() -> void:
	var valid: bool = net.valid_host(address)
	var entry := "Enter address to join" if address.is_empty() else address
	if not net.peer and not address.is_empty() and not valid:
		entry += "    /    Complete the IPv4 address"
	address_label.text = "Host IPv4   /   "+entry
	host_button.disabled = net.peer!=null
	join_button.disabled = net.peer!=null or not valid
	leave_button.disabled = net.peer==null
	for button in keypad:
		button.disabled = net.peer!=null
	var focused := get_viewport().gui_get_focus_owner() as Button
	if not focused or (focused.disabled and focused in keys):
		keys.back().grab_focus()

func _edit(digit: String) -> void:
	if net.peer:
		return
	if digit=="DEL":
		address = address.left(-1)
	elif address.length()<15:
		address += digit
	_sync_controls()

func _pad(event: InputEventJoypadButton) -> bool:
	if not event.pressed:
		return false
	pad_help.show()
	match event.button_index:
		JOY_BUTTON_A:
			var focused := get_viewport().gui_get_focus_owner() as Button
			if focused in keys and not focused.disabled:
				focused.pressed.emit()
		JOY_BUTTON_B:
			_back()
		JOY_BUTTON_X:
			_edit("DEL")
		JOY_BUTTON_Y:
			_edit(".")
		JOY_BUTTON_RIGHT_SHOULDER:
			if not join_button.disabled:
				join_button.grab_focus()
		_:
			# Let Godot move focus between enabled buttons with the D-pad.
			return false
	return true

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	# TouchDrive disables mouse emulation. Share the same keypad hit boxes.
	if event is InputEventJoypadButton and _pad(event):
		get_parent().controls.pad_device = event.device
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch:
		get_viewport().set_input_as_handled()
		if event.pressed and not event.canceled:
			for button in keys:
				if not button.disabled and button.get_global_rect().has_point(event.position):
					button.pressed.emit()
					return
	elif event is InputEventKey and event.pressed:
		if event.keycode==KEY_BACKSPACE:
			_edit("DEL")
		elif event.unicode==46 or (event.unicode>=48 and event.unicode<=57):
			_edit(String.chr(event.unicode))
		else:
			return
		get_viewport().set_input_as_handled()
