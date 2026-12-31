extends RigidBody3D

const Spec = preload("res://vehicles/VehicleSpec.gd")
const SupraDrive = preload("res://vehicles/SupraDrive.gd")
@export var supra := false
var gearbox: SupraDrive
@export var spec: Spec
@onready var rays: Array[RayCast3D] = [$FrontRight, $FrontLeft, $RearRight, $RearLeft]
var contacts := 0
var steering := 0.0
var _turn := 0.0
var _pedal := 0.0
var _brake := true
var _hold_stop := false
var _reverse_wait := 0.0
var damage := 0
var impact_total := 0
var puncture := 0.0
var flat_mask := 0
const FLAT_TIME := 6.0

func hit_tyres(mask: int) -> void:
	flat_mask |= mask
	puncture = 3.0 if workshop.kits[model]==2 else FLAT_TIME

func restore_tyres() -> void:
	puncture = 0
	flat_mask = 0

func tyre_warning() -> String:
	var names := PackedStringArray()
	for i in rays.size():
		if flat_mask & (1<<i):
			names.append(["FR","FL","RR","RL"][i])
	var location := "ALL" if flat_mask==15 else " ".join(names)
	return "FLAT %s   %.1f s" % [location,puncture]
var upgrades := 0
var wet := false
var prior := Vector3.ZERO
var cooldown := 0.0
var race_rival := false
var ai_controlled := false
const BOOST_SECONDS := 3.0
const REFILL_SECONDS := 12.0
var nitro := 1.0
var reduced_effects := false
var boosting := false
var _boost_requested := false
var _refill_delay := 0.0
var nitro_depleted := false
var drifting := false
var drag_cut := 0.0
var _slide := 0.0
const MODELS := ["Supra","Jua RS","Kifaru ST","Violet GT"]
const LIMITS := [SupraDrive.GOVERNOR,59.0,54.0,78.0]
var model := 0
var shells := {}
const Workshop = preload("res://vehicles/Workshop.gd")
var workshop := Workshop.new()
var handling: Dictionary:
	get:
		return Workshop.HANDLING[0 if ai_controlled else workshop.handling[model]]

func apply_build() -> void:
	var build: Array = workshop.builds[model]
	$Bodywork.style(build,model,workshop.liveries[model])
	for ray in rays:
		$Bodywork.make_wheel(ray,spec.wheel_radius,build[1])
	configure(damage,upgrades)

func auction_body(id: int):
	if id==0:
		return preload("res://vehicles/Supra.gd").new()
	if id==1:
		var hatch = preload("res://vehicles/Bodywork.gd").new()
		hatch.paint = Color("ffd43a")
		return hatch
	var club = preload("res://vehicles/ClubCar.gd").new()
	club.pickup = id==2
	return club

func select_model(id: int) -> void:
	if model==id:
		return
	shells[model] = $Bodywork
	$Bodywork.hide()
	$Bodywork.name = "Stored"+str(model)
	model = id
	if not shells.has(id):
		var shell = auction_body(id)
		shell.name = "Bodywork"
		add_child(shell)
		shells[id] = shell
	else:
		shells[id].name = "Bodywork"
		shells[id].show()
	apply_build()


func _ready() -> void:
	spec = spec.duplicate()
	wet = has_node("../District/Midnight") or has_node("../Midnight")
	if supra:
		gearbox = SupraDrive.new()
		# Keep the static ride height and damping ratio at the coupe's mass.
		var ratio := 1579.0/spec.mass_kg
		spec.spring_rate *= ratio
		spec.damping *= ratio
		spec.mass_kg = 1579
		linear_damp = 0
	if wet or supra:
		max_contacts_reported = 8
		configure(0,0)
	mass = spec.mass_kg
	var spawn := get_node_or_null("../District/CarSpawn") as Marker3D
	if spawn:
		global_transform = spawn.global_transform.translated(Vector3.UP * 0.64)
	for ray in rays:
		ray.target_position = Vector3.DOWN * spec.unloaded_length
		$Bodywork.make_wheel(ray, spec.wheel_radius)


func tuned_limit(stage: int, id: int = model) -> float:
	return (LIMITS[id]+Workshop.EXTRA_SPEED[stage]+(4.0 if upgrades & 1 else 0.0))*(1.0-damage*0.002)

func take_impact(wear: int) -> void:
	if workshop.kits[model]==3:
		wear = roundi(wear*0.7)
	if not ai_controlled:
		impact_total += wear
		configure(damage+wear,upgrades)
		return
	# AI pace, training and highway handling are assigned after the factory tune.
	# Apply only the incremental power loss so impacts cannot erase those settings.
	var previous := damage
	damage = clampi(damage+wear,0,100)
	spec.acceleration *= (1.0-damage*0.002)/(1.0-previous*0.002)
	$Bodywork.condition(damage,(upgrades & 8)!=0)

