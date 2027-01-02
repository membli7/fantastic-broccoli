extends Node

const Board = preload("res://ui/WireBoard.gd")
const PULSE := 16
const LAUNCH := 17
const WEAVE := 18
const RADIO_JOBS := [0,1,2,3,PULSE,LAUNCH,WEAVE]
var radio_cursor := 0
const Weave = preload("res://activities/NeonWeave.gd")
var weave
var weave_best := 0
var weave_session := 0
var launch
var launch_best := 0
var solo_ghost := {}
var duel
var pulse_best := 0
const TITLES := ["Pirate Radio","Route 33","Soko Slide","Dead Air","Last Fare","Road Survey","Side Channel","Double Booking","Soko Switch","Lost Masters","Night Stakes","Glass Run","Pulse Check","Lane Shift","Last Voltage","Crown Circuit","Signal Break","A2 Launch","Neon Weave"]
const PAY := [450,600,550,900,300,350,750,400,1250,1750,0,550,700,950,1200,1500,800,0,650]
const LIMITS := [52,55,45,60,95,65,68,75,125,145,105,85,60,52,55,255,42,30,35]
var race := preload("res://activities/StreetRace.gd").new()
var calls := preload("res://activities/TurfCalls.gd").new()
var ops := preload("res://activities/CrewOps.gd").new()
const START := [Vector3(55,0.64,-405),Vector3(322.5,0.64,-620),Vector3(57,0.64,-164),Vector3(55,0.64,-410),
	Vector3(57,0.64,-164),Vector3(322.5,0.64,-620),Vector3(322.5,0.64,-620),Vector3(55,0.64,-410),
	Vector3(308,0.64,-250),Vector3(308,0.64,-250)]
const BUYER_PAY := 850
var frontier := preload("res://activities/Frontier.gd").new()
var frontier_open := false
var page := 0
var prior_page := 0
var tune_cursor := 0
var contracts: bool:
	get: return page==1
var raid := preload("res://activities/CrewRaid.gd").new()
var auction := preload("res://activities/MotorAuction.gd").new()
var records := [0,0,0,0]
var trust := 0
var illicit := false
var meter := ""
var fraction := 0.0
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
	job.transfer.controls.pause_changed.connect(func(_paused):
		if duel:
			duel.trigger = false)
	calls.setup(job)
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

func heist_live() -> bool:
	return index in [8,9] and running() and raid.stage<4

func suppress_patrols() -> bool:
	return busy() and (index in [PULSE,LAUNCH,WEAVE] or index<3 or not running() or heist_live() or (index==10 and not race.police_live))

func garage_available() -> bool:
	return job.story.available() and job.story.stage==0 and not job.story.menu and not job.story.mobile and job.police.patrols.is_empty()

func can_open() -> bool:
	return garage_available() and job.story.at_garage()

func write(data: Dictionary) -> void:
	data.launch_best = launch_best
	if not solo_ghost.is_empty():
		data.solo_ghost = solo_ghost.duplicate(true)
	data.pulse_best = pulse_best
	data.weave_best = weave_best
	data.frontier = frontier.record()
	data.wire_scores = best.duplicate()
	data.contract_scores = records.duplicate()
	data.crew_trust = trust
	data.fleet = auction.owned
	data.ride = auction.selected
	data.liveries = car.workshop.liveries.duplicate()
	data.handling = car.workshop.handling.duplicate()
	data.kits = car.workshop.kits.duplicate()
	data.kit_rights = car.workshop.unlocked.duplicate()
	data.builds = car.workshop.builds.duplicate(true)
	data.getaway = car.workshop.getaway
	data.heist_scores = raid.scores.duplicate()
	data.street_times = race.times.duplicate()
	race.league.write(data)
	data.turf = calls.record()
	data.crew_ops = ops.record()
	# A mid-run autosave keeps the garage as the return point.
	if index>=0:
		data.car = origin.duplicate()
		data.mode = "driving" if on_foot.is_empty() else "foot"
		if not on_foot.is_empty():
			data.player = on_foot.duplicate()

