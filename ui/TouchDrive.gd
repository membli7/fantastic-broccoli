extends Control

const PAD := Vector2(153,474)
const MINT := Color("58f6cf")
const INK := Color("071b29df")
const ANALOG := ["move_left","move_right","move_forward","move_back"]
const HELD := {KEY_W:"move_forward",KEY_S:"move_back",KEY_SHIFT:"sprint",KEY_SPACE:"jump"}
var job
var buttons := {}
var fingers := {}
var shifted := {}
var stick := Vector2.ZERO
var layout := []
var driving := false
var pulse_held := false
var extra := false
var panel := StyleBoxFlat.new()
const QUALITY := ["BATTERY", "BALANCED", "DETAIL"]
const SCALES := [0.55,0.68,0.82]
const RAIN := [0,120,250]
const SETTINGS := "user://display.cfg"
var quality := 1
var one_thumb := false
const DRIVE_PAD := Rect2(PAD-Vector2(103,103),Vector2(206,206))
const READOUT := Rect2(PAD+Vector2(-103,107),Vector2(206,27))
const STICK_MODE := -6
const TRAVEL := 76.0
const PEDAL_DEAD_ZONE := 0.20
var highway_groups: Array[MultiMeshInstance3D] = []

func _set_quality(level: int, save: bool) -> void:
	quality = clampi(level,0,2)
	get_viewport().scaling_3d_scale = SCALES[quality]
	var district = job.district
	var sun: DirectionalLight3D = district.get_node("Sun")
	sun.shadow_enabled = quality==2
	sun.directional_shadow_max_distance = 24
	district.pavement.set_shader_parameter("lightweight",quality<2)
	var night = district.get_node("Midnight")
	if night.rain:
		night.rain.emitting = quality!=0
		night.rain.amount = maxi(1,RAIN[quality])
	for group in highway_groups:
		group.visibility_range_end = [275.0,365.0,460.0][quality]
	if save:
		_save_settings()

func _save_settings() -> void:
	var prefs := ConfigFile.new()
	prefs.set_value("video","quality",quality)
	prefs.set_value("touch","one_thumb",one_thumb)
	if prefs.save(SETTINGS)!=OK:
		push_warning("Could not save touch settings")
	layout.clear()
	_refresh()


func _ready() -> void:
	if OS.has_feature("android") or "--touch" in OS.get_cmdline_user_args():
		get_tree().quit_on_go_back = false
		for child in job.district.get_children():
			if child is MultiMeshInstance3D and child.visibility_range_end==540:
				highway_groups.append(child)
		var prefs := ConfigFile.new()
		if prefs.load(SETTINGS)==OK:
			var saved = prefs.get_value("video","quality",1)
			if saved is int:
				quality = saved
			var mode = prefs.get_value("touch","one_thumb",false)
			one_thumb = mode is bool and mode
		_set_quality(quality,false)
		Engine.max_fps = 30
		Input.emulate_mouse_from_touch = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	panel.set_corner_radius_all(18)
	panel.set_border_width_all(2)
	job.get_parent().get_node("DriveSettings").mixer.visibility_changed.connect(_mix_changed)
	job.transfer.controls.pause_changed.connect(_pause)
	job.transfer.controls.router.mode_changed.connect(_mode)
	_refresh()

func _mode(_old: int,_new: int) -> void:
	_release_all()

func _mix_changed() -> void:
	layout.clear()
	_refresh()

func _pause(_paused: bool) -> void:
	_release_all()
	layout.clear()
	_refresh()

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		job.transfer.controls._pause(not get_tree().paused)
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_APPLICATION_PAUSED:
		_release_all()

func _exit_tree() -> void:
	_release_all()

func _process(_dt: float) -> void:
	_refresh()
	# A remote ready change must not rebuild the layout and release held pedals.
	if not buttons.has(0):
		return
	var action: String = job.jobs.grid_action()
	if action=="":
		if buttons.erase(KEY_Z):
			queue_redraw()
		return
	var label := "WATCH A2" if action=="watch" else ("START PAIR" if action=="pair" else "A2 GRID")
	if not buttons.has(KEY_Z) or buttons[KEY_Z][1]!=label:
		# Keep Watch clear of the queue target across a finish.
		_button(KEY_Z,label,700 if action=="watch" else 514,288,150)
		queue_redraw()

func _button(key: int,label: String,x: int,y: int,w:=108,h:=72) -> void:
	buttons[key] = [Rect2(x,y,w,h),label]

