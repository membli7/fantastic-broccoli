extends Node3D

@onready var arm: SpringArm3D = $SpringArm3D
@onready var target: Marker3D = $"../World/Player/FollowTarget"


func _ready() -> void:
	global_position = target.global_position


func _physics_process(_delta: float) -> void:
	global_position = target.global_position


func follow(next: Marker3D, vehicle: RigidBody3D = null) -> void:
	target = next
	arm.clear_excluded_objects()
	if vehicle:
		arm.add_excluded_object(vehicle.get_rid())
		rotation.y = vehicle.global_rotation.y
	global_position = target.global_position


func orbit(delta_pixels: Vector2) -> void:
	rotation.y -= delta_pixels.x * 0.003
	arm.rotation.x = clampf(arm.rotation.x - delta_pixels.y * 0.003, -1.2, 0.55)


func toggle_distance() -> void:
	arm.spring_length = 3.0 if arm.spring_length > 4 else 5.0


func _process(_delta: float) -> void:
	# When backed against a wall the arm can collapse inside the capsule.
	$"../World/Player/Runner".visible = arm.get_hit_length() > 0.65
