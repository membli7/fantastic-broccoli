extends Node3D

# Visuals only. Local traffic, physics and progress never depend on a peer.
const Look = preload("res://actors/DriverLook.gd")
var runner: Look
var last_style := -1000
var last_trim := -1000
var trim := -1
# Wire format dimensions. Keep fixed across game versions.
const GLOWS := 5
const KITS := 3
const LIVERIES := 5
const PER_CAR := KITS*GLOWS*LIVERIES*2

static func trim_code(vehicle) -> int:
	var model: int = vehicle.model
	var build: Array = vehicle.workshop.builds[model]
	var pattern: int = vehicle.workshop.liveries[model]
	var stripe := 1 if vehicle.upgrades & 8 else 0
	return (((model*KITS+build[2])*GLOWS+build[4])*LIVERIES+pattern)*2+stripe

func apply_trim(value: int,now: int) -> void:
	if value<0 or value>=4*PER_CAR or value==trim or now-last_trim<400:
		return
	trim = value
	last_trim = now
	if shell and trim/PER_CAR==appearance/100:
		_style_car(appearance/100,appearance/10%10,appearance%10)

func _style_car(model: int,paint: int,rim: int) -> void:
	# A trim update may arrive before the first pose or after a model swap.
	var code := trim if trim>=0 and trim/PER_CAR==model else 0
	var livery := (code/2)%LIVERIES
	var glow := (code/(2*LIVERIES))%GLOWS
	var body := (code/(2*LIVERIES*GLOWS))%KITS
	shell.style([paint,rim,body,0,glow,0],model,livery,true)
	shell.enamel.set_shader_parameter("striped",bool(code&1))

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


func setup(id: int,transfer: Node) -> void:
	car = transfer.car
	callsign = "HOST" if id==1 else "LAN %04d" % (id%10000)
	runner = Look.new()
	add_child(runner)
	runner.dress(0)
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
	_style_car(model,paint,rim)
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
	runner.pose(swing)

func apply_style(value: int,now: int) -> void:
	# Bound the cost of rebuilding even when a peer sends repeated edits.
	if value>=0 and value<Look.COUNT and value!=runner.code and now-last_style>=400:
		last_style = now
		runner.dress(value)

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