func _race_buttons(roster: bool) -> void:
	var names := ["ZURI","KAMAU","AMANI","SOLO","MANAGE"] if roster else ["RIVAL","CAR","STAKE","CREW","FRONT ROW"]
	for i in names.size():
		if i==4 and not roster and job.jobs.race.league.partner<0:
			continue
		_button(KEY_1+i,"%d   %s" % [i+1,names[i]],26,114+i*86,202,76)
	_button(KEY_Q,"BACK",26,550,202)
	_button(KEY_V,"TUNE",1050,186,208)
	_button(KEY_B,"CLOSE",1050,276,208)
	# Selecting a driver and committing a wager must never share a hit target.
	if roster:
		_button(KEY_ENTER,"SELECT",1050,380,208,86)
	else:
		_button(KEY_ENTER,"START RACE",1050,500,208,86)

func _refresh() -> void:
	var w = job.jobs
	var board: bool = w.menu or w.result!="" or job.story.menu or job.story.mobile
	var state := [board,job.transfer.seated,get_tree().paused,w.result!="",w.index,job.story.stage>0,job.events.active,w.page,w.menu,job.story.menu,job.story.mobile]
	if layout==state:
		return
	layout = state
	_release_all()
	driving = job.transfer.seated
	buttons.clear()
	queue_redraw()
	if get_tree().paused:
		var prefs = job.get_parent().get_node_or_null("DriveSettings")
		if prefs:
			for i in prefs.choices.size():
				_button(-10-i,prefs.caption(i),140+510*(i%2),25+84*(i/2),490,72)
		_button(-3,"GRAPHICS    /    "+QUALITY[quality],140,529,490,72)
		_button(-4,"Y   /   NIGHT CONVOY" if job.transfer.controls.pad_device>=0 else "LAN   /   NIGHT CONVOY",140,617,360,80)
		_button(-5,"DRIVER STYLE",520,617,300,80)
		_button(STICK_MODE,"STICK   /   "+("ONE THUMB" if one_thumb else "STEER ONLY"),650,529,490,72)
		_button(KEY_ESCAPE,"RESUME",840,617,300,80)
		return
	_button(KEY_ESCAPE,"II",925,20,90,64)
	if board:
		if w.result!="":
			if w.index==10:
				if not w.race.personal:
					_button(KEY_B,"RACE BOARD",418,530,210)
				_button(KEY_Q,"LEAVE",535 if w.race.personal else 650,530,210)
				return
			_button(KEY_T,"RETRY",395,510,150)
			_button(KEY_B,"BOARD",566,510,150)
			_button(KEY_Q,"LEAVE",737,510,150)
			return
		if w.menu and w.page in [5,6]:
			_race_buttons(w.page==6)
			return
		if w.menu and w.page==4:
			var parts := ["PAINT","RIMS","BODY KIT","ENGINE","GLOW","AUX KIT","HANDLING","LIVERY"]
			for i in parts.size():
				_button(KEY_1+i,"%d   %s" % [i+1,parts[i]],26,30+i*64,202,58)
			_button(KEY_Q,"BACK",26,552,202)
			_button(KEY_B,"CLOSE",1050,276,208)
			_button(KEY_ENTER,"FIT BUILD",1050,380,208,86)
			return
		for i in 7:
			_button(KEY_1+i,str(i+1),26+(i%2)*108,188+(i/2)*90,96,80)
		_button(KEY_Q,"BACK",26,552,198)
		_button(KEY_B,"JOBS",1050,290,100)
		_button(KEY_G,"GARAGE",1158,290,110)
		_button(KEY_ENTER,"CONFIRM",1050,380,218)
		_button(KEY_SPACE,"BID",1050,470,100)
		_button(KEY_V,"TUNE",1158,470,110)
		_button(KEY_A,"<",1050,560,100)
		_button(KEY_D,">",1158,560,110)
		return
	if w.index==w.PULSE:
		_button(KEY_F,"PULSE",995,290,140,86)
	else:
		_button(KEY_E,"USE / E",1010,300,126)
	_button(KEY_SPACE,"DRIFT" if driving else "JUMP",1146,300,116)
	_button(KEY_SHIFT,"NITRO" if driving else "RUN",864,398,124,102)
	if driving:
		_button(KEY_S,"BRAKE",999,398,120,102)
		_button(KEY_W,"GAS",1130,398,132,102)
		if job.car.gearbox.manual:
			_button(KEY_K,"DOWN",999,512,120,78)
			_button(KEY_L,"UP",1130,512,132,78)
	_button(KEY_G,"GARAGE",146,288,116)
	if w.index>=0 or job.story.stage or job.events.active!="":
		if w.index==10:
			_button(KEY_Q,"FORFEIT",278,288,138)
			if w.race.league.mate:
				_button(KEY_F,"CREW",430,288)
		else:
			_button(KEY_T,"RETRY",278,288)
			_button(KEY_Q,"LEAVE",396,288)
	else:
		_button(KEY_B,"JOBS",278,288)
		_button(KEY_U,"RACES",396,288)
	_extra_buttons()