func load_record(data: Dictionary) -> void:
	solo_ghost = preload("res://activities/LaunchGhost.gd").restore(data.get("solo_ghost"))
	var ms = data.get("launch_best",0)
	if (ms is int or ms is float) and ms>=4000 and ms<=30000 and ms==floor(ms):
		launch_best = int(ms)
	var saved = data.get("weave_best",0)
	weave_best = 0
	if (saved is int or saved is float) and saved>=0 and saved<=Weave.MAX_SCORE and saved==floor(saved):
		weave_best = int(saved)
	var prior = data.get("pulse_best",0)
	if (prior is int or prior is float) and prior>=0 and prior<=10000 and prior==floor(prior):
		pulse_best = int(prior)
	frontier.restore(data.get("frontier",{}))
	race.league.restore(data)
	calls.restore(data.get("turf",{}))
	ops.restore(data.get("crew_ops",{}))
	if data.has("street_times"):
		for i in 3:
			race.times[i] = int(data.street_times[i])
	auction.owned = int(data.get("fleet",1))
	auction.selected = int(data.get("ride",0))
	car.workshop.load_record(data)
	car.select_model(auction.selected)
	if auction.selected==0:
		car.apply_build()
	if data.has("heist_scores"):
		for i in 2:
			raid.scores[i] = int(data.heist_scores[i])
	trust = int(data.get("crew_trust",0))
	if data.has("contract_scores"):
		for i in 4:
			records[i] = int(data.contract_scores[i])
	if data.has("wire_scores"):
		for i in 4:
			best[i] = int(data.wire_scores[i])

func open_workshop() -> void:
	if not menu and not can_open():
		return
	prior_page = page
	page = 4
	menu = true
	tune_cursor = 0
	car.workshop.begin(race.ride if prior_page in [5,6] else car.model)

func grid_action() -> String:
	var net = job.convoy
	if not job.initialized or not net.peer or net.peer.get_connection_status()!=MultiplayerPeer.CONNECTION_CONNECTED:
		return ""
	if launch and not launch.lane and not result and launch.grid==net.grid and net.grid.can_start_pair():
		return "pair"
	if can_open():
		return "watch" if net.grid.live() else "queue"
	return ""

func grid_key() -> String:
	if job.transfer.controls.pad_device>=0:
		return "D-pad right"
	return "Tap" if job.get_parent().get_node("DriveSettings").mobile else "Z"

func pad_radio() -> bool:
	return job.transfer.controls.pad_device>=0 and ((menu and page==0) or index in RADIO_JOBS)

func pad_races() -> bool:
	return job.transfer.controls.pad_device>=0 and ((menu and page in [4,5,6]) or index==10)

func race_control(key: String, pad: String, touch: String) -> String:
	if pad_races():
		return pad
	return touch if job.get_parent().get_node("DriveSettings").mobile else key

func _open_races() -> void:
	page = 5
	menu = true
	race.ride = auction.selected
	race.bet = 0
	race.message = ""

func _open_roster() -> void:
	page = 6
	race.league.choice = maxi(0,race.league.partner)
	race.league.notice = ""

func _select_partner() -> void:
	if race.league.select_driver(job):
		page = 5
		race.message = ""

func _forfeit_race() -> void:
	if race.forfeit>0:
		command = "forfeit"
	race.forfeit = 3

func _race_pad(event: InputEventJoypadButton) -> bool:
	if index==10:
		if result!="":
			if event.is_action("pad_leave") or event.is_action("pad_pulse"):
				command = "close"
			elif event.is_action("pad_races") and not race.personal:
				command = "board"
			else:
				return false
		elif event.is_action("pad_leave"):
			_forfeit_race()
		elif event.is_action("pad_pulse") and running():
			race.league.call_boost(self)
		else:
			return false
	elif page==6:
		if event.is_action("pad_pulse") or event.is_action("pad_leave"):
			page = 5
		elif event.is_action("pad_confirm"):
			_select_partner()
		elif event.is_action("pad_jobs") or event.is_action("pad_next"):
			var step := -1 if event.is_action("pad_jobs") else 1
			race.league.choice = posmod(race.league.choice+1+step,4)-1
			race.league.notice = ""
		else:
			return false
	else:
		if event.is_action("pad_pulse") or event.is_action("pad_leave"):
			command = "close"
		elif event.is_action("pad_jobs"):
			race.cycle(self,0)
		elif event.is_action("pad_next"):
			race.cycle(self,1)
		elif event.is_action("handbrake"):
			race.cycle(self,2)
		elif event.is_action("interact"):
			_open_roster()
		elif event.is_action("gear_down") and race.league.partner>=0:
			race.league.lead = not race.league.lead
		elif event.is_action("gear_up"):
			# Keep starting a wager separate from A to confirm a recruit.
			command = "race"
		else:
			return false
	return true

