extends Node

const Board = preload("res://ui/WireBoard.gd")
const TITLES := ["Pirate Radio","Route 33","Soko Slide","Dead Air"]
const PAY := [450,600,550,900]
const LIMITS := [52,55,45,60]
const START := [Vector3(55,0.64,-405),Vector3(322.5,0.64,-620),Vector3(57,0.64,-164),Vector3(55,0.64,-410)]
const GATES := [650,875,1100,1350,1610,1880]
const HOT_LEFT := [false,true,true,false,true,false]
const MINT := Color("50f4cf")
const GOLD := Color("ffb643")
var job
var car
var traffic
var board := Board.new()
var radio := preload("res://activities/WireRadio.gd").new()
var menu := false
var index := -1
var best := [0,0,0,0]
var result := ""
var summary := ""
var command := ""
var origin := []
var on_foot := []
var time := 0.0
var countdown := 0.0
var phase := 0
var progress := 0.0
var points := 0
var ticker := ""
var ttl := 0.0
var goal := ""
var van := {}
var gates := Node3D.new()
var tag := Label3D.new()
var danger := 0.0
var covered := false

func setup(owner_job: Node) -> void:
	job = owner_job
	car = job.car
	traffic = job.police.life.motorway
	job.hud.add_child(board)
	board.setup(self)
	add_child(radio)
	job.district.add_child(gates)
	job.district.add_child(tag)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.layers = 2
	tag.fixed_size = true
	tag.pixel_size = 0.00055
	tag.modulate = MINT
	tag.outline_size = 10
	tag.hide()

func busy() -> bool:
	return menu or index>=0

func running() -> bool:
	return index>=0 and result=="" and countdown<=0

func suppress_patrols() -> bool:
	return busy() and (index!=3 or not running())

func can_open() -> bool:
	return not busy() and job.story.available() and job.story.stage==0 and not job.story.menu and not job.story.mobile and job.story.at_garage() and job.police.patrols.is_empty()

func write(data: Dictionary) -> void:
	data.wire_scores = best.duplicate()
	# A mid-run autosave keeps the garage as the return point.
	if index>=0:
		data.car = origin.duplicate()
		data.mode = "driving" if on_foot.is_empty() else "foot"
		if not on_foot.is_empty():
			data.player = on_foot.duplicate()

func load_record(data: Dictionary) -> void:
	if data.has("wire_scores"):
		for i in 4:
			best[i] = int(data.wire_scores[i])

func _input(event: InputEvent) -> void:
	if get_tree().paused or job.transfer.ticket or not job.initialized or job.story.mobile:
		return
	if event.is_action_pressed("wire_radio"):
		radio.enabled = not radio.enabled
		job.transfer.notice.emit("Night Wire   /   "+("On" if radio.enabled else "Muted"))
	elif event.is_action_pressed("night_jobs") and (menu or can_open()):
		command = "close" if menu else "open"
	elif busy() and event.is_action_pressed("event_leave"):
		command = "close"
	elif index>=0 and event.is_action_pressed("event_retry"):
		command = str(index)
	elif menu:
		for i in 4:
			if event.is_action_pressed("shop_"+str(i+1)):
				command = str(i)
		if command=="":
			return
	elif index>=0 and result!="" and event.is_action_pressed("night_jobs"):
		command = "board"
	else:
		return
	get_viewport().set_input_as_handled()

func _cleanup() -> void:
	job.police._reset()
	job.police.banner.hide()
	job.police.result_time = 0
	job.story.night.switch_off(false)
	job.police.life.race_closure(false)
	job.story.mobile = false
	job.story.pending = ""
	job.story.garage.hide()
	van = {}
	traffic._stream(Vector2(55,0))
	traffic.last_focus = Vector2.INF
	traffic.refresh = 0
	for child in gates.get_children():
		child.free()
	tag.hide()

func _start(choice: int) -> void:
	if index<0:
		origin = job._pose(car,car.rotation.y)
		on_foot = [] if job.transfer.seated else job._pose(job.player,job.player.get_node("Runner").rotation.y)
	_cleanup()
	index = choice
	menu = false
	result = ""
	summary = ""
	goal = ""
	ttl = 0
	time = 0
	countdown = 3
	phase = 0
	progress = 0
	danger = 0
	covered = false
	points = 0
	job.story._seat(START[index],0)
	car.freeze = true
	car.nitro = 1
	car.nitro_depleted = false
	job.transfer.notice.emit("")
	if index==0:
		_radio_gate()
	elif index==2:
		job.police.life.race_closure(true)
		_arch(Vector3(60,0,-263),10,MINT,"DRIFT",0)
		_arch(Vector3(185,0,-305),10,GOLD,"FINISH",PI/2)
	elif index==3:
		_arch(Vector3(55,0,-2170),10,GOLD,"180 km/h",0)

