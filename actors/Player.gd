extends CharacterBody3D

const Visual = preload("res://core/RigidVisual.gd")

const WALK := 4.0
const SPRINT := 7.0
const GRAVITY := 19.6
const JUMP := 6.1
const NAVY := Color("152338")
const AMBER := Color("ff9222")
const SKIN := Color("784129")
const WHITE := Color("fff2d4")

@onready var runner: Node3D = $Runner
var legs: Array[Node3D] = []
var arms: Array[Node3D] = []
var stride := 0.0
var movement := Vector2.ZERO
var sprint := false
var jump := false


func _ready() -> void:
	var spawn := get_node_or_null("../District/PlayerSpawn") as Marker3D
	if spawn:
		global_position = spawn.global_position
	_build_runner()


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
	for i in 2:
		legs[i].rotation.x = swing if i == 0 else -swing
		arms[i].rotation.x = -legs[i].rotation.x * 0.85
	runner.position.y = absf(swing) * 0.055


func _part(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> void:
	var part := MeshInstance3D.new()
	part.mesh = preload("res://core/Coachwork.gd").rounded(size,0.085)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	part.material_override = material
	parent.add_child(part)
	part.position = pos


func _build_runner() -> void:
	_part(runner, Vector3(0, 1.15, 0), Vector3(0.46, 0.56, 0.3), AMBER)
	_part(runner, Vector3(0, 1.35, 0), Vector3(0.47, 0.09, 0.31), WHITE)
	_part(runner, Vector3(0, 0.88, 0), Vector3(0.45, 0.17, 0.3), NAVY)
	_part(runner, Vector3(0, 1.56, 0), Vector3(0.30, 0.32, 0.29), SKIN)
	_part(runner, Vector3(0, 1.72, 0), Vector3(0.33, 0.14, 0.33), NAVY)
	_part(runner, Vector3(0, 1.67, -0.19), Vector3(0.32, 0.035, 0.16), AMBER)
	for side in [-1, 1]:
		var leg := Node3D.new()
		runner.add_child(leg)
		legs.append(leg)
		leg.position = Vector3(side*0.12, 0.84, 0)
		_part(leg, Vector3(0,-0.2,0), Vector3(0.2,0.41,0.26), NAVY)
		_part(leg, Vector3(0,-0.55,0), Vector3(0.15,0.35,0.16), SKIN)
		_part(leg, Vector3(0,-0.765,-0.05), Vector3(0.19,0.15,0.32), WHITE)
		var arm := Node3D.new()
		runner.add_child(arm)
		arms.append(arm)
		arm.position = Vector3(side*0.282,1.35,0)
		_part(arm, Vector3(0,-0.09,0), Vector3(0.17,0.32,0.215), AMBER)
		_part(arm, Vector3(0,-0.4,0), Vector3(0.13,0.35,0.15), SKIN)
		Visual.combine(leg)
		Visual.combine(arm)
	Visual.combine(runner)