func _pad_action(event: InputEventJoypadButton) -> bool:
	if duel and event.is_action("pad_pulse"):
		duel.trigger = event.pressed
		return true
	if not event.pressed or command!="":
		return false
	if menu and page==5 and event.is_action("quick_grid"):
		open_workshop()
		return true
	if menu and page==4:
		if event.is_action("pad_pulse") or event.is_action("pad_leave"):
			page = prior_page
		elif event.is_action("pad_confirm"):
			car.workshop.install(job)
		elif event.is_action("pad_jobs") or event.is_action("pad_next"):
			tune_cursor = posmod(tune_cursor+(-1 if event.is_action("pad_jobs") else 1),8)
		elif event.is_action("pad_races") or event.is_action("quick_grid"):
			car.workshop.adjust(tune_cursor,-1 if event.is_action("pad_races") else 1)
		else:
			return false
		return true
	if index==10 or (menu and page in [5,6]):
		return _race_pad(event)
	if event.is_action("pad_races") and can_open():
		_open_races()
	elif menu and page==0:
		if event.is_action("pad_jobs") or event.is_action("pad_next"):
			radio_cursor = posmod(radio_cursor+(-1 if event.is_action("pad_jobs") else 1),RADIO_JOBS.size())
		elif event.is_action("pad_confirm"):
			command = str(RADIO_JOBS[radio_cursor])
		elif event.is_action("pad_pulse") or event.is_action("pad_leave"):
			command = "close"
		else:
			return false
	elif index in RADIO_JOBS:
		if event.is_action("pad_leave"):
			command = "close"
		elif result!="" and event.is_action("pad_jobs"):
			command = "board"
		elif result!="" and event.is_action("pad_confirm"):
			command = str(index)
		else:
			return false
	elif event.is_action("pad_jobs") and can_open():
		page = 0
		command = "open"
	else:
		return false
	return true