func _leave() -> void:
	if index>=0:
		_cleanup()
		job.story._seat(Vector3(origin[0],origin[1],origin[2]),origin[3])
		if not on_foot.is_empty():
			job.transfer.reset_event_player(Vector3(on_foot[0],on_foot[1],on_foot[2]))
			job.player.get_node("Runner").rotation.y = on_foot[3]
		job.police.life.clear_restored_positions()
		index = -1
		result = ""
		job.checkpoint()
	menu = false
	job.transfer.controls.challenge = ""
	board.hide()

func _finish(success: bool, reason: String) -> void:
	if not running():
		return
	car.park()
	car.freeze = true
	result = "TRANSMISSION COMPLETE" if success else "SIGNAL LOST"
	summary = reason
	_cleanup()
	job.transfer.controls.challenge = "countdown"
	if not success:
		return
	var score := maxi(1,points+roundi((LIMITS[index]-time)*10))
	var old: int = best[index]
	var cash: int = PAY[index] if old==0 else 0
	var rep := 10 if old==0 else 0
	best[index] = maxi(score,old)
	job.ksh += cash
	job.reputation += rep
	if not job.checkpoint():
		job.ksh -= cash
		job.reputation -= rep
		best[index] = old
		summary = "Save failed. Score and payout cancelled."
		return
	summary += "\n%d pts     /     Best %d" % [score,best[index]]
	if cash:
		summary += "     /     +KSh %d    +10 REP     /     %s unlocked" % [cash,radio.PARTS[index]]
	elif score>old:
		summary += "     /     New record"

func caught() -> void:
	if index==3:
		_finish(false,"Police stopped the broadcast.")

func tick(dt: float) -> void:
	radio.mix_tracks(self,dt)
	var action := command
	command = ""
	if action in ["close","board"]:
		_leave()
		menu = action=="board"
	elif action=="open" and can_open():
		menu = true
	elif action.is_valid_int() and (index>=0 or (menu and job.story.at_garage())):
		_start(int(action))
	if menu and not job.story.at_garage():
		_leave()
	if not busy():
		return
	job.transfer.controls.challenge = "night_wire" if running() else "countdown"
	if menu or not running():
		car.park()
		if index>=0 and countdown>0:
			countdown = maxf(0,countdown-dt)
			if countdown==0:
				car.freeze = false
				if index==1:
					_spawn_van()
	else:
		time += dt
		ttl = maxf(0,ttl-dt)
		if time>=LIMITS[index]:
			_finish(false,"The frequency went quiet. Time expired.")
		elif car.global_basis.y.y<0.3:
			_finish(false,"The Supra rolled.")
		else:
			match index:
				0: _radio()
				1: _tail(dt)
				2: _slide(dt)
				3: _blackout(dt)
	board.visible = not job.story.mobile
	board.queue_redraw()

func status() -> String:
	if menu:
		return "NIGHT WIRE    /    JUNCTION GARAGE\nKSh %d     •     REP %d" % [job.ksh,job.reputation]
	var header := "%s    /    %.1f s    /    T Retry   Q Leave" % [TITLES[index].to_upper(),LIMITS[index]-time]
	return header+"\n"+goal+("\n"+ticker if ttl>0 else "")

func _flash(line: String) -> void:
	ticker = line
	ttl = 1.8

func _arch(at: Vector3, width: float, tint: Color, text: String, yaw: float) -> void:
	var frame := Node3D.new()
	gates.add_child(frame)
	frame.position = at
	frame.rotation.y = yaw
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tint
	for side in [-1,0,1]:
		var part := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(width,0.22,0.24) if side==0 else Vector3(0.18,4,0.24)
		part.mesh = box
		part.material_override = mat
		part.position = Vector3(side*width*0.5,4 if side==0 else 2,0)
		frame.add_child(part)
	for i in 3:
		var stripe := MeshInstance3D.new()
		var tile := BoxMesh.new()
		tile.size = Vector3(width-0.3,0.015,0.24)
		stripe.mesh = tile
		stripe.material_override = mat
		stripe.position = Vector3(0,0.055,1+i*1.4)
		frame.add_child(stripe)
	var label := Label3D.new()
	label.text = text
	label.position.y = 4.8
	label.layers = 2
	label.modulate = tint
	label.fixed_size = true
	label.pixel_size = 0.00052
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.outline_size = 12
	label.visibility_range_end = 190
	frame.add_child(label)

func _radio_gate() -> void:
	for child in gates.get_children():
		child.free()
	for left in [true,false]:
		var hot: bool = left==HOT_LEFT[phase]
		_arch(Vector3(52.5 if left else 57.5,0,-GATES[phase]),4.85,GOLD if hot else MINT,"+2" if hot else "+1",0)

