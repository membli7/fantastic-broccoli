extends RefCounted

# Approximate full-throttle upshift points in m/s. Audio uses the same gears.
const REDLINE_SPEED := [16.0,27.5,39.0,51.0,64.5,82.0]
const GOVERNOR := 160.0*0.44704
var gear := 0
var shift_time := 0.0

func advance(speed: float, dt: float) -> void:
	shift_time = maxf(0,shift_time-dt)
	if speed<1:
		gear = 0
		shift_time = 0
	elif shift_time<=0:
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
	var governor := clampf((limit-speed)*10.0,0,1)
	return throttle*drive*governor*(0.08 if shift_time>0 else 1.0)
