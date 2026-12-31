extends Node

# Race feedback uses independent, non-spatial tones. The engine, tyres and wind
# share short stereo reflections when under a highway roof.
const RATE := 11025
enum Cue { COUNT, GO, SHIFT, BRAKE }
signal sounded(kind: int)
@onready var job = get_parent()
var tones: Array[AudioStreamWAV] = []
var chime: AudioStreamPlayer
var wind: AudioStreamPlayer
var effect: AudioEffectDelay
var vehicle_bus := -1
var cover := 0.0
var last_light := -1
var last_gear := -1

func _ready() -> void:
	set_physics_process(false)
	if DisplayServer.get_name()!="headless":
		setup()

func setup() -> void:
	if wind:
		return
	vehicle_bus = AudioServer.get_bus_index("Vehicle")
	effect = AudioServer.get_bus_effect(vehicle_bus,0)
	for kind in Cue.size():
		tones.append(tone(kind))
	chime = AudioStreamPlayer.new()
	chime.bus = &"Race cues"
	chime.volume_db = -11
	add_child(chime)
	wind = AudioStreamPlayer.new()
	wind.bus = &"Vehicle"
	wind.stream = _rush()
	wind.volume_db = -70
	add_child(wind)
	set_physics_process(true)

static func _wave(samples: PackedByteArray,loop: bool) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.mix_rate = RATE
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.data = samples
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = samples.size()/2
	return stream

static func tone(kind: int) -> AudioStreamWAV:
	var data := PackedByteArray()
	var frames: int = [1210,2760,1810,3308][kind]
	var hz: float = [510,1020,760,710][kind]
	data.resize(frames*2)
	for i in frames:
		var t := float(i)/RATE
		var u := float(i)/frames
		var sweep := 0.24 if kind==Cue.SHIFT else (-0.31 if kind==Cue.BRAKE else 0.0)
		var phase := TAU*t*hz*(1+sweep*u)
		var env := minf(u*28,1.0)*pow(1-u,1.25)
		data.encode_s16(2*i,roundi(19000*env*(sin(phase)+0.17*sin(phase*2))))
	return _wave(data,false)

# Two short, identical pulses. Independent of shift and countdown cues.
static func radar_beep() -> AudioStreamWAV:
	var samples := PackedByteArray()
	samples.resize(2*2400)
	for i in 900:
		var phase := TAU*i*880.0/RATE
		var envelope := minf(1.0,i/70.0)*minf(1.0,(899-i)/200.0)
		var value := roundi(17500*envelope*sin(phase))
		samples.encode_s16(i*2,value)
		samples.encode_s16((i+1500)*2,value)
	return _wave(samples,false)

static func _rush() -> AudioStreamWAV:
	# Seeded filtered noise with a mild gust envelope. Generate once, then vary
	# gain and pitch with road speed instead of generating samples every frame.
	var rng := RandomNumberGenerator.new()
	rng.seed = 40812
	var data := PackedByteArray()
	var frames := RATE*2
	data.resize(frames*2)
	var fast := 0.0
	var slow := 0.0
	for i in frames:
		var noise := rng.randf_range(-1,1)
		fast = lerpf(fast,noise,0.34)
		slow = lerpf(slow,fast,0.045)
		var pressure := (0.58*fast+1.7*slow+0.06*noise)*(0.92+0.08*sin(TAU*i/frames))
		var edge := minf(1,minf(i,frames-1-i)/75.0)
		data.encode_s16(i*2,roundi(29000*tanh(pressure)*edge))
	return _wave(data,true)

func _play(kind: int) -> void:
	chime.stream = tones[kind]
	chime.play()
	sounded.emit(kind)

func brake_now() -> void:
	if chime:
		_play(Cue.BRAKE)

func _race() -> void:
	var w = job.jobs
	var light := -1
	if w.index>=0 and not w.result:
		# A LAN grid displays three seconds while waiting for the other drivers.
		if not w.launch or not w.launch.grid or w.launch.lane:
			light = ceili(w.countdown)
	elif job.story.stage==2:
		light = ceili(job.story.countdown)
	if light>0 and light!=last_light:
		_play(Cue.COUNT)
	elif light==0 and last_light>0:
		_play(Cue.GO)
	last_light = light

func _physics_process(dt: float) -> void:
	if not job.initialized:
		return
	var car = job.car
	var driving: bool = job.transfer.seated and not car.freeze
	var speed: float = car.linear_velocity.slide(Vector3.UP).length() if driving else 0.0
	_race()
	var box = car.gearbox
	var forward: float = car.forward_speed()
	if not driving or not box.manual or forward<box.ratio_speed()*0.78:
		last_gear = -1
	elif car._pedal>0 and last_gear!=box.gear and box.cue(forward)=="UP":
		last_gear = box.gear
		_play(Cue.SHIFT)
	var point: Vector3 = car.position if job.transfer.seated else job.player.position
	var roof: bool = job.district.highway.covered(-point.z)
	var next := move_toward(cover,1.0 if roof else 0.0,dt*4.0)
	if next!=cover:
		if (cover>0)!=(next>0):
			AudioServer.set_bus_effect_enabled(vehicle_bus,0,next>0)
		cover = next
		effect.tap1_level_db = linear_to_db(maxf(0.001,cover*0.29))
		effect.tap2_level_db = linear_to_db(maxf(0.001,cover*0.17))
		if job.story.night.hiss:
			job.story.night.hiss.volume_db = -25-18*cover
	var strength := smoothstep(7,70,speed)
	wind.pitch_scale = 0.76+strength*0.55
	wind.volume_linear = move_toward(wind.volume_linear,strength*0.23*(1-0.65*cover)*(1.0-car.drag_cut),dt*0.9)
	if wind.volume_linear>0.001:
		if not wind.playing:
			wind.play()
	elif wind.playing:
		wind.stop()

func _exit_tree() -> void:
	if effect:
		AudioServer.set_bus_effect_enabled(vehicle_bus,0,false)
