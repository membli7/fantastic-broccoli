extends Resource

# SI units except for the steering angle in degrees.
@export var mass_kg := 1050.0
@export var spring_rate := 26000.0
@export var damping := 3850.0
@export var unloaded_length := 0.72
@export var wheel_radius := 0.31
@export var acceleration := 5.0
@export var reverse_acceleration := 3.2
@export var braking := 9.0
@export var speed_limit := 18.0
@export var reverse_limit := 5.0
@export var max_steer := 32.0
@export var steer_rate := 2.3
@export var grip := 1.15
@export var lateral_response := 12.0
@export var reverse_delay := 0.3