func _input(event: InputEvent) -> void:
	# TouchDrive translates finger events into keys. Modal boards must let
	# presses and releases reach it even when their key branch consumes input.
	if event is InputEventScreenTouch or event is InputEventScreenDrag or event.is_action("pause_game"):
		return
	if get_tree().paused or job.transfer.ticket or not job.initialized or job.story.mobile:
		return
	# Lock the selected car, crew and wager until the physics tick accepts entry.
	if command=="race" and (event is InputEventKey or event is InputEventJoypadButton) and event.pressed:
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and pad_races():
		job.transfer.controls.pad_device = -1
	if event is InputEventJoypadButton and _pad_action(event):
		# Handled events may never reach GameInput. Update prompts and unplug tracking.
		job.transfer.controls.pad_device = event.device
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("quick_grid") and command=="":
		command = grid_action()
		if command!="":
			if event is InputEventJoypadButton:
				job.transfer.controls.pad_device = event.device
			get_viewport().set_input_as_handled()
		return
	if duel and event is InputEventKey and event.physical_keycode==KEY_F and not event.echo:
		duel.trigger = event.pressed
		get_viewport().set_input_as_handled()
		return
	if calls.zone>=0 and not menu and not job.story.menu and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_X,KEY_N,KEY_Y]:
		calls.respond(self,event.physical_keycode)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_F and index==10 and running():
		race.league.call_boost(self)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_U and auction.lot<0 and page<4 and (menu or can_open()):
		_open_races()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_V and auction.lot<0 and page!=4 and (menu or can_open()):
		open_workshop()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.physical_keycode==KEY_H and event.pressed and not event.echo:
		if job.police.call_crew():
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("wire_radio"):
		radio.enabled = not radio.enabled
		job.transfer.notice.emit("Night Wire   /   "+("On" if radio.enabled else "Muted"))
	elif menu and page==7 and not event.is_action_pressed("night_jobs"):
		if event.is_action_pressed("event_leave"):
			page = 6
		else:
			for i in 4:
				if event.is_action_pressed("shop_"+str(i+1)):
					ops.change(self,race.league.choice,i+1)
	elif menu and page==6 and not event.is_action_pressed("night_jobs"):
		if event.is_action_pressed("event_leave"):
			page = 5
		elif event.is_action_pressed("shop_5"):
			var id := race.league.choice
			if id<0 or not (race.league.roster & (1<<id)):
				race.league.notice = "Select a hired driver first."
			else:
				page = 7
				ops.notice = ""
				ops.target = id
				for j in 3:
					var district := (id+j)%3
					if not race.league.owns(district) and not ops.route.has(district):
						ops.target = district
						break
		elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_ENTER:
			_select_partner()
		else:
			for i in 4:
				if event.is_action_pressed("shop_"+str(i+1)):
					race.league.choice = i if i<3 else -1
					race.league.notice = ""
	elif menu and page==5 and not event.is_action_pressed("night_jobs"):
		if event.is_action_pressed("event_leave"):
			page = 0
		elif event.is_action_pressed("shop_4"):
			_open_roster()
		elif event.is_action_pressed("shop_5") and race.league.partner>=0:
			race.league.lead = not race.league.lead
		elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_ENTER:
			command = "race"
		else:
			for i in 3:
				if event.is_action_pressed("shop_"+str(i+1)):
					race.cycle(self,i)
	elif menu and page==4 and not event.is_action_pressed("night_jobs"):
		if event.is_action_pressed("event_leave"):
			page = prior_page
		elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_ENTER:
			car.workshop.install(job)
		elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_8:
			car.workshop.adjust(7)
		else:
			for i in 7:
				if event.is_action_pressed("shop_"+str(i+1)):
					car.workshop.adjust(i)
	elif menu and auction.lot>=0:
		if event.is_action_pressed("handbrake"):
			auction.bid(job)
		elif event.is_action_pressed("event_leave") or event.is_action_pressed("night_jobs"):
			auction.close()
		else:
			return
	elif event.is_action_pressed("night_jobs") and (menu or can_open()):
		command = "close" if menu else "open"
	elif index==10 and result=="" and event.is_action_pressed("event_leave"):
		_forfeit_race()
	elif busy() and event.is_action_pressed("event_leave"):
		command = "close"
	elif index>=0 and index!=10 and event.is_action_pressed("event_retry"):
		command = str(index)
	elif menu:
		if page==0 and event.is_action_pressed("shop_7"):
			command = str(WEAVE)
			get_viewport().set_input_as_handled()
			return
		if page==0 and event.is_action_pressed("shop_6"):
			command = str(LAUNCH)
			get_viewport().set_input_as_handled()
			return
		if page==0 and event.is_action_pressed("shop_5"):
			command = str(PULSE)
			get_viewport().set_input_as_handled()
			return
		if page==1 and frontier_open and frontier.unlocked() and event.is_action_pressed("shop_6"):
			command = "15"
			get_viewport().set_input_as_handled()
			return
		if page==1 and event.is_action_pressed("shop_5"):
			frontier_open = not frontier_open
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("move_left") or event.is_action_pressed("move_right"):
			auction.close()
			page = posmod(page+(1 if event.is_action_pressed("move_right") else -1),4)
			get_viewport().set_input_as_handled()
			return
		for i in 4:
			if event.is_action_pressed("shop_"+str(i+1)):
				if page==3:
					auction.choose(job,i)
					get_viewport().set_input_as_handled()
					return
				if page==2 and i>=2:
					if i==2:
						raid.quiet = not raid.quiet
					else:
						car.workshop.next_getaway(job,ops.fleet(auction.owned))
					get_viewport().set_input_as_handled()
					return
				command = str(i+11 if page==1 and frontier_open else i+4*page)
		if command=="":
			return
	elif index>=0 and result!="" and event.is_action_pressed("night_jobs"):
		command = "close" if index==10 and race.personal else "board"
	else:
		return
	get_viewport().set_input_as_handled()

