extends Node3D

# Temporary orbit around the yard until the character provides a follow target.
@onready var camera: Camera3D = $Camera3D
@onready var overview_size := camera.size
@onready var radius := camera.position.length()


func orbit(delta_pixels: Vector2) -> void:
	var pitch := clampf(camera.rotation.x - delta_pixels.y * 0.003, -1.48, -0.20)
	camera.rotation = Vector3(pitch, camera.rotation.y - delta_pixels.x * 0.003, 0)
	camera.position = camera.basis.z * radius


func toggle_distance() -> void:
	camera.size = overview_size * 0.65 if camera.size == overview_size else overview_size
