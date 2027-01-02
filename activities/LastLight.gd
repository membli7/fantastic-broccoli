extends Node

const Driver = preload("res://activities/NightDriver.gd")
const Map = preload("res://ui/NightMap.gd")
const ID := "last_light"
const GARAGE := Vector3(48,0,-85)
const MEET := Vector3(60,0,-160)
const BRIDGE := Vector3(225,0,-305)
const SOKO := Vector3(308,0,-250)
const COVER := Vector3(289,0,-224)
const GATES := [Vector3(60,0,-222),Vector3(60,0,-275),Vector3(93,0,-305),Vector3(170,0,-305),BRIDGE]
const PRICES := [350,250,300,150]
var job
var night
var stage := 0
var crew := 0
var best := 0
var paid := false
var menu := false
var mobile := false
var drivers := []
var route := Curve2D.new()
var chase_path := Curve2D.new()
var countdown := 0.0
var elapsed := 0.0
var split := 0
var rank := 1
var lost := 0.0
var caught := 0.0
var market := false
var target := Vector3.INF
var message := ""
var duration := 0.0
var gate := Node3D.new()
var garage := Label.new()
var map := Map.new()
var pending := ""
var chase_time := 0.0

func setup(owner_job: Node) -> void:
	job = owner_job
	night = job.district.get_node("Midnight")
	for p in [Vector2(60,150),Vector2(60,281),Vector2(62,292),Vector2(68,300),Vector2(76,304),Vector2(84,305),Vector2(225,305)]:
		route.add_point(p)
	for p in [Vector2(185,305),Vector2(306,305),Vector2(317,303),Vector2(325,297),Vector2(330,281),Vector2(330,257),Vector2(316,250),Vector2(303,250)]:
		chase_path.add_point(p)
	map.story = self
	job.hud.add_child(map)
	job.hud.add_child(garage)
	garage.position = Vector2(342,158)
	garage.add_theme_stylebox_override("normal",job.objective.get_theme_stylebox("normal"))
	garage.add_theme_color_override("font_color",Color("8affdf"))
	garage.add_theme_font_size_override("font_size",20)
	garage.hide()
	job.district.add_child(gate)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("40ffdb")
	for s in [-1,1]:
		var post := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.18,4.5,0.18)
		post.mesh = box
		post.material_override = mat
		post.position = Vector3(s*6,2.25,0)
		gate.add_child(post)
	gate.hide()

func load_record(data: Dictionary) -> void:
	stage = int(data.night_stage)
	best = int(data.race_ms)
	rank = int(data.get("race_rank",3))
	crew = int(data.crew)
	paid = data.claimed.has(ID)
	job.car.configure(int(data.damage),int(data.parts))

func write(data: Dictionary) -> void:
	data.damage = job.car.damage
	data.parts = job.car.upgrades
	data.night_stage = stage
	data.crew = crew
	data.race_ms = best
	data.race_rank = rank
	if paid:
		data.completed.append(ID)
		data.claimed.append(ID)

func resume() -> void:
	if stage in [2,3]:
		retry()
	elif stage==4:
		night.switch_off(true)

func available() -> bool:
	return job.initialized and not job.store.locked and not job.jobs.busy() and job.events.active=="" and job.step in [0,5] and not job.transfer.ticket

func player_at_garage() -> bool:
	return job.player.position.distance_to(GARAGE)<23

func at_garage() -> bool:
	return player_at_garage() and job.car.position.distance_to(GARAGE)<23 and job.car.linear_velocity.length()<0.5