func _radio() -> void:
	var distance: float = GATES[phase]+car.position.z
	goal = "Signal %d   •   Gate %d / 6   •   %d m\nGold %s   /   120+ km/h for double" % [points,phase+1,ceili(maxf(0,distance)),"LEFT" if HOT_LEFT[phase] else "RIGHT"]
	if distance>0:
		return
	var x: float = car.position.x
	var hot: bool = (x<55)==HOT_LEFT[phase]
	var gain := 0
	if x>=50 and x<=60:
		gain = 2 if hot and absf(x-55)>0.3 and car.forward_speed()>=120/3.6 else 1
	if gain==2:
		car.nitro = minf(1,car.nitro+0.18)
		if car.nitro>=0.25:
			car.nitro_depleted = false
	points += gain
	_flash(["Missed the transmitter","Signal +1","Signal +2    /    Nitro recharge"][gain])
	phase += 1
	if phase==6:
		var bars := points
		points *= 100
		_finish(bars>=8,"Soko received %d of 12 signal bars." % bars)
	else:
		_radio_gate()

func _spawn_van() -> void:
	# Reserve the moving target before the next stream refresh.
	traffic._stream(Vector2(55,0))
	var focus := Vector2(322.5,620)
	var at: float = traffic.lanes[2].get_closest_offset(focus)
	traffic._spawn(2,at+96,focus,true)
	if traffic.fleet.is_empty():
		_finish(false,"Route 33 was rerouted. Retry to reconnect.")
		return
	van = traffic.fleet.back()
	van.cruise = 18
	tag.text = "33   /   LIVE"
	tag.show()

func _tail(dt: float) -> void:
	if van.is_empty() or not van.body.visible:
		_finish(false,"Route 33 disappeared.")
		return
	var target: RigidBody3D = van.body
	van.cruise = 20+3*sin(time*0.65)
	tag.position = target.position+Vector3.UP*3.5
	var gap: float = car.position.z-target.position.z
	var linked := gap>=15 and gap<=50 and absf(target.position.x-car.position.x)<6
	danger = maxf(0,danger+dt*(1 if gap<10 else -1))
	if linked:
		progress += dt
	goal = "Record %.1f / 12 s    •    Gap %d m\n%s" % [progress,roundi(gap),"Back off!" if gap<15 else ("Signal locked" if linked else "Stay 15–50 m behind Route 33")]
	tag.modulate = MINT if linked else GOLD
	if gap<0 or danger>=1.5 or gap>240:
		_finish(false,"You lost the driver's trust. Keep a gap.")
	elif progress>=12:
		points = 900
		_finish(true,"The missing verse is on tape.")

func _slide(dt: float) -> void:
	var p: Vector3 = car.position
	if phase==0 and -p.z>=263 and -p.z<278 and absf(p.x-60)<=6:
		phase = 1
	if phase==1 and p.x<126 and -p.z>263 and car.drifting and car.get_contact_count()==0:
		progress += car.linear_velocity.length()*dt
	var tip := "Approach the mint gate at 55 km/h"
	if phase==1:
		tip = "Turn right in %d m" % ceili(285+p.z) if -p.z<285 else "Slide right onto the bridge!"
		if progress>=10:
			tip = "Straighten out and cross the gold gate"
	goal = "Drift %d / 10 m    •    Space + D\n%s" % [floori(progress),tip]
	if phase==1 and p.x>=185 and absf(p.z+305)<=6:
		points = roundi(progress*20)
		_finish(progress>=10,"Bridge camera captured %d m of drift." % floori(progress))

func _blackout(dt: float) -> void:
	var north: float = -car.position.z
	var police = job.police
	if phase==0:
		goal = "Reach 150 km/h before the bridge\nDraw the helicopter onto A1"
		if north>570 and car.forward_speed()>=150/3.6 and police.patrols.size()==1:
			police.pressure = maxf(police.pressure,police.BACKUP_AT)
		if police.air and police.air.tracking:
			phase = 1
		elif north>1080:
			_finish(false,"No helicopter. Accelerate earlier.")
	elif phase==1:
		goal = "Beam lost   /   Tunnel in %d m" % maxi(0,ceili(1470-north)) if covered else "Break the beam under the bridge"
		if north>=1090 and (not police.air or not police.air.tracking):
			covered = true
		if north>=1470 and covered:
			job.story.night.switch_off(true)
			phase = 2
			_flash("Grid down. Let the engine go quiet.")
	elif phase==2:
		if absf(car._pedal)<0.01 and not car.boosting and car.forward_speed()>25:
			progress += dt
		else:
			progress = 0
		goal = "Coast %.1f / 2 s above 90 km/h\nRelease W, S and Shift" % progress
		if progress>=2:
			phase = 3
			_flash("Broadcast sent. Burn for the exit!")
	elif phase==3:
		goal = "Exit at 180+ km/h   •   %d m\nShift + W    /    Nitro" % ceili(2170-north)
	if running() and north>=2170:
		points = roundi(car.forward_speed()*3.6)*5
		_finish(phase==3 and car.forward_speed()>=50,"Tunnel exit   /   %d km/h" % roundi(car.forward_speed()*3.6))
