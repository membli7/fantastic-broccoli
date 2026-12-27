extends RefCounted

# A closed-course drone duel. All hits affect the event shields only.
const Driver = preload("res://activities/NightDriver.gd")
const Visual = preload("res://core/RigidVisual.gd")
const MINT := Color("55ffdf")
const RED := Color("ff505e")
const DARK := Color("1a2c44")
const HEALTH := [2,3,4]
const TARGETS := [327.5,332.5,322.5]
const START := Vector3(327.5,0.64,-410)
const RADIUS := 2.65
const WARNING := 1.85
const RATE := 11025
var wave := 0
var hp := 2
var shield := 3
var trigger := false
var locked := false
var ammo := 3
var cooldown := 0.0
var recharge := 0.0
var attack := 4.6
var strike_x := 0.0
var warning := false
var intermission := 0.0
var beam_time := 0.0
var dodges := 0
var target_x := START.x
var root: Node3D
var drone: Node3D
var pods: Node3D
var zone: Node3D
var beam: MeshInstance3D
var eye: MeshInstance3D
var sounds: Array[AudioStreamPlayer] = []

func setup(w) -> void:
	w.job.story._seat(START,0)
	w.traffic.course_closed = true
	root = Node3D.new()
	root.name = "SignalBreak"
	w.gates.add_child(root)
	drone = Node3D.new()
	pods = Node3D.new()
	zone = Node3D.new()
	for group in [drone,pods,zone]:
		root.add_child(group)
	_box(drone,Vector3.ZERO,Vector3(1.8,0.84,1.5),DARK)
	_box(drone,Vector3(0,0.44,0),Vector3(1.2,0.2,0.84),Color("c1d2df"))
	for side in [-1,1]:
		_box(drone,Vector3(side*1.35,0.05,0),Vector3(1.4,0.26,0.7),DARK).rotation.z = side*0.2
		_box(drone,Vector3(side*1.93,0.18,0),Vector3(0.65,0.55,1.9),Color("47708a"))
		_box(drone,Vector3(side*1.93,0.18,0.97),Vector3(0.48,0.27,0.1),RED)
		_box(drone,Vector3(side*1.93,-0.08,0),Vector3(0.69,0.11,1.78),MINT)
		# Twin pulse emitters above the roof. No extra bodies or lights.
		_box(pods,Vector3(side*0.45,0,0),Vector3(0.23,0.17,0.88),DARK)
		_box(pods,Vector3(side*0.45,0.025,-0.36),Vector3(0.14,0.13,0.68),MINT)
		_box(pods,Vector3(side*0.45,0,0.46),Vector3(0.17,0.09,0.025),MINT)
		_box(zone,Vector3(side*RADIUS,0,0),Vector3(0.16,0.018,44),RED)
		for i in 11:
			_box(zone,Vector3(side*1.32,0,-20+i*4),Vector3(2.86,0.02,0.24),RED).rotation.y = -side*0.38
	for group in [drone,pods,zone]:
		Visual.combine(group)
		var part: MeshInstance3D = group.get_child(0)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.mesh.surface_get_material(0).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eye = _box(drone,Vector3(0,0,0.79),Vector3(1.45,0.38,0.15),MINT)
	beam = _box(root,Vector3.ZERO,Vector3(0.13,0.13,1),MINT)
	beam.hide()
	zone.hide()
	for kind in 3:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"Action"
		voice.stream = tone(kind)
		voice.volume_db = -13
		root.add_child(voice)
		sounds.append(voice)
	_position(w)
	w.tag.show()
	_display(w)