func _input(event: InputEvent) -> void:
	# Leave raw finger input to TouchDrive, including while the garage is open.
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		return
	if get_tree().paused or not job.initialized or job.store.locked or job.transfer.ticket:
		return
	if job.jobs.busy() and not job.jobs.running():
		return
	if mobile:
		if event.is_action_pressed("garage") or event.is_action_pressed("event_leave"):
			mobile = false
			garage.hide()
		elif event.is_action_pressed("shop_3"):
			pending = "repair"
		else:
			return
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("garage") and not menu and not (available() and stage==0 and at_garage()):
		mobile = true
		get_viewport().set_input_as_handled()
		return
	if not available():
		return
	if menu and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_V and job.police.patrols.is_empty():
		menu = false
		garage.hide()
		job.jobs.open_workshop()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("event_retry") and stage>0:
		pending = "retry"
	elif event.is_action_pressed("event_leave") and (stage>0 or menu):
		pending = "leave"
	elif event.is_action_pressed("garage") and stage==0 and (menu or at_garage()):
		menu = not menu
		garage.visible = menu
	elif menu:
		for i in 7:
			if event.is_action_pressed("shop_"+str(i+1)):
				pending = str(i+1)
	else:
		return
	get_viewport().set_input_as_handled()

func notify_player(text: String, seconds := 3.0) -> void:
	message = text
	duration = seconds

func repair_cost() -> int:
	return job.car.damage*(1 if job.jobs.race.league.owns(2) else 2)

func shop(choice: int) -> void:
	if not job.initialized or job.store.locked or job.transfer.ticket:
		return
	if choice!=3 and (not available() or stage!=0 or not at_garage()):
		return
	if choice==1:
		menu = false
		garage.hide()
		stage = 1
		job.checkpoint()
		return
	if choice==2:
		crew = (crew+1)%3
		job.checkpoint()
		return
	var parts: int = job.car.upgrades
	var wear: int = job.car.damage
	var bit := 0
	var cost := repair_cost()
	if choice!=3:
		bit = 1<<(choice-4)
		cost = PRICES[choice-4]
	if (parts & bit)!=0 or cost==0:
		notify_player("Already fitted" if bit else "No repairs needed")
		return
	if job.ksh<cost:
		notify_player("Earn KSh in Last Light or Before Kickoff")
		return
	job.ksh -= cost
	job.car.configure(0 if choice==3 else wear,parts|bit)
	if not job.checkpoint():
		job.ksh += cost
		job.car.configure(wear,parts)
		notify_player("Save failed. Purchase cancelled.")
		return
	if choice==3:
		job.car.restore_tyres()
	notify_player("Garage work complete")

func _menu_text() -> String:
	var text := "MIDNIGHT   /   JUNCTION GARAGE                    G   Close\n\n1    Last Light     /     "+("Replay" if paid else "Story race")
	text += "\n2    Select rivals     /     "+Driver.CREWS[crew]+" + "+Driver.CREWS[(crew+1)%3]
	text += "\n3    Repair damage     /     KSh %d" % repair_cost()
	for i in 4:
		var price := "Fitted" if job.car.upgrades & (1<<i) else "KSh %d" % PRICES[i]
		text += "\n%d    %s     /     %s" % [i+4,["Engine","Brakes","Wet tires","Mint roof stripes"][i],price]
	text += "\nV    Workshop     /     Customise "+job.car.MODELS[job.car.model]
	text += "\n\nBest race     "+("%.2f s" % (best/1000.0) if best else "No time yet")
	return text+"\n"+(message if duration>0 else "Press a number to choose or buy.")

func _remove_cars() -> void:
	for rival in drivers:
		rival.body.free()
	drivers.clear()

func _seat(pos: Vector3, yaw: float) -> void:
	job.events._place_car(pos,yaw,false)
	job.car.prior = Vector3.ZERO
	if not job.transfer.seated:
		job.transfer.restore_driver()
	else:
		# A return to the job board checks both positions in this same tick.
		job.player.global_position = job.car.get_node("DriverSeat").global_position
	job.transfer.rig.follow(job.car.get_node("FollowTarget"),job.car)
	job.transfer.rig.rotation.y = yaw