func configure(wear: int, parts: int) -> void:
	damage = clampi(wear,0,100)
	upgrades = parts
	# Scripted racers have their own pace and braking points.
	var power := 7.6 if parts & 1 else 6.6
	var top := 29.0 if parts & 1 else 26.0
	if race_rival:
		power = 6.1 if parts & 1 else 5.0
		top = 18.0
	else:
		linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	spec.acceleration = power*(1.0-damage*0.002)
	spec.braking = 10.5 if parts & 2 else 9.0
	spec.grip = (1.12 if parts & 4 else 1.00) if wet else 1.15
	spec.speed_limit = top-damage*0.035
	if supra:
		var stage: int = workshop.builds[model][3]
		spec.speed_limit = tuned_limit(stage)
		if gearbox:
			gearbox.top_gear_speed = maxf(82,spec.speed_limit+5)
		spec.acceleration *= [1.0,1.09,0.91,1.24][model]*Workshop.POWER[stage]
		spec.braking = (10.8 if parts & 2 else 9.95)*[1.0,1.08,0.94,1.06][model]
		spec.grip = (1.12 if parts & 4 else 1.025) if wet else 1.15
		spec.grip *= [1.0,1.06,1.12,1.02][model]
	$Bodywork.condition(damage,(parts & 8)!=0)

func drive(turn: float, pedal: float, handbrake: bool, boost := false, hold_stop := false) -> void:
	_hold_stop = hold_stop
	_boost_requested = boost and pedal>0 and not handbrake
	_turn = clampf(turn, -1, 1)
	_pedal = clampf(pedal, -1, 1)
	_brake = handbrake
	if not handbrake:
		sleeping = false


func park() -> void:
	drag_cut = 0.0
	drive(0, 0, true)
	boosting = false
	drifting = false
	_slide = 0
	_reverse_wait = 0.0


func forward_speed() -> float:
	return linear_velocity.dot(-global_basis.z)

# Straight-line estimate for the radar and route prompts. Ignore drag and
# use the full grip loss of each punctured tyre as a conservative estimate.
func braking_capacity() -> float:
	var flats := 0
	for wheel in 4:
		if flat_mask & (1<<wheel):
			flats += 1
	var grip := spec.grip*9.8*(1.0-0.46*flats/4.0)
	return minf(spec.braking,grip)

func steering_lock(speed: float) -> float:
	return deg_to_rad(spec.max_steer) / (1.0 + absf(speed) * 0.065)

func steering_range(speed: float) -> float:
	# Use the bicycle model for a predictable lateral acceleration at full input.
	# The mechanical lock still limits parking and low-speed manoeuvres.
	var wheelbase := absf(rays[0].position.z-rays[2].position.z)
	var road_angle := atan(wheelbase*9.0/maxf(1.0,speed*speed))
	return minf(1,road_angle/steering_lock(speed))


func _physics_process(delta: float) -> void:
	if freeze:
		boosting = false
		drifting = false
		_slide = 0
		return
	if wet:
		cooldown = maxf(0,cooldown-delta)
		var hit := prior.distance_to(linear_velocity)
		if cooldown==0 and hit>3.0 and get_contact_count()>0 and prior.length()>1.5:
			take_impact(roundi((hit-2)*2.5))
			cooldown = 0.8
		prior = linear_velocity
	var speed := forward_speed()
	if puncture>0:
		puncture = maxf(0,puncture-delta)
		if puncture==0:
			restore_tyres()
	if gearbox:
		gearbox.advance(absf(speed),delta)
		# Aerodynamic drag grows with velocity squared, including while coasting.
		var air := linear_velocity.slide(Vector3.UP)
		apply_central_force(-air*air.length()*0.00027*mass*(1.0-drag_cut))
	var entry_speed := 6.0 if drifting else 10.0
	drifting = _brake and absf(_turn)>0.35 and _pedal>=0 and speed>=entry_speed and contacts>=3
	_slide = move_toward(_slide,1.0 if drifting else 0.0,delta*(6 if drifting else 3))
	boosting = _boost_requested and not nitro_depleted and speed>=0 and contacts>=2
	if boosting:
		nitro = maxf(0,nitro-delta/BOOST_SECONDS)
		_refill_delay = 1.0
		nitro_depleted = nitro<=0
	elif _refill_delay>0:
		_refill_delay -= delta
	else:
		nitro = minf(1,nitro+delta/(9.0 if workshop.kits[model]==1 else REFILL_SECONDS))
		if nitro>=0.25:
			nitro_depleted = false
	var limit := steering_lock(speed)
	steering = move_toward(steering, -_turn * limit, spec.steer_rate * delta)
	# Brake to rest first. Holding S at rest for a short interval selects reverse.
	if _hold_stop or _pedal >= 0 or _brake or speed > 0.08:
		_reverse_wait = 0.0
	else:
		_reverse_wait = spec.reverse_delay if speed < -0.08 else _reverse_wait + delta
	var stopping := (_brake and not drifting) or (_pedal < 0 and _reverse_wait < spec.reverse_delay) or (_pedal > 0 and speed < -0.08)
	$Bodywork.brake_lights.visible = stopping and (not _brake or absf(speed)>0.1)
	contacts = 0
	for i in rays.size():
		_wheel(rays[i], steering if i < 2 else 0.0, stopping, delta, i)
	if _slide>0 and contacts>=3 and speed>4:
		_drift_assist(speed,delta)