func _box(parent: Node3D,at: Vector3,dimensions: Vector3,tint: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var part := MeshInstance3D.new()
	part.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = tint
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	part.position = at
	return part

# Original falling pulse, rising warning and shield impact chirps.
static func tone(kind: int) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	var frames: int = [1764,3308,2646][kind]
	var data := PackedByteArray()
	data.resize(frames*2)
	var hz: float = [1070,430,200][kind]
	var sweep: float = [-850,550,-135][kind]
	for i in frames:
		var u := float(i)/frames
		var phase := TAU*i/RATE*(hz+0.5*sweep*u)
		var sample := (sin(phase)+0.26*sin(phase*1.98))*minf(u*42,1)*pow(1-u,1.6)
		data.encode_s16(i*2,roundi(sample*22000))
	stream.data = data
	return stream

func _position(w) -> void:
	var car: Node3D = w.car
	drone.position = Vector3(target_x,3.2+0.22*sin(4*w.time),car.position.z-29)
	drone.rotation.z = sin(w.time*3)*0.09
	pods.global_transform = car.global_transform.translated_local(Vector3(0,1.11,0))
	zone.position = Vector3(strike_x,0.076,car.position.z-14)
	zone.visible = warning
	w.tag.position = drone.position+Vector3.UP*1.5
	if beam_time>0:
		var start := pods.position+Vector3(0.45 if hp%2 else -0.45,0,-0.65)
		beam.position = start.lerp(drone.position,0.5)
		beam.look_at(drone.global_position)
		beam.scale.z = start.distance_to(drone.position)
	beam.visible = beam_time>0

func _display(w) -> void:
	var crew: String = Driver.CREWS[wave]
	eye.material_override.albedo_color = MINT if locked else Color(Driver.COLORS[wave])
	w.tag.modulate = MINT if locked else Color.WHITE
	w.tag.text = "%s   %d/%d" % [crew,hp,HEALTH[wave]]
	w.meter = "SHIELD %d/3    •    PULSE %d/3" % [shield,ammo]
	w.fraction = shield/3.0
	var prompt := ("Hold B / PULSE" if w.pad_radio() else "Hold F / PULSE") if locked else ("Steer LEFT" if target_x<w.car.position.x else "Steer RIGHT")
	if -w.car.linear_velocity.z<50.0/3.6 or w.car.basis.z.z<0.8:
		prompt = "Drive north above 50 km/h"
	elif absf(target_x-w.car.position.x)<=2.15 and not locked:
		prompt = "Tracking drone"
	elif ammo==0:
		prompt = "Cooling   %.1f s" % recharge
	if intermission>0:
		prompt = "Drone down"
	w.goal = "%d/3   %s   /   %s" % [wave+1,crew,prompt]
	if warning:
		var safe: bool = absf(w.car.position.x-strike_x)>RADIUS
		var direction := "LEFT" if strike_x>=330 else "RIGHT"
		w.goal = "%d/3   %s   /   %.1f s   /   %s" % [wave+1,crew,attack,"CLEAR   Hold lane" if safe else "DODGE "+direction]

func tick(w,dt: float) -> void:
	var car: RigidBody3D = w.car
	if w.job.story.mobile:
		trigger = false
	if -car.position.z<350 or -car.position.z>4450 or absf(car.position.x-330)>12:
		w._finish(false,"Outside the A2 course.")
		return
	beam_time = maxf(0,beam_time-dt)
	cooldown = maxf(0,cooldown-dt)
	recharge = maxf(0,recharge-dt)
	if recharge==0:
		ammo = 3
	if intermission>0:
		intermission = maxf(0,intermission-dt)
		if intermission==0:
			if wave==2:
				w.points += shield*100+dodges*25
				w._finish(true,"3 drones down   /   %d shields left   /   %d dodges" % [shield,dodges])
				return
			wave += 1
			hp = HEALTH[wave]
			attack = 3.8-0.3*wave
			drone.show()
			w.tag.show()
		else:
			if beam_time==0:
				drone.hide()
				w.tag.hide()
			_position(w)
			_display(w)
			return
	var lane: float = 337.5 if wave==2 and hp<=2 else TARGETS[wave]
	target_x = move_toward(target_x,lane,dt*7.5)
	locked = target_x==lane and absf(target_x-car.position.x)<=2.15 and -car.linear_velocity.z>=50.0/3.6 and car.basis.z.z>=0.8
	attack -= dt
	if not warning and attack<=WARNING:
		warning = true
		strike_x = car.position.x
		sounds[1].play()
	if attack<=0:
		warning = false
		attack = 3.6-0.3*wave
		if absf(car.position.x-strike_x)<=RADIUS:
			shield -= 1
			sounds[2].play()
			w._flash("Shield hit   /   Change lane on warning")
			if shield==0:
				w._finish(false,"Shield depleted. Dodge the striped lane.")
				return
		else:
			dodges += 1
			w._flash("Evaded   /   +25")
	if locked and trigger and cooldown==0 and ammo>0:
		ammo -= 1
		hp -= 1
		w.points += 100
		cooldown = 0.52
		recharge = 1.65 if ammo==0 else 1.15
		beam_time = 0.14
		sounds[0].play()
		if hp==0:
			intermission = 0.9
			warning = false
			locked = false
	_position(w)
	_display(w)