func _start_race() -> void:
	_remove_cars()
	stage = 2
	night.switch_off(false)
	_seat(Vector3(57,0.64,-160),0)
	job.district.get_node("StreetLife").race_closure(true)
	countdown = 3
	elapsed = 0
	split = 0
	rank = 1
	for i in 2:
		var rival := Driver.new(job.district,route,(crew+i)%3,2.7 if i==0 else -2.7)
		rival.place(Vector3(57 if i==0 else 63,0.64,-167 if i==0 else -160),0)
		drivers.append(rival)
	job.district.get_node("StreetLife").clear_restored_positions()
	job.checkpoint()

func _start_chase(reset: bool) -> void:
	_remove_cars()
	stage = 3
	lost = 0
	caught = 0
	chase_time = 0
	market = false
	night.switch_off(true)
	job.district.get_node("StreetLife").race_closure(false)
	if reset:
		_seat(Vector3(225,0.64,-308),-PI/2)
	for i in 2:
		var rival := Driver.new(job.district,chase_path,(crew+i)%3,0)
		rival.place(Vector3(202-9*i,0.64,-308+i*5),-PI/2)
		rival.tag.text = "UNKNOWN"
		rival.seen = BRIDGE
		rival.body.linear_velocity = Vector3.RIGHT*9
		drivers.append(rival)
	job.district.get_node("StreetLife").clear_restored_positions()
	job.checkpoint()

func retry() -> void:
	if stage==2:
		_start_race()
	elif stage==3:
		_start_chase(true)
	elif stage==4:
		_seat(SOKO+Vector3.UP*0.64,-PI/2)
	elif stage==1:
		_seat(GARAGE+Vector3.UP*0.64,0)

func leave() -> void:
	menu = false
	garage.hide()
	stage = 0
	_remove_cars()
	night.switch_off(false)
	job.district.get_node("StreetLife").race_closure(false)
	job.checkpoint()

func _race(dt: float) -> void:
	if countdown>0:
		countdown = maxf(0,countdown-dt)
		job.car.park()
		return
	elapsed += dt
	var p: Vector3 = job.car.position
	var offset := route.get_closest_offset(Vector2(p.x,-p.z))
	rank = 1
	for rival in drivers:
		rival.tick(dt,false,false,elapsed)
		if rival.finished or rival.offset>offset:
			rank += 1
	var crossed := (p.x>=225 and absf(p.z+305)<=7) if split==4 else p.distance_to(GATES[split])<8
	if crossed and job.transfer.seated:
		split += 1
		if split==GATES.size():
			var ms := maxi(1,roundi(elapsed*1000))
			best = ms if best==0 else mini(best,ms)
			var results := "P%d / 3   %.2f s" % [rank,elapsed]
			for rival in drivers:
				results += "    "+Driver.CREWS[rival.crew]+" "+("%.2f" % rival.time if rival.finished else "behind")
			_start_chase(false)
			notify_player(results+"\nGRID DOWN    /    Two cars on your tail!    Head to Soko",5)

func _pursuit(dt: float) -> void:
	chase_time += dt
	var seated: bool = job.transfer.seated
	var host: Node3D = job.car if seated else job.player
	var aim := host.position+Vector3.UP*(0.42 if seated else 1.2)
	var spotted := false
	var close := false
	for rival in drivers:
		var visible: bool = rival.look(aim,host)
		spotted = spotted or visible
		close = close or (visible and rival.body.position.distance_to(host.position)<7)
		if not seated and market and rival.body.position.distance_to(job.car.position)<10:
			rival.body.park()
		else:
			rival.tick(dt,true,visible,0)
	lost = 0 if spotted or seated or not market else lost+dt
	var speed: float = job.car.linear_velocity.length() if seated else job.player.velocity.length()
	caught = caught+dt if close and speed<0.6 else 0
	if caught>=5:
		_start_chase(true)
		notify_player("Caught   /   Back at the bridge")
		return
	if job._in_lot():
		market = true
	if market and not seated and host.position.x<299 and host.position.distance_to(COVER)<40 and lost>=23:
		stage = 4
		_remove_cars()
		notify_player("Signal lost. Get back to the garage.")
		job.checkpoint()

