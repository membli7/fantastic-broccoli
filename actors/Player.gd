extends CharacterBody3D

const Look = preload("res://actors/DriverLook.gd")

const WALK := 4.0
const SPRINT := 7.0
const GRAVITY := 19.6
const JUMP := 6.1

@onready var runner: Look = $Runner
var stride := 0.0
var movement := Vector2.ZERO
var sprint := false
var jump := false


func _ready() -> void:
	var spawn := get_node_or_null("../District/PlayerSpawn") as Marker3D
	if spawn:
		global_position = spawn.global_position
	runner.dress(Look.read_style())


func take_input(direction: Vector2, running: bool, pressed: bool) -> void:
	movement = direction
	sprint = running
	jump = pressed


func _physics_process(delta: float) -> void:
	var forward := -get_viewport().get_camera_3d().global_basis.z
	forward.y = 0
	forward = forward.normalized()
	var direction := forward.cross(Vector3.UP) * movement.x - forward * movement.y
	var target := direction * (SPRINT if sprint else WALK)
	var horizontal := Vector3(velocity.x, 0, velocity.z).move_toward(target, 32 * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if is_on_floor() and jump:
		velocity.y = JUMP
	else:
		velocity.y -= GRAVITY * delta
	movement = Vector2.ZERO
	jump = false
	var before := global_position
	move_and_slide()
	var travel := global_position - before
	travel.y = 0
	if direction.length_squared() > 0.001:
		runner.rotation.y = lerp_angle(runner.rotation.y, atan2(-direction.x, -direction.z), minf(1, 18*delta))
	stride += travel.length() * 2.7
	var swing := sin(stride) * minf(0.82, travel.length() / delta * 0.13) if is_on_floor() else 0.38
	runner.pose(swing)
	runner.position.y = absf(swing) * 0.055
