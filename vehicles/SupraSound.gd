extends Node3D

# Original synthetic straight-six. 2400 rpm = 40 revolutions and 120 firings/s.
const RATE := 22050
const REDLINE_SPEED := [10.0,16.0,22.0,27.0,33.0,41.0]
var gear := 0
var pressure := 0.0
var rpm := 900.0
var shift_time := 0.0
var motor: AudioStreamPlayer3D
var turbine: AudioStreamPlayer3D
var valve: AudioStreamPlayer3D
var loaded := false

func _ready() -> void:
	motor = _voice(0)
	turbine = _voice(1)
	valve = _voice(2)
	motor.pitch_scale = rpm/2400.0
	motor.play()
	turbine.play()

func _voice(kind: int) -> AudioStreamPlayer3D:
	var voice := AudioStreamPlayer3D.new()
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	var frames := RATE if kind!=2 else RATE/2
	var data := PackedByteArray()
	data.resize(frames*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2600+kind
	var low := 0.0
	for i in frames:
		var t := float(i)/RATE
		var phase := TAU*t
		var noise := rng.randf_range(-1,1)
		low = lerpf(low,noise,0.34)
		var sample := 0.0
		if kind==0:
			var fire := phase*120+0.036*sin(phase*20)
			var pulse := sin(fire)+0.56*sin(2*fire+0.2)+0.32*sin(3*fire)+0.17*sin(5*fire)
			pulse += 0.32*sin(phase*60)+0.17*sin(phase*40)+0.13*sin(phase*180)
			sample = 0.78*tanh(pulse+0.32*low*(1+sin(fire)))
		elif kind==1:
			sample = 0.22*sin(phase*1270+2*sin(phase*7))+0.08*sin(phase*2540)+0.45*(noise-low)
		else:
			var flutter := 0.73+0.27*cos(TAU*(21*t-13*t*t))
			sample = ((noise-low)*0.86+0.19*sin(TAU*(1850*t-960*t*t)))*flutter*exp(-7*t)
		data.encode_s16(2*i,int(clampf(sample,-1,1)*31000*minf(1,minf(i,frames-1-i)/44.0)))
	stream.data = data
	if kind!=2:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = frames
	voice.stream = stream
	voice.unit_size = 7
	voice.max_distance = 55
	voice.volume_db = -60
	add_child(voice)
	return voice

func update(dt: float, speed: float, throttle: float, boost: bool, sliding: bool) -> void:
	shift_time = maxf(0,shift_time-dt)
	if shift_time<=0:
		if speed>REDLINE_SPEED[gear] and gear<5:
			gear += 1
			shift_time = 0.17
		elif gear>0 and speed<REDLINE_SPEED[gear-1]*0.79:
			gear -= 1
			shift_time = 0.10
	var load := maxf(0,throttle) if shift_time<=0 else 0.0
	var target: float = 900+5800*speed/REDLINE_SPEED[gear]+load*500
	if sliding:
		target = maxf(target,5150+load*1200)
	rpm = lerpf(rpm,minf(7350,target),1-exp(-dt*13))
	motor.pitch_scale = rpm/2400.0
	motor.volume_db = lerpf(motor.volume_db,-20+8*load+3*rpm/7350,1-exp(-dt*15))
	if loaded and load<0.1 and pressure>0.42:
		valve.volume_db = -13+pressure*4
		valve.pitch_scale = 0.85+pressure*0.22
		valve.play()
	loaded = load>0.1
	var spool := 1.0 if boost else load*smoothstep(1900,5800,rpm)
	pressure = lerpf(pressure,spool,1-exp(-dt*(4 if loaded else 10)))
	turbine.pitch_scale = 0.56+pressure*0.98
	turbine.volume_db = linear_to_db(maxf(0.0001,pressure*0.15))