func _finish() -> void:
	var reward := (150 if paid else 1000)+(3-rank)*100
	var rep := 0 if paid else 25
	var old := paid
	paid = true
	stage = 0
	var receipt: String = job.save_reward(reward,rep)
	if receipt.is_empty():
		paid = old
		stage = 4
		notify_player("Save failed. No payout.")
		return
	night.switch_off(false)
	notify_player("LAST LIGHT   /   Safe    %s    •    Best %.2f s" % [receipt,best/1000.0],8)

func tick(dt: float) -> void:
	duration = maxf(0,duration-dt)
	if pending=="repair":
		pending = ""
		shop(3)
		job.transfer.notice.emit(message)
		mobile = false
		garage.hide()
	if mobile:
		garage.text = "JUNCTION GARAGE   /   Mobile repairs      G   Close\n3   Repair %d%% damage   /   KSh %d\nBalance   KSh %d" % [job.car.damage,repair_cost(),job.ksh]
		garage.reset_size()
		garage.show()
	if not available():
		menu = false
		garage.visible = mobile
		gate.hide()
		target = Vector3.INF
		pending = ""
		return
	if pending=="retry":
		retry()
	elif pending=="leave":
		leave()
	elif pending!="" and menu:
		shop(int(pending))
	pending = ""
	if menu:
		menu = at_garage()
		garage.visible = menu
		garage.text = _menu_text()
		garage.reset_size()
	match stage:
		1:
			if job.transfer.seated and job.car.position.distance_to(MEET)<10 and job.car.linear_velocity.length()<1:
				_start_race()
		2: _race(dt)
		3: _pursuit(dt)
		4:
			if job.transfer.seated and at_garage():
				_finish()

	job.transfer.controls.challenge = "countdown" if menu or (stage==2 and countdown>0) else (ID if stage else "")

func status() -> String:
	var text := ""
	target = Vector3.INF
	gate.hide()
	match stage:
		0:
			if at_garage():
				text = "UNKNOWN   /   Race me at midnight. Trust no one.     [G] Garage"
			else:
				target = GARAGE
				text = "Drive to Junction Garage   /   G when stopped"
			if paid:
				text = "FREE ROAM   /   G at garage    •    Passing at pitch    •    Relay at Soko" if job.step==5 else "FREE ROAM   /   G at garage    •    Meet Dispatch for Before Kickoff"
			if not job.transfer.seated and not at_garage() and job.jobs.garage_available():
				text = "Walk to Junction Garage to recall your parked car" if not player_at_garage() else "Junction Garage   /   Recall your parked car"
		1:
			target = MEET if job.transfer.seated else job.car.position
			text = "Stop at the start lights north of the garage" if job.transfer.seated else "Enter your car"
		2:
			target = GATES[split]
			text = "P%d / 3     •     Gate %d / 5     •     %.2f s" % [rank,split+1,elapsed]
			if countdown>0:
				text = "START IN   %d     /     Follow the mint gates" % ceili(countdown)
			elif not job.transfer.seated:
				text = "Return to your car to continue"
				target = job.car.position
		3:
			target = SOKO if not market else COVER
			var pursuit := "IN SIGHT" if lost<=0 else ("BREAK SIGHT   %.1f" % (8-lost) if lost<8 else "SEARCH   %.1f" % maxf(0,23-lost))
			if caught>0:
				pursuit = "MOVE!   Capture in %.1f" % (5-caught)
			text = pursuit+"   /   "+("Park at Soko" if not market else ("Exit and slip through the bollards" if job.transfer.seated else "Hide behind the market stalls"))
		4:
			target = GARAGE if job.transfer.seated else job.car.position
			text = "Stop at the garage" if job.transfer.seated else "Return to your car"
	if target.is_finite():
		gate.position = target
		gate.rotation.y = PI/2 if stage==2 and split>=2 else 0.0
		gate.visible = stage in [1,2]
	if duration>0:
		text = message
	return ("LAST LIGHT     /     T Retry   Q Leave" if stage else "MIDNIGHT BLACKOUT     /     JUNCTION ESTATE")+"\n"+text
