extends ColorRect

const Look = preload("res://actors/DriverLook.gd")
const MINT := Color("58edcc")
const PALE := Color("e5f2f4")
const INK := Color("081822")
var player: Look
var draft: Array[int] = []
var preview: Look
var studio: SubViewport
var portrait := TextureRect.new()
var notice: Label
var rows: Array[Label] = []
var buttons: Array[Button] = []
var prev: Array[Button] = []
var next: Array[Button] = []
var save_button: Button
var cancel_button: Button
var reset_button: Button
var turn_button: Button
var path := Look.PATH

func _ready() -> void:
	color = INK
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()
	var title := _label(Vector2(106,35),Vector2(600,52),29)
	title.text = "JUNCTION   /   DRIVER STYLE"
	title.modulate = MINT
	var hint := _label(Vector2(680,40),Vector2(512,42),17)
	hint.text = "Visible on foot and in Night Convoy"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	portrait.position = Vector2(116,100)
	portrait.size = Vector2(400,470)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(portrait)
	for i in Look.FIELDS.size():
		var y := 110+i*76
		prev.append(_button("<",Vector2(600,y),72,_change.bind(i,-1)))
		var field := _label(Vector2(695,y+3),Vector2(318,23),14)
		field.text = Look.FIELDS[i].to_upper()
		field.modulate = Color("91b4c6")
		rows.append(_label(Vector2(695,y+24),Vector2(335,34),23))
		next.append(_button(">",Vector2(1120,y),72,_change.bind(i,1)))
	notice = _label(Vector2(600,559),Vector2(592,36),16)
	notice.modulate = Color("ffbf61")
	_button("Turn left",Vector2(106,605),202,_turn.bind(-1))
	turn_button = _button("Turn right",Vector2(323,605),202,_turn.bind(1))
	reset_button = _button("Reset",Vector2(600,605),146,_reset)
	cancel_button = _button("Cancel",Vector2(760,605),150,_close)
	save_button = _button("Save outfit",Vector2(924,605),268,_save,true)
	visibility_changed.connect(_visibility)

func _draw() -> void:
	draw_rect(Rect2(106,102,420,470),Color("112f3e"))
	draw_circle(Vector2(316,316),177,Color("173b4c"))
	draw_arc(Vector2(316,316),178,-2.9,0.2,60,Color("306270"),2,true)
	draw_line(Vector2(106,568),Vector2(526,568),MINT,4)
	for i in 6:
		draw_line(Vector2(690,177+i*76),Vector2(1097,177+i*76),Color("254253"),1)
	if draft.size()==6:
		draw_circle(Vector2(1062,217),15,Color(Look.COLOURS[draft[1]]))
		draw_circle(Vector2(1062,521),15,Color(Look.SKIN[draft[5]]))

func _label(at: Vector2,extent: Vector2,font_size: int) -> Label:
	var label := Label.new()
	label.position = at
	label.size = extent
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",PALE)
	add_child(label)
	return label

func _button(caption: String,at: Vector2,width: int,action: Callable,primary := false) -> Button:
	var button := Button.new()
	button.position = at
	button.size = Vector2(width,62)
	button.text = caption
	button.add_theme_font_size_override("font_size",21)
	for state in ["normal","hover","pressed","hover_pressed"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(9)
		style.bg_color = MINT if primary else Color("193948")
		if state!="normal":
			style.bg_color = style.bg_color.lightened(0.19)
		button.add_theme_stylebox_override(state,style)
		button.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",INK if primary else PALE)
	button.pressed.connect(action)
	add_child(button)
	buttons.append(button)
	return button

func _visibility() -> void:
	if is_visible_in_tree():
		_open()
	elif studio:
		portrait.texture = null
		studio.queue_free()
		studio = null
		preview = null

func _open() -> void:
	# No extra camera during play. Render only after an edit or a turn.
	studio = SubViewport.new()
	studio.size = Vector2i(400,470)
	studio.world_3d = World3D.new()
	studio.transparent_bg = true
	studio.gui_disable_input = true
	studio.positional_shadow_atlas_size = 0
	add_child(studio)
	var camera := Camera3D.new()
	studio.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.07
	camera.position = Vector3(0,1.23,3.4)
	camera.look_at(Vector3(0,0.9,0))
	camera.current = true
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d5ecff")
	env.ambient_light_energy = 0.58
	camera.environment = env
	var key := DirectionalLight3D.new()
	studio.add_child(key)
	key.rotation_degrees = Vector3(-30,-36,0)
	key.light_energy = 1.2
	var rim := DirectionalLight3D.new()
	studio.add_child(rim)
	rim.rotation_degrees = Vector3(-24,138,0)
	rim.light_color = MINT
	rim.light_energy = 2.0
	preview = Look.new()
	studio.add_child(preview)
	preview.rotation.y = PI-0.36
	portrait.texture = studio.get_texture()
	draft = Look.unpack(player.code)
	_refresh()
	next[0].grab_focus()

func _change(i: int,step: int) -> void:
	draft[i] = posmod(draft[i]+step,Look.OPTIONS[i].size())
	_refresh()

func _turn(step: int) -> void:
	preview.rotate_y(step*PI/4)
	studio.render_target_update_mode = SubViewport.UPDATE_ONCE

func _reset() -> void:
	draft = Look.unpack(0)
	_refresh()

func _refresh() -> void:
	for i in rows.size():
		rows[i].text = Look.OPTIONS[i][draft[i]]
	preview.dress(Look.pack(draft))
	studio.render_target_update_mode = SubViewport.UPDATE_ONCE
	notice.text = "Preview only   /   Save to wear this outfit" if preview.code!=player.code else "Current outfit"
	queue_redraw()

func _save() -> void:
	if Look.save_style(preview.code,path)!=OK:
		notice.text = "Could not save. Your outfit is unchanged."
		return
	player.dress(preview.code)
	_close()

func _close() -> void:
	hide()
	if get_parent().wardrobe_button:
		get_parent().wardrobe_button.grab_focus()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventScreenTouch:
		return
	# TouchDrive disables mouse emulation on Android.
	get_viewport().set_input_as_handled()
	if event.pressed and not event.canceled:
		for button in buttons:
			if button.get_global_rect().has_point(event.position):
				button.pressed.emit()
				return
