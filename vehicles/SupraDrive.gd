extends RefCounted

# Approximate full-throttle upshift points in m/s. Audio uses the same gears.
const REDLINE_SPEED := [16.0,27.5,39.0,51.0,64.5,82.0]
const GOVERNOR := 160.0*0.44704
const REDLINE_RPM := 6800.0
var manual := false
var top_gear_speed := 82.0
var feedback := ""
var feedback_time := 0.0
var gear := 0
var shift_time := 0.0

func ratio_speed() -> float:
	# Leave headroom for a tuned top gear with nitro.
	return top_gear_speed if manual and gear==5 else REDLINE_SPEED[gear]

func revs(speed: float, load: float, sliding: bool) -> float:
	var rpm := maxf(900+1100*load,REDLINE_RPM*speed/ratio_speed())
	if sliding:
		rpm = maxf(rpm,5150+load*1200)
	return minf(7350,rpm)

func change_mode(enabled: bool, speed: float) -> void:
	if manual==enabled:
		return
	manual = enabled
	feedback_time = 0
	shift_time = 0
	# A rolling switch must not leave the driver lugging sixth or over-revving first.
	gear = 0
	while gear<5 and speed>REDLINE_SPEED[gear]*0.96:
		gear += 1

func shift(direction: int, speed: float) -> void:
	if not manual or shift_time>0 or speed<0 or abs(direction)!=1:
		return
	var next := gear+direction
	if next<0 or next>5:
		return
	if direction<0 and speed>REDLINE_SPEED[next]:
		feedback = "BRAKE FIRST"
	elif direction>0 and speed<REDLINE_SPEED[next]*0.24:
		feedback = "TOO EARLY"
	else:
		gear = next
		shift_time = 0.16 if direction>0 else 0.1
		feedback_time = 0
		return
	feedback_time = 0.75

func cue(speed: float) -> String:
	if speed<0:
		return ""
	if feedback_time>0:
		return feedback
	if shift_time>0:
		return "SHIFTING"
	if gear<5 and speed>=ratio_speed()*0.91:
		return "UP"
	if gear>0 and speed<ratio_speed()*0.38:
		return "DOWN"
	return ""

func engine_braking(speed: float) -> float:
	if not manual or shift_time>0:
		return 0.0
	return 2.1*smoothstep(0.18,1.0,speed/ratio_speed())

func advance(speed: float, dt: float) -> void:
	feedback_time = maxf(0,feedback_time-dt)
	shift_time = maxf(0,shift_time-dt)
	if speed<1:
		gear = 0
		shift_time = 0
	elif not manual and shift_time<=0:
		if speed>REDLINE_SPEED[gear] and gear<5:
			gear += 1
			shift_time = 0.16
		elif gear>0 and speed<REDLINE_SPEED[gear-1]*0.74:
			gear -= 1
			shift_time = 0.1

func acceleration(speed: float, throttle: float, spec: Resource, boost: bool) -> float:
	# Wheel power per kg divided by speed, capped by traction at launch.
	var power: float = spec.acceleration*19.1*(1.52 if boost else 1.0)
	power *= 1.0+0.045*smoothstep(45,60,speed)
	var drive := minf(spec.acceleration*(1.18 if boost else 1.0),power/maxf(speed,1))
	var limit: float = spec.speed_limit+(5.0 if boost else 0.0)
	if manual:
		# A tall gear at low revs pulls weakly. Roll off drive near the limiter.
		if gear>0:
			drive *= lerpf(0.26,1.0,smoothstep(0.16,0.56,speed/ratio_speed()))
		limit = minf(limit,ratio_speed())
	var governor := clampf((limit-speed)*10.0,0,1)
	return throttle*drive*governor*(0.08 if shift_time>0 else 1.0)