func _drift_assist(speed: float, delta: float) -> void:
	# Bend the velocity around the corner without adding forward energy.
	var flat := linear_velocity.slide(global_basis.y)
	var slip := atan2(flat.dot(global_basis.x),speed)
	var turn := _turn if drifting else 0.0
	var lateral := flat.normalized().cross(global_basis.y)
	var assist := minf(20,speed*0.65)
	apply_central_force(lateral*turn*mass*_slide*assist)
	# Follow the bend with a controlled tail slide, then straighten on release.
	var yaw := -turn*minf(1.35,(assist+7.0)/speed) + (-turn*float(handling.slip)-slip)*4.0
	# Keep enough countersteer as the rear tyres regain grip to catch a short slide.
	if not drifting:
		yaw = clampf(-slip*7.0,-1.6,1.6)
	var rate := 10*_slide if drifting else 16.0
	angular_velocity.y = move_toward(angular_velocity.y,yaw,delta*rate)


func _wheel(ray: RayCast3D, angle: float, stopping: bool, delta: float, index: int) -> void:
	var rear := index>=2
	ray.force_raycast_update()
	var length := spec.unloaded_length
	var offset := ray.global_position - global_position
	var velocity := linear_velocity + angular_velocity.cross(offset - global_basis * center_of_mass)
	var heading := -global_basis.z.rotated(global_basis.y, angle)
	var flat := 0.0
	if flat_mask & (1<<index):
		flat = smoothstep(0,0.45,FLAT_TIME-puncture)*smoothstep(0,1.2,puncture)
	if ray.is_colliding() and ray.get_collision_normal().dot(global_basis.y) > 0.55:
		contacts += 1
		length = ray.global_position.distance_to(ray.get_collision_point())
		var normal := ray.get_collision_normal()
		var load := maxf(0, (spec.unloaded_length - length) * spec.spring_rate - velocity.dot(normal) * spec.damping)
		var forward := heading.slide(normal).normalized()
		var right := forward.cross(normal)
		var speed := velocity.dot(forward)
		var accel := -speed * 0.35
		if gearbox:
			accel = -clampf(speed*0.35,-0.92,0.92)-gearbox.engine_braking(speed)
		if drifting:
			accel = _pedal*2.0-0.6
		elif stopping:
			# Scale service braking with trigger pressure. Preserve full parking,
			# handbrake, direction-change and AI stopping force.
			var pressure := -_pedal if _pedal<0 and not _brake and not ai_controlled else 1.0
			var limit := spec.braking * pressure
			accel = clampf(-speed * 20.0, -limit, limit)
			if gearbox and absf(speed)>1:
				# Bias braking to the loaded axle as the car pitches forward.
				accel *= clampf(load/(mass*0.25*9.8),0.5,1.5)
		elif _pedal>0 and gearbox:
			accel = gearbox.acceleration(speed,_pedal,spec,boosting)-clampf(speed,0,0.14)
		elif _pedal > 0:
			var power := spec.acceleration + (9.0 if boosting else 0.0)
			var top := spec.speed_limit + (14.0 if boosting else 0.0)
			accel = _pedal * power * maxf(0, 1 - speed / top)
		elif _pedal < 0:
			accel = _pedal * spec.reverse_acceleration * maxf(0, 1 + speed / spec.reverse_limit)
		# Drag at the affected contact patch also pulls the car to that side.
		if flat>0:
			accel -= clampf(speed*0.085,-5,5)*flat
		var traction := forward * accel - right * velocity.dot(right) * spec.lateral_response*(1-0.5*flat)
		if stopping:
			traction -= get_gravity().slide(normal)
		# Limit combined cornering and drive force by the load on this tire.
		var grip := spec.grip*(1.0-0.42*_slide if rear and not stopping else 1.0)
		grip *= 1-0.46*flat
		var tire := (traction * mass * 0.25).limit_length(load * grip)
		apply_force(normal * load + tire, offset)
	var hub := ray.get_node("Hub") as Node3D
	hub.position.y = spec.wheel_radius*(1-0.16*flat) - length
	if supra:
		hub.scale.y = 1-0.16*flat
	hub.rotation.y = angle
	hub.get_node("Wheel").rotation.x -= velocity.dot(heading) * delta / spec.wheel_radius