func _cleanup() -> void:
	if launch:
		launch.leave(self)
		launch = null
	duel = null
	weave = null
	traffic.course_closed = false
	race.clear()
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
	board.preview(-1,0)
	if index<0:
		origin = job._pose(car,car.rotation.y)
		on_foot = [] if job.transfer.seated else job._pose(job.player,job.player.get_node("Runner").rotation.y)
	_cleanup()
	index = choice
	if choice in RADIO_JOBS:
		radio_cursor = RADIO_JOBS.find(choice)
	illicit = index in [6,8,9,10,13,14]
	meter = ""
	fraction = 0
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
	if index==10:
		race.setup(self)
	elif index==WEAVE:
		car.select_model(auction.selected)
		var net = job.convoy
		weave_session = net.session if net.peer and net.peer.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED else 0
		weave = Weave.new()
		weave.setup(self)
	elif index==LAUNCH:
		car.select_model(auction.selected)
		launch = preload("res://activities/Launch400.gd").new()
		launch.setup(self)
	elif index==PULSE:
		car.select_model(auction.selected)
		duel = preload("res://activities/SignalBreak.gd").new()
		duel.setup(self)
	elif index>=11:
		car.select_model(auction.selected)
		frontier.setup(self)
	else:
		car.select_model(car.workshop.getaway if index>=8 else auction.selected)
		job.story._seat(START[index],-PI/2 if index>=8 else 0)
	car.freeze = true
	car.nitro = 1
	car.nitro_depleted = false
	job.transfer.notice.emit("")
	if index in [8,9]:
		raid.setup(self)
	elif index==0:
		_radio_gate()
	elif index==2:
		job.police.life.race_closure(true)
		_arch(Vector3(60,0,-263),10,MINT,"DRIFT",0)
		_arch(Vector3(185,0,-305),10,GOLD,"FINISH",PI/2)
	elif index==3:
		_arch(Vector3(55,0,-2170),10,GOLD,"180 km/h",0)
	elif index==4:
		_arch(Vector3(57,0,-240),6,MINT,"PICKUP",0)
		_waiting_client(Vector3(52,0.1,-240))
	elif index==5:
		_arch(Vector3(325,0,-1510),10,MINT,"SURVEY END",0)
	elif index==7:
		_arch(Vector3(52.5,0,-730),4.85,MINT,"CLINIC",0)
		_arch(Vector3(57.5,0,-730),4.85,GOLD,"BROKER",0)

func _leave() -> void:
	if page==4:
		page = prior_page
	if page in [5,6,7]:
		page = 0
	auction.close()
	board.preview(-1,0)
	if index>=0:
		_cleanup()
		car.select_model(auction.selected)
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

func city_pay(id: int, broker := false) -> int:
	var base: int = BUYER_PAY if id==7 and broker else PAY[id]
	return base+(100 if race.league.owns(1) else 0)

func _finish(success: bool, reason: String) -> void:
	if not running():
		return
	car.park()
	car.freeze = true
	result = "TRANSMISSION COMPLETE" if success else "SIGNAL LOST"
	if index>=4:
		result = "JOB COMPLETE" if success else "JOB FAILED"
	summary = reason
	_cleanup()
	# Keep passing traffic off the parked car until the driver leaves the result screen.
	traffic.course_closed = index in [PULSE,WEAVE]
	job.transfer.controls.challenge = "countdown"
	if index==10:
		result = "RACE WON" if success else "RACE LOST"
		summary += "\n"+race.settle(self,success)
		return
	if not success:
		return
	if index==WEAVE:
		var previous := weave_best
		weave_best = maxi(previous,points)
		var reward: String = job.save_reward(PAY[WEAVE] if previous==0 else 0,10 if previous==0 else 0)
		if reward.is_empty():
			weave_best = previous
			summary = "Save failed. Score and payout cancelled."
		else:
			job.convoy.submit_weave(points,weave_session)
			summary += "\nBest %d   /   %s" % [weave_best,reward if previous==0 else "Replay"]
		return
	var score := maxi(1,points+roundi((LIMITS[index]-time)*10))
	if index==PULSE:
		var old_best := pulse_best
		pulse_best = maxi(score,old_best)
		var receipt: String = job.save_reward(PAY[PULSE] if old_best==0 else 0,10 if old_best==0 else 0)
		if receipt.is_empty():
			pulse_best = old_best
			summary = "Save failed. Score and payout cancelled."
		else:
			summary += "\n%d pts   /   Best %d   /   %s" % [score,pulse_best,receipt if old_best==0 else "Replay"]
		return
	if index>=11:
		summary += "\n"+frontier.settle(self,score)
		return
	if index>=8:
		var id := index-8
		var old_score: int = raid.scores[id]
		raid.scores[id] = maxi(old_score,score)
		var cut: int = PAY[index]-(200 if raid.quiet else 0)
		var slip: String = job.save_reward(cut,15 if old_score==0 else 0)
		if slip.is_empty():
			raid.scores[id] = old_score
			summary = "Save failed. Heist payout cancelled."
		else:
			summary += "\nYour cut   "+slip+"\nBest %d   /   B then D for auctions" % raid.scores[id]
		return
	if index>=4:
		var slot := index-4
		var previous: int = records[slot]
		records[slot] = maxi(score,previous)
		var cash_due := city_pay(index,illicit)
		var old_trust := trust
		if index==7:
			trust = maxi(0,trust-1) if illicit else 2
		elif not illicit:
			trust = mini(2,trust+1)
		var payout: String = job.save_reward(cash_due,10 if previous==0 else 0)
		if payout.is_empty():
			trust = old_trust
			records[slot] = previous
			summary = "Save failed. Score and payout cancelled."
			return
		var crew := "H at Heat 2   •   Ghost Convoy ready" if trust==2 else "Crew trust   %d / 2" % trust
		summary += "\n"+payout+"\n%d pts    /    Best %d    /    %s" % [score,records[slot],crew]
		return
	var old: int = best[index]
	var cash: int = PAY[index] if old==0 else 0
	var rep := 10 if old==0 else 0
	best[index] = maxi(score,old)
	var receipt: String = job.save_reward(cash,rep)
	if receipt.is_empty():
		best[index] = old
		summary = "Save failed. Score and payout cancelled."
		return
	summary += "\n%d pts     /     Best %d" % [score,best[index]]
	if cash:
		summary += "     /     %s     /     %s unlocked" % [receipt,radio.PARTS[index]]
	elif score>old:
		summary += "     /     New record"