# This tray does not change driving mode. Leave active pedals and steering alone.
func _extra_buttons() -> void:
	var keys := [KEY_V,KEY_P,KEY_H,KEY_R,KEY_C,KEY_M,KEY_J,KEY_X,KEY_N,KEY_Y]
	var names := ["TUNE","CHASE","CONVOY","RESET" if driving else "RECALL","VIEW","TRAFFIC","RADIO","SWITCH","SEND","DEFEND"]
	_button(0,"LESS" if extra else "MORE",28,288)
	for i in keys.size():
		if extra:
			_button(keys[i],names[i],274+(i%5)*114,382+(i/5)*84,106,74)
		else:
			buttons.erase(keys[i])
	queue_redraw()

func _draw() -> void:
	var font := ThemeDB.fallback_font
	if buttons.has(0):
		if driving and one_thumb:
			_draw_drive_stick(font)
		else:
			draw_circle(PAD,103,Color("081827bb"))
			draw_arc(PAD,103,0,TAU,64,MINT,2,true)
			draw_circle(PAD+stick*TRAVEL,34,MINT)
			draw_string(font,PAD+Vector2(-100,133),"STEER" if driving else "MOVE",HORIZONTAL_ALIGNMENT_CENTER,200,17,Color.WHITE)
	for key in buttons:
		var rect: Rect2 = buttons[key][0]
		var active := fingers.values().has(key)
		panel.bg_color = MINT if active else INK
		panel.border_color = MINT if key in [KEY_W,KEY_E,KEY_ENTER,KEY_SHIFT] else Color("729ca8")
		draw_style_box(panel,rect)
		draw_string(font,rect.position+Vector2(0,rect.size.y/2+7),buttons[key][1],HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,20,INK if active else Color.WHITE)

func _draw_drive_stick(font: Font) -> void:
	var band := TRAVEL*PEDAL_DEAD_ZONE
	var amber := Color("ffbc5f")
	draw_rect(DRIVE_PAD,Color("081827de"))
	draw_rect(DRIVE_PAD,MINT,false,2)
	draw_rect(Rect2(PAD-Vector2(102,band),Vector2(204,2*band)),Color("294457"))
	draw_line(PAD-Vector2(0,102),PAD+Vector2(0,102),Color("5a7488"),2)
	draw_string(font,PAD+Vector2(-100,-68),"GAS",HORIZONTAL_ALIGNMENT_CENTER,200,17,MINT)
	draw_string(font,PAD+Vector2(-100,86),"BRAKE",HORIZONTAL_ALIGNMENT_CENTER,200,17,amber)
	var power: float = job.transfer.controls.touch_pedal
	var tint := amber if power<0 else MINT
	draw_circle(PAD+stick*TRAVEL,24,tint)
	var text := "COAST" if power==0 else "%s  %d%%" % ["GAS" if power>0 else "BRAKE",roundi(absf(power)*100)]
	draw_rect(READOUT,INK)
	draw_string(font,PAD+Vector2(-100,127),text,HORIZONTAL_ALIGNMENT_CENTER,200,18,tint)

func _strength(value: float,dead_zone: float) -> float:
	return signf(value)*maxf(0,absf(value)-dead_zone)/(1.0-dead_zone)

func _axis(pos: Vector2) -> void:
	var raw := (pos-PAD)/TRAVEL
	stick = raw.limit_length()
	var value := stick*maxf(0,(stick.length()-0.13)/0.87)/maxf(0.01,stick.length())
	if driving and one_thumb:
		# Independent travel lets a thumb steer at full throttle. Small sideways
		# errors on a straight and vertical errors while coasting stay neutral.
		stick = raw.clamp(-Vector2.ONE,Vector2.ONE)
		value.x = _strength(stick.x,0.15)
		job.transfer.controls.touch_pedal = _strength(-stick.y,PEDAL_DEAD_ZONE)
	var powers := [-value.x,value.x,-value.y,value.y]
	for i in (2 if driving else 4):
		if powers[i]>0:
			Input.action_press(ANALOG[i],powers[i])
		else:
			Input.action_release(ANALOG[i])
	queue_redraw()

