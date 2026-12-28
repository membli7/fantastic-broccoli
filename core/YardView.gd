extends Node3D

var tracked_car: RigidBody3D
var look_scale := Vector2.ONE
var boost_zoom := true
var manual_orbit := 0.0
var air_view := false

@onready var arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D
@onready var base_fov := camera.fov
@onready var target: Marker3D = $"../World/Player/FollowTarget"


func _ready() -> void:
	global_position = target.global_position


func _physics_process(delta: float) -> void:
	var dynamic_view: bool = tracked_car != null and tracked_car.get("reduced_effects")!=true
	var boost: bool = dynamic_view and tracked_car.get("boosting")==true
	var widen := air_view and dynamic_view and manual_orbit<=0
	var target_fov := base_fov+(8.0 if boost and boost_zoom else 0.0)+(10.0 if widen else 0.0)
	camera.fov = lerpf(camera.fov,target_fov,1-exp(-6*delta))
	camera.rotation.x = lerpf(camera.rotation.x,deg_to_rad(6) if widen else 0.0,1-exp(-4*delta))
	var anchor := target.global_position
	if tracked_car and absf(anchor.y-global_position.y)<0.6:
		anchor.y = lerpf(global_position.y,anchor.y,1-exp(-16*delta))
	global_position = anchor
	manual_orbit = maxf(0, manual_orbit-delta)
	if tracked_car and manual_orbit <= 0 and tracked_car.linear_velocity.length() > 1:
		var heading := tracked_car.global_rotation.y
		var motion := tracked_car.linear_velocity
		# Keep the road in view as the tail steps out. Preserve reverse and mouse look.
		var forward := motion.dot(-tracked_car.global_basis.z)
		var slip := angle_difference(heading,atan2(-motion.x,-motion.z))
		heading += clampf(slip,-0.48,0.48)*0.78*smoothstep(5,14,forward)
		rotation.y = lerp_angle(rotation.y,heading,1-exp(-6*delta))


func follow(next: Marker3D, vehicle: RigidBody3D = null) -> void:
	target = next
	tracked_car = vehicle
	manual_orbit = 0
	arm.clear_excluded_objects()
	if vehicle:
		arm.add_excluded_object(vehicle.get_rid())
		rotation.y = vehicle.global_rotation.y
	global_position = target.global_position


func orbit(delta_pixels: Vector2) -> void:
	delta_pixels *= look_scale
	manual_orbit = 1.5
	rotation.y -= delta_pixels.x * 0.003
	arm.rotation.x = clampf(arm.rotation.x - delta_pixels.y * 0.003, -1.2, 0.55)


func toggle_distance() -> void:
	arm.spring_length = 3.0 if arm.spring_length > 4 else 5.0


func _process(_delta: float) -> void:
	# When backed against a wall the arm can collapse inside the capsule.
	$"../World/Player/Runner".visible = arm.get_hit_length() > 0.65
