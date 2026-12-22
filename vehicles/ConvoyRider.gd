extends Node3D

# Visuals only. Local traffic, physics and progress never depend on a peer.
var runner: Node3D
var shell
var tag := Label3D.new()
var car
var wheels: Array[Node3D] = []
var target := Transform3D.IDENTITY
var driving := false
var appearance := -1
var callsign := ""
var away := false
var first := true
var limbs: Array[Node3D] = []

func setup(id: int,transfer: Node) -> void:
	car = transfer.car
	callsign = "HOST" if id==1 else "LAN %04d" % (id%10000)
	runner = transfer.player.runner.duplicate()
	add_child(runner)
	runner.transform = Transform3D.IDENTITY
	for joint in [transfer.player.legs[0],transfer.player.legs[1],transfer.player.arms[0],transfer.player.arms[1]]:
		limbs.append(runner.get_child(joint.get_index()))
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.modulate = Color("5ce6cd")
	tag.font_size = 30
	tag.outline_size = 9
	tag.fixed_size = true
	tag.pixel_size = 0.001
	tag.visibility_range_end = 250
	add_child(tag)

func _build_car(model: int,paint: int,rim: int) -> void:
	if shell:
		shell.free()
	wheels.clear()
	shell = car.auction_body(model)
	add_child(shell)
	shell.style([paint,rim,0,0,0,0],model)
	for beam in shell.beams:
		beam.hide()
	for ray in car.rays:
		var mount := RayCast3D.new()
		mount.enabled = false
		mount.position = ray.position + Vector3.DOWN*0.29
		shell.add_child(mount)
		shell.make_wheel(mount,car.spec.wheel_radius,rim)
		wheels.append(mount.get_node("Hub/Wheel"))

func update_pose(pose: Transform3D,data: PackedByteArray,swing: float) -> void:
	target = pose
	var seated := bool(data[8]&1)
	away = bool(data[8]&2)
	if first or driving!=seated or position.distance_squared_to(target.origin)>225:
		transform = target
	first = false
	driving = seated
	runner.visible = not driving
	var style := data[9]*100+data[10]*10+data[11]
	if driving and style!=appearance:
		_build_car(data[9],data[10],data[11])
		appearance = style
	if shell:
		shell.visible = driving
		shell.brake_lights.visible = bool(data[8]&4)
	for i in 2:
		limbs[i].rotation.x = swing if i==0 else -swing
		limbs[i+2].rotation.x = -limbs[i].rotation.x*0.85

func advance(delta: float,local: Node3D) -> void:
	var last := position
	transform = transform.interpolate_with(target,1.0-exp(-20*delta))
	var distance := global_position.distance_to(local.global_position)
	# Avoid clipping through another player's shell at identical spawns.
	visible = distance>(1.8 if driving else 0.55) and distance<350
	if driving:
		var turn: float = (position-last).dot(basis.z)/car.spec.wheel_radius
		for wheel in wheels:
			wheel.rotate_x(turn)
	tag.global_position = global_position+Vector3.UP*2.25
	tag.text = "%s  /  %d m%s" % [callsign,roundi(distance),"  II" if away else ""]