func _key(code: int,down: bool) -> void:
	# A single thumb can accelerate and boost. Releasing one never cancels the other.
	var pulse: bool = code==KEY_F and (pulse_held or job.jobs.index==job.jobs.PULSE)
	if pulse:
		pulse_held = down
	if driving and (code in [KEY_W,KEY_SHIFT] or pulse):
		if fingers.values().has(KEY_SHIFT) or fingers.values().has(KEY_W) or pulse_held:
			Input.action_press("move_forward")
		else:
			Input.action_release("move_forward")
	if HELD.has(code) and code!=KEY_W:
		var action: String = HELD[code]
		if down:
			Input.action_press(action)
		else:
			Input.action_release(action)
		if code==KEY_SPACE:
			if down:
				Input.action_press("handbrake")
			else:
				Input.action_release("handbrake")
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	get_viewport().push_input(event,true)

func _release(id: int) -> void:
	var code: int = fingers.get(id,-2)
	fingers.erase(id)
	shifted.erase(id)
	if code==-1:
		_axis(PAD)
	elif code>0 and not fingers.values().has(code):
		_key(code,false)
	queue_redraw()

func _release_all() -> void:
	for id in fingers.keys():
		_release(id)

func _input(event: InputEvent) -> void:
	if get_tree().paused:
		var settings = job.get_parent().get_node("DriveSettings")
		if settings.convoy.visible or settings.wardrobe.visible or settings.mixer.visible:
			return
	if event is InputEventScreenTouch:
		get_viewport().set_input_as_handled()
		if not event.pressed or event.canceled:
			_release(event.index)
			return
		job.transfer.controls.pad_device = -1
		# A previous tap can change boards before the next rendered frame.
		if job.jobs.menu and job.jobs.page in [5,6]:
			_refresh()
		for key in buttons:
			if buttons[key][0].has_point(event.position):
				if key==KEY_Z and (buttons[key][1]=="WATCH A2")!=(job.jobs.grid_action()=="watch"):
					return
				if key<=-10:
					job.get_parent().get_node("DriveSettings").cycle(-10-key)
					layout.clear()
					_refresh()
				elif key==STICK_MODE:
					one_thumb = not one_thumb
					_save_settings()
				elif key==-5:
					job.get_parent().get_node("DriveSettings").wardrobe.show()
				elif key==-4:
					job.get_parent().get_node("DriveSettings").convoy.show()
				elif key==-3:
					_set_quality((quality+1)%3,true)
				elif key==0:
					extra = not extra
					_extra_buttons()
				elif not fingers.values().has(key):
					fingers[event.index] = key
					queue_redraw()
					_key(key,true)
				return
		if buttons.has(0):
			var on_stick: bool = event.position.distance_to(PAD)<126
			if driving and one_thumb:
				on_stick = DRIVE_PAD.has_point(event.position)
			if on_stick and not fingers.values().has(-1):
				fingers[event.index] = -1
				_axis(event.position)
			else:
				fingers[event.index] = -2
	elif event is InputEventScreenDrag and fingers.has(event.index):
		get_viewport().set_input_as_handled()
		var current: int = fingers[event.index]
		# Let a single thumb trade throttle for handbrake and back while
		# the other stays on steering. Keep the manual shift gestures below.
		if driving and current in [KEY_W,KEY_SPACE]:
			var target := KEY_SPACE if current==KEY_W else KEY_W
			if buttons.has(target) and buttons[target][0].has_point(event.position) and not fingers.values().has(target):
				_release(event.index)
				fingers[event.index] = target
				_key(target,true)
				return
		if driving and current in [KEY_W,KEY_S,KEY_SHIFT]:
			# Swipe to the paddle and back without lifting off the pedal.
			var paddle := KEY_K if current==KEY_S else KEY_L
			if buttons.has(paddle) and buttons[paddle][0].has_point(event.position):
				if not shifted.has(event.index):
					shifted[event.index] = true
					_key(paddle,true)
					_key(paddle,false)
				return
			if buttons[current][0].has_point(event.position):
				shifted.erase(event.index)
			for pedal in [KEY_W,KEY_S,KEY_SHIFT]:
				if buttons.has(pedal) and buttons[pedal][0].has_point(event.position) and not fingers.values().has(pedal):
					_release(event.index)
					fingers[event.index] = pedal
					_key(pedal,true)
					return
		match current:
			-1: _axis(event.position)
			-2: job.transfer.controls.look.emit(event.relative*1.5)
