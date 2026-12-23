extends Node

# Four synchronised, four-bar loops at 120 BPM. Each job recovers one part.
const PARTS := ["Drums","Bass","Keys","Lead"]
const RATE := 11025
const FRAMES := RATE*8
const ROOT := [110.0,87.307,130.813,97.999]
const NOTES := [0,7,12,15,10,7,3,7,12,10,7,3,5,7,10,7]
var players: Array[AudioStreamPlayer] = []
var enabled := true

func _ready() -> void:
	if DisplayServer.get_name()=="headless":
		return
	var stems := compose()
	for stream in stems:
		var track := AudioStreamPlayer.new()
		track.bus = &"Radio"
		track.stream = stream
		track.volume_db = -80
		add_child(track)
		players.append(track)
	for track in players:
		track.play()

func compose() -> Array[AudioStreamWAV]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 33017
	var streams: Array[AudioStreamWAV] = []
	var buffers: Array[PackedByteArray] = []
	for j in 4:
		var bytes := PackedByteArray()
		bytes.resize(FRAMES*2)
		buffers.append(bytes)
	for i in FRAMES:
		var t := float(i)/RATE
		var beat := fmod(t,0.5)
		var off := fmod(t,0.25)
		var bar := int(t/2)
		var step := int(t*4)
		var noise := rng.randf_range(-1,1)
		var drum := 0.75*sin(TAU*(52*beat+2.8*(1-exp(-45*beat))))*exp(-14*beat)
		drum += noise*exp(-65*off)*(0.21 if step%2 else 0.06)
		if step%4==2:
			drum += noise*0.39*exp(-29*off)
		var root_hz: float = ROOT[bar]
		var bass := sin(TAU*root_hz*beat*0.5)*smoothstep(0,0.08,beat)*(1-smoothstep(0.31,0.5,beat))
		var key_t := fmod(t+0.25,0.5)
		var chord := TAU*root_hz*key_t
		var third := 1.1892 if bar==0 else 1.2599
		var keys := (sin(chord*2)+sin(chord*2*third)+sin(chord*3))*0.26*exp(-8*key_t)
		var phase := TAU*220*pow(2.0,NOTES[step%16]/12.0)*off
		var lead := (sin(phase)+0.2*sin(phase*2))*exp(-13*off)*smoothstep(0,0.005,off)
		if step%8 in [1,4,7]:
			lead = 0
		var gain := 26000*minf(1,minf(i,FRAMES-1-i)/128.0)
		buffers[0].encode_s16(i*2,clampi(roundi(drum*gain),-32768,32767))
		buffers[1].encode_s16(i*2,roundi(bass*gain))
		buffers[2].encode_s16(i*2,roundi(keys*gain))
		buffers[3].encode_s16(i*2,roundi(lead*gain))
	for data in buffers:
		var stream := AudioStreamWAV.new()
		stream.data = data
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate = RATE
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = FRAMES
		streams.append(stream)
	return streams

func mix_tracks(jobs, dt: float) -> void:
	var convoy: bool = jobs.job.police.convoy>0
	for i in players.size():
		# The crew briefly takes over the station, even with tracks still locked.
		var audible: bool = convoy or jobs.best[i]>0 or jobs.index==i or (i==0 and jobs.busy())
		var quiet: bool = jobs.index==3 and jobs.phase==2
		var live: bool = jobs.busy() or (jobs.job.transfer.seated and jobs.job.story.stage==0 and jobs.job.events.active=="")
		var level := -16.0 if i<2 else -19.0
		var volume := level if enabled and live and audible and not quiet else -80.0
		players[i].volume_db = move_toward(players[i].volume_db,volume,dt*145)
