extends RigidBody3D

const Spec = preload("res://vehicles/VehicleSpec.gd")
@export var spec: Spec
@onready var rays: Array[RayCast3D] = [$FrontRight, $FrontLeft, $RearRight, $RearLeft]
var contacts := 0
var steering := 0.0
var _turn := 0.0
var _pedal := 0.0
var _brake := true
var _reverse_wait := 0.0


func _ready() -> void:
	mass = spec.mass_kg
	var spawn := get_node_or_null("../District/CarSpawn") as Marker3D
	if spawn:
		global_transform = spawn.global_transform.translated(Vector3.UP * 0.64)
	for ray in rays:
		ray.target_position = Vector3.DOWN * spec.unloaded_length
		$Bodywork.make_wheel(ray, spec.wheel_radius)


func drive(turn: float, pedal: float, handbrake: bool) -> void:
	_turn = clampf(turn, -1, 1)
	_pedal = clampf(pedal, -1, 1)
	_brake = handbrake
	if not handbrake:
		sleeping = false


func park() -> void:
	drive(0, 0, true)
	_reverse_wait = 0.0


func forward_speed() -> float:
	return linear_velocity.dot(-global_basis.z)


func _physics_process(delta: float) -> void:
	if freeze:
		return
	var speed := forward_speed()
	var limit := deg_to_rad(spec.max_steer) / (1.0 + absf(speed) * 0.065)
	steering = move_toward(steering, -_turn * limit, spec.steer_rate * delta)
	# Brake to rest first. Holding S at rest for a short interval selects reverse.
	if _pedal >= 0 or _brake or speed > 0.08:
		_reverse_wait = 0.0
	else:
		_reverse_wait = spec.reverse_delay if speed < -0.08 else _reverse_wait + delta
	var stopping := _brake or (_pedal < 0 and _reverse_wait < spec.reverse_delay) or (_pedal > 0 and speed < -0.08)
	contacts = 0
	for i in rays.size():
		_wheel(rays[i], steering if i < 2 else 0.0, stopping, delta)


func _wheel(ray: RayCast3D, angle: float, stopping: bool, delta: float) -> void:
	ray.force_raycast_update()
	var length := spec.unloaded_length
	var offset := ray.global_position - global_position
	var velocity := linear_velocity + angular_velocity.cross(offset - global_basis * center_of_mass)
	var heading := -global_basis.z.rotated(global_basis.y, angle)
	if ray.is_colliding() and ray.get_collision_normal().dot(global_basis.y) > 0.55:
		contacts += 1
		length = ray.global_position.distance_to(ray.get_collision_point())
		var normal := ray.get_collision_normal()
		var load := maxf(0, (spec.unloaded_length - length) * spec.spring_rate - velocity.dot(normal) * spec.damping)
		var forward := heading.slide(normal).normalized()
		var right := forward.cross(normal)
		var speed := velocity.dot(forward)
		var accel := -speed * 0.35
		if stopping:
			accel = clampf(-speed * 20.0, -spec.braking, spec.braking)
		elif _pedal > 0:
			accel = _pedal * spec.acceleration * maxf(0, 1 - speed / spec.speed_limit)
		elif _pedal < 0:
			accel = _pedal * spec.reverse_acceleration * maxf(0, 1 + speed / spec.reverse_limit)
		var traction := forward * accel - right * velocity.dot(right) * spec.lateral_response
		if stopping:
			traction -= get_gravity().slide(normal)
		# Limit combined cornering and drive force by the load on this tire.
		var tire := (traction * mass * 0.25).limit_length(load * spec.grip)
		apply_force(normal * load + tire, offset)
	var hub := ray.get_node("Hub") as Node3D
	hub.position.y = spec.wheel_radius - length
	hub.rotation.y = angle
	hub.get_node("Wheel").rotation.x -= velocity.dot(heading) * delta / spec.wheel_radius