func caught() -> void:
	if index==3:
		_finish(false,"Police stopped the broadcast.")
	elif index>=4:
		_finish(false,job.police.banner.text.replace("\n","   /   "))

func tick(dt: float) -> void:
	radio.mix_tracks(self,dt)
	var action := command
	command = ""
	if action=="defend" and calls.zone>=0 and calls.sent<0 and calls.can_race(self) and car.linear_velocity.length()<0.5:
		race.crew = calls.zone
		race.ride = auction.selected
		race.bet = 0
		if race.enter(self,true):
			_start(10)
		else:
			job.transfer.notice.emit(race.message)
	elif action in ["close","board"]:
		var back_to_race := action=="board" and index==10
		_leave()
		menu = action=="board"
		if back_to_race:
			page = 5
	elif action=="race" and menu and page==5 and job.story.at_garage():
		if race.enter(self):
			_start(10)
	elif action=="forfeit" and index==10:
		countdown = 0
		_finish(false,"You withdrew.")
	elif action=="watch" and grid_action()=="watch":
		job.transfer.controls._pause(true)
		job.get_parent().get_node("DriveSettings").convoy.watch()
		return
	elif action in ["queue","pair"] and action==grid_action():
		# Recheck at the physics boundary. A disconnect must not launch a solo race.
		if action=="pair":
			job.convoy.grid.start_pair()
		else:
			page = 0
			_start(LAUNCH)
	elif action=="open" and can_open():
		frontier_open = false
		menu = true
	elif action.is_valid_int() and (index>=0 or (menu and job.story.at_garage())):
		_start(int(action))
	if menu and not job.story.at_garage():
		_leave()
	calls.tick(self,dt)
	if not busy():
		return
	if menu:
		auction.tick(job,dt)
		if page==7:
			var id := race.league.choice
			var loan: int = ops.loan[id]
			if loan>=0:
				board.preview(loan,dt,car.workshop.builds[loan],car.workshop.liveries[loan])
			else:
				board.preview(race.league.CARS[id],dt,[2,1,1,0,1,0])
		elif page==6:
			board.preview(-1,dt)
		elif page==5:
			board.preview(race.ride,dt,car.workshop.builds[race.ride],car.workshop.liveries[race.ride])
		elif page==4:
			board.preview(car.workshop.target,dt,car.workshop.draft,car.workshop.preview_livery)
		elif page==2:
			board.preview(car.workshop.getaway,dt,car.workshop.builds[car.workshop.getaway],car.workshop.liveries[car.workshop.getaway])
		else:
			board.preview(auction.lot,dt)
	job.transfer.controls.challenge = "night_wire" if running() else "countdown"
	if heist_live():
		job.transfer.controls.challenge = "heist"
	if launch:
		launch.tick(self,dt)
	elif menu or not running():
		car.park()
		if index>=0 and countdown>0:
			countdown = maxf(0,countdown-dt)
			if countdown==0:
				car.freeze = false
				if index in [1,6]:
					_spawn_van()
	else:
		time += dt
		ttl = maxf(0,ttl-dt)
		if time>=LIMITS[index]:
			_finish(false,"Time expired.")
		elif car.global_basis.y.y<0.3:
			_finish(false,"The car rolled.")
		else:
			match index:
				0: _radio()
				1: _tail(dt)
				2: _slide(dt)
				3: _blackout(dt)
				8,9: raid.tick(self,dt)
				10: race.tick(self,dt)
				PULSE: duel.tick(self,dt)
				WEAVE: weave.tick(self,dt)
				11,12,13,14,15: frontier.tick(self,dt)
				_: _contract(dt)
	board.visible = not job.story.mobile
	board.queue_redraw()

