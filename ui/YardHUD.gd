extends CanvasLayer

@onready var transfer = $"../Transfer"
var prompt := Label.new()
var speed := Label.new()
var boost := Label.new()
var tank := ColorRect.new()
var remaining := 0.0
var mirror
var radar
var traffic_mode := -1
var manual_display := false
var touch_active := false


func _ready() -> void:
	if (OS.has_feature("android") or "--touch" in OS.get_cmdline_user_args()) and has_node("../BeforeKickoff"):
		_mount_touch.call_deferred()
	_badge(prompt, Control.PRESET_CENTER_BOTTOM, Vector2(0, -36), 19)
	_badge(speed, Control.PRESET_BOTTOM_RIGHT, Vector2(-36, -36), 27)
	_badge(boost, Control.PRESET_BOTTOM_LEFT, Vector2(36,-36), 16)
	boost.grow_horizontal = Control.GROW_DIRECTION_END
	boost.custom_minimum_size.x = 225
	boost.add_child(tank)
	tank.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tank.position.x = 12
	tank.size.y = 4
	transfer.notice.connect(_notify)

func traffic_view(mode: int) -> void:
	var job = get_node_or_null("../BeforeKickoff")
	if not job or traffic_mode==mode:
		return
	traffic_mode = mode
	# Release the mirror's viewport and camera when switching to radar or off.
	for view in [mirror,radar]:
		if view:
			view.hide()
			view.queue_free()
	mirror = null
	radar = null
	if mode==0:
		mirror = preload("res://ui/RearMirror.gd").new()
		add_child(mirror)
		mirror.setup(job)
	elif mode==1:
		radar = preload("res://ui/TrafficRadar.gd").new()
		add_child(radar)
		radar.setup(job)


func _badge(label: Label, anchor: int, offset: Vector2, font_size: int) -> void:
	add_child(label)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.set_anchors_and_offsets_preset(anchor)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH if anchor == Control.PRESET_CENTER_BOTTOM else Control.GROW_DIRECTION_BEGIN
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	label.position += offset
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("ffca63") if label == speed else Color("fff6df"))
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("101f2bf2")
	panel.set_corner_radius_all(8)
	panel.set_content_margin_all(13)
	panel.border_width_bottom = 3
	panel.border_color = Color("f6aa32")
	label.add_theme_stylebox_override("normal", panel)


func _notify(message: String) -> void:
	remaining = 0.0 if message.is_empty() else 2.2
	prompt.text = message


func _physics_process(delta: float) -> void:
	remaining = maxf(0, remaining - delta)
	speed.visible = transfer.seated
	boost.visible = transfer.seated
	if speed.visible:
		var car = transfer.car
		if manual_display!=car.gearbox.manual:
			manual_display = car.gearbox.manual
			speed.add_theme_font_size_override("font_size",20 if manual_display else 27)
		var pad_active: bool = transfer.controls.pad_device>=0
		var mode := "BOOST" if car.boosting else ("REFILL" if car.nitro_depleted else "SHIFT")
		var corner := "DRIFT + steer" if touch_active else "Space + A/D   Drift"
		if pad_active:
			corner = "X + steer   Drift"
			if mode=="SHIFT":
				mode = "A"
		elif touch_active and mode=="SHIFT":
			mode = "READY"
		if car.drifting:
			var angle := atan2(absf(car.linear_velocity.dot(car.global_basis.x)),car.forward_speed())
			corner = "%s   /   Slip %d°" % [car.handling.name,roundi(rad_to_deg(angle))]
		if transfer.reverse_blocked and absf(car.forward_speed())<0.15:
			corner = "Lift to reverse"
		if car.puncture>0:
			corner = car.tyre_warning()
		var gear := "R" if car.forward_speed() < -0.15 else str(car.gearbox.gear+1)
		var indicator := "GEAR "+gear
		if manual_display:
			indicator = "M"+gear if gear!="R" else gear
			if not car.boosting and not car.nitro_depleted:
				mode = "LB-   RB+" if pad_active else ("DOWN / UP" if touch_active else "K-   L+")
		var repairs := "GARAGE" if touch_active else "G   Repairs"
		boost.text = "%s   /   %s   /   NITRO %d%%\n%s     %s" % [indicator,mode,roundi(car.nitro*100),corner,repairs]
		tank.position.y = boost.size.y-10
		tank.size.x = (boost.size.x-24)*car.nitro
		tank.color = Color("ffb54d") if car.nitro_depleted else Color("52eaff")
		speed.text = "%d km/h" % roundi(transfer.car.linear_velocity.length() * 3.6)
		if manual_display:
			var velocity: float = car.forward_speed()
			var cue: String = car.gearbox.cue(velocity)
			var load := 0.0 if car.gearbox.shift_time>0 else maxf(0,car._pedal)
			var rpm: float = car.gearbox.revs(absf(velocity),load,car.drifting)
			speed.text += "\n%d RPM" % (roundi(rpm/50)*50)
			if not cue.is_empty():
				speed.text += "   "+cue
	if remaining <= 0:
		prompt.text = transfer.hint()
	prompt.visible = not prompt.text.is_empty()
	prompt.reset_size()
	speed.reset_size()

func _mount_touch() -> void:
	touch_active = true
	var overlay := CanvasLayer.new()
	overlay.layer = 20
	add_child(overlay)
	var touch := preload("res://ui/TouchDrive.gd").new()
	touch.name = "TouchDrive"
	touch.job = $"../BeforeKickoff"
	overlay.add_child(touch)