func weave_online() -> bool:
	return index==WEAVE and weave_session!=0 and job.convoy.peer!=null and weave_session==job.convoy.session

func status() -> String:
	if menu:
		return "NIGHT WIRE    /    JUNCTION GARAGE\nKSh %d     •     REP %d" % [job.ksh,job.reputation]
	if launch:
		return "A2 LAUNCH   /   400 m   /   "+("View" if pad_radio() else "Q")+" Leave\n"+(launch.line if countdown>0 else goal)
	var header := "%s    /    %.1f s    /    " % [TITLES[index].to_upper(),LIMITS[index]-time]
	header += race_control("Q twice to forfeit","View twice to forfeit","Tap Forfeit twice") if index==10 else "T Retry   Q Leave"
	if pad_radio():
		header = "%s    /    %.1f s    /    View Leave" % [TITLES[index].to_upper(),LIMITS[index]-time]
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

func _waiting_client(at: Vector3) -> void:
	var client := Node3D.new()
	gates.get_child(-1).add_child(client)
	client.global_position = at
	job.police.life.build_person(client,2)

func _contract(dt: float) -> void:
	var kmh: float = car.linear_velocity.length()*3.6
	var north: float = -car.position.z
	var x: float = car.position.x
	if not illicit and not job.police.patrols.is_empty():
		_finish(false,"The client cancelled when the sirens started.")
		return
	match index:
		4:
			var pickup := phase==0
			var stop := Vector3(57,0.64,-240) if pickup else Vector3(270,0.64,-308)
			var distance: float = car.position.distance_to(stop)
			progress = progress+dt if distance<6 and kmh<2 else 0.0
			meter = "BOARDING" if pickup else "DROPPING OFF"
			fraction = progress/2
			goal = "Stop at %s   /   %d m   /   Hold 2 s" % ["pickup" if pickup else "Soko",ceili(distance)]
			if not pickup and north<272 and crossing_busy():
				goal += "\nYield to pedestrians   /   Crossing in %d m" % ceili(275-north)
				meter = "STOP BEFORE THE CROSSING"
			elif not pickup and x<85:
				goal += "\nTurn right onto the bridge at the junction"
			if progress>=2:
				if pickup:
					phase = 1
					progress = 0
					gates.get_child(0).free()
					_arch(Vector3(270,0,-308),8,MINT,"SOKO",PI/2)
					_flash("Passenger aboard. Stay under 50 km/h.")
				else:
					_finish(true,"Last passenger home before the market closes.")
		5:
			var low := 55 if phase==0 else 85
			var northbound: bool = -car.linear_velocity.z>0.9*car.linear_velocity.length() and car.forward_speed()>0
			var valid := northbound and kmh>=low and kmh<=low+20 and x>=320 and x<330
			progress = maxf(0,progress+dt*(1.0 if valid else -0.5))
			fraction = progress/6
			meter = "SCANNING" if valid else "MATCH SPEED"
			if x<320 or x>=330:
				meter = "RETURN TO A2 NORTH"
			elif kmh>5 and not northbound:
				meter = "DRIVE NORTH"
			goal = "Survey %d / 2   •   %d–%d km/h   •   %.1f / 6 s\nStay northbound   /   %d m left" % [phase+1,low,low+20,progress,ceili(1510-north)]
			if north>=1510:
				_finish(false,"The survey ended before both scans were ready.")
			elif progress>=6:
				if phase==0:
					phase = 1
					progress = 0
					_flash("First scan saved. Accelerate to 85–105 km/h.")
				else:
					_finish(true,"Both road scans delivered to the highway crew.")
		6:
			if phase==0:
				if van.is_empty() or not van.body.visible:
					_finish(false,"Lost the marked vehicle.")
					return
				tag.text = "RELAY"
				tag.position = van.body.position+Vector3.UP*3.5
				var gap: float = car.position.z-van.body.position.z
				var side := absf(x-van.body.position.x)
				var linked := absf(gap)<7 and side>=2.6 and side<7 and x>=320 and x<330
				tag.modulate = MINT if linked else GOLD
				progress += dt if linked else 0.0
				meter = "COPYING   /   %.1f OF 4 s" % progress
				fraction = progress/4
				goal = "Match the relay in the other lane   /   %d m %s\nStay alongside for 4 s total" % [roundi(absf(gap)),"ahead" if gap>0 else "behind"]
				if progress>=4:
					progress = 0
					_begin_escape(2170,325)
				elif north>=1800:
					_finish(false,"The relay encrypted its feed at the tunnel.")
			else:
				if car.forward_speed()*3.6>=150 and -car.linear_velocity.z>=0.9*car.linear_velocity.length() and x>=320 and x<330:
					progress += dt
				fraction = progress/5
				meter = "SCRAMBLER   /   %.1f s" % minf(progress,5)
				goal = "Spend 5 s above 150 km/h before the tunnel exit\nGold gate   /   %d m" % ceili(2170-north)
				if north>=2170:
					var clear := progress>=5 and absf(x-325)<=5
					points = roundi(progress*30)
					_finish(clear,"The crew received the stolen feed." if clear else "Charge the scrambler and cross the gold gate.")
		7:
			if phase==0:
				meter = "CHOOSE A BUYER"
				fraction = (north-410)/320
				goal = "Left   Clinic %d + full trust   /   Right   Broker %d −1 trust\nPick a lane in %d m   •   Limit 110" % [city_pay(7),city_pay(7,true),ceili(730-north)]
				if north>=730:
					if x<50 or x>=60:
						_finish(false,"You missed both buyers.")
					elif x>=55:
						illicit = true
						_begin_escape(1650,55)
					else:
						phase = 1
						_arch(Vector3(52.5,0,-1060),5,MINT,"CLINIC",0)
						_waiting_client(Vector3(48,0.1,-1060))
			elif illicit:
				_escape_gate(1650,55,170)
			else:
				var distance: float = car.position.distance_to(Vector3(52.5,0.64,-1060))
				progress = progress+dt if distance<7 and kmh<2 else 0.0
				meter = "UNLOADING"
				fraction = progress/2
				goal = "Clinic   /   Stop in the left lane for 2 s   /   %d m" % ceili(distance)
				if progress>=2:
					_finish(true,"The clinic signed for the shipment.")
				elif north>1080:
					_finish(false,"You passed the clinic. Brake before the bridge.")

func crossing_busy() -> bool:
	var life = job.police.life
	for walker in life.walkers:
		if life._point(walker.body).distance_to(Vector2(60,275))<7.98:
			return true
	return false

func _begin_escape(finish: int, center: int) -> void:
	phase = 1
	tag.hide()
	_arch(Vector3(center,0,-finish),10,GOLD,"DROP",0)
	_flash("Dispatch traced you. Reach the gold gate!")
	if job.police.patrols.is_empty():
		var point := Vector2(car.position.x,-car.position.z)
		job.police._dispatch("Stolen cargo" if index==7 else "Signal theft",job.police.highway.lane_at(point),point)

func _escape_gate(finish: int, center: int, target: int) -> void:
	var speed: float = car.forward_speed()*3.6
	var distance: float = finish+car.position.z
	meter = "DROP   /   %d+ km/h" % target
	fraction = speed/target
	goal = "Cross the gold gate at %d+ km/h   /   %d m\nShift + W   Nitro" % [target,ceili(distance)]
	if distance<=0:
		var clear := speed>=target and absf(car.position.x-center)<=5
		points = roundi(speed)*2
		_finish(clear,"The broker collected the shipment." if clear else "Missed the gate or crossed too slowly.")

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
