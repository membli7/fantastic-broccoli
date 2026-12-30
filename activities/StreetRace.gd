extends RefCounted

const Driver = preload("res://activities/NightDriver.gd")
const ROUTES := ["A1   /   Bridge Sprint","A2   /   Tunnel Run","A1   /   Southbound"]
const LENGTH := [1350,2140,2830]
const GRID := [420,610,4020]
const CENTER := [55,325,65]
const PRIZE := [1,2,3]
const STAKES := [0,100,300,750,-1]
const FEES := [150,250,400]
var crew := 0
var bet := 0
var ride := 0
var free_roam := 0
var personal := false
var previous_getaway := 0
var times := [0,0,0]
var message := ""
var rival: Driver
var chase: Driver
var lights: Array[OmniLight3D] = []
var league := preload("res://activities/CrewLeague.gd").new()
var police_live := false
var forfeit := 0.0
var gate := 0
var rival_gate := 0
var previous: Array[Vector2] = []
var gate_winners: Array[int] = []
var gate_times: Array[int] = []
var prize_cash := 0
var direction := 1
var racers := []
var closing := false
const DRAG_CUT := 0.30

func cycle(w, i: int) -> void:
	message = ""
	if i==0:
		crew = (crew+1)%3
	elif i==1:
		for step in range(1,5):
			var id := (ride+step)%4
			if w.ops.fleet(w.auction.owned) & (1<<id):
				ride = id
				break
	elif i==2:
		bet = (bet+1)%STAKES.size()

func stake_text(w) -> String:
	var cash: int = STAKES[bet]
	if cash<0:
		return "Pink slip   /   "+w.car.MODELS[ride]
	return "KSh %d" % cash if cash else "Free entry"

func winnings(w) -> int:
	if STAKES[bet]<0:
		var id: int = PRIZE[crew]
		return w.auction.OPEN[id] if w.auction.owned & (1<<id) else 0
	return FEES[crew]+STAKES[bet]+(100 if league.owns(0) else 0)

func enter(w, response := false) -> bool:
	var sale = w.auction
	var cash: int = STAKES[bet]
	if w.calls.sent>=0 and (w.calls.zone==crew or w.calls.sent==league.partner):
		message = "Driver or district busy defending. Pick another or wait outside."
		return false
	if w.ops.away(league.partner) or w.ops.route.has(crew):
		message = "Takeover underway. Pick another driver or district."
		return false
	var fleet: int = w.ops.fleet(sale.owned)
	if not (fleet & (1<<ride)):
		message = "Car on loan. Select another car."
		return false
	if cash>w.job.ksh:
		message = "Insufficient cash. Choose a smaller wager."
		return false
	if cash<0 and fleet==(1<<ride):
		message = "Last car protected. Choose cash or free entry."
		return false
	# Reserve the stake before launch. Reloading or abandoning cannot refund it.
	prize_cash = winnings(w)
	var previous_call: Dictionary = w.calls.record()
	league.defending = (response or league.partner>=0) and league.owns(crew)
	if league.defending:
		if w.calls.zone==crew:
			w.calls.reset_call()
		league.territory &= ~(1<<crew)
	var original: int = sale.selected
	previous_getaway = w.car.workshop.getaway
	if cash<0:
		sale.owned &= ~(1<<ride)
		if original==ride:
			for id in 4:
				if w.ops.fleet(sale.owned) & (1<<id):
					sale.selected = id
					break
		if previous_getaway==ride:
			w.car.workshop.getaway = sale.selected
	else:
		w.job.ksh -= cash
	if not w.job.checkpoint():
		w.calls.restore(previous_call)
		if league.defending:
			league.territory |= 1<<crew
		sale.owned |= 1<<ride
		sale.selected = original
		w.car.workshop.getaway = previous_getaway
		w.job.ksh += maxi(0,cash)
		message = "Save failed. No stake taken."
		return false
	free_roam = original
	personal = response
	message = ""
	return true

func settle(w, won: bool) -> String:
	var sale = w.auction
	var cash: int = STAKES[bet]
	if not won:
		var loss := stake_text(w)+" forfeited" if cash else "No entry fee lost"
		if league.defending:
			w.calls.clocks[crew] = 0.0
			loss += "   /   "+league.ZONES[crew]+" reclaimed by rivals"
		ride = sale.selected
		bet = 0
		return loss
	var saved := [sale.owned,sale.selected,w.car.workshop.getaway,times[crew]]
	var ms := maxi(1,roundi(w.time*1000))
	if not times[crew] or ms<times[crew]:
		times[crew] = ms
	var prize := ""
	if cash<0:
		sale.owned |= (1<<ride)|(1<<PRIZE[crew])
		sale.selected = free_roam
		w.car.workshop.getaway = previous_getaway
		prize = "Won "+w.car.MODELS[PRIZE[crew]] if not prize_cash else "Duplicate prize sold"
	elif cash>0:
		w.job.ksh += cash
		prize = "Stake returned   /   "
	if league.partner>=0 or league.defending:
		league.territory |= 1<<crew
	var receipt: String = w.job.save_reward(prize_cash,10)
	bet = 0
	if receipt=="":
		if league.partner>=0 or league.defending:
			league.territory &= ~(1<<crew)
		sale.owned = saved[0]
		sale.selected = saved[1]
		w.car.workshop.getaway = saved[2]
		times[crew] = saved[3]
		w.job.ksh -= maxi(0,cash)
		ride = sale.selected
		return "Save failed. Winnings were not recorded."
	if cash<0 and not prize_cash:
		receipt = "+10 REP"
	var record_text := "Best %.2f s" % (times[crew]/1000.0)
	if personal:
		record_text = league.ZONES[crew]+" defended   /   "+record_text
	return prize+("   " if cash<0 else "")+receipt+"\n"+record_text

func make_driver(w, road: Curve2D, id: int, model: int, at: Vector3, yaw: float) -> Driver:
	var driver := Driver.new(w.job.district,road,id,at.x,false,model==0)
	driver.body.supra = true
	driver.body.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	driver.highway_mode(true)
	driver.body.select_model(model)
	driver.body.spec.acceleration = [6.4,7.6,8.5][id]
	driver.body.spec.speed_limit = [59.0,67.0,78.0][id]
	driver.tag.visibility_range_end = 160
	driver.place(at,yaw)
	driver.body.freeze = true
	return driver

func setup(w) -> void:
	direction = -1 if crew==2 else 1
	var yaw := PI if direction<0 else 0.0
	var mid: float = CENTER[crew]
	var grid: float = GRID[crew]
	w.car.select_model(ride)
	var stagger := 10*direction if league.partner>=0 and league.lead else 0
	w.job.story._seat(Vector3(mid-2.5*direction,0.64,-grid+stagger),yaw)
	var road = w.job.police.highway.lane_at(Vector2(mid,grid))
	rival = make_driver(w,road,crew,PRIZE[crew],Vector3(mid+2.5*direction,0.64,-grid),yaw)
	if league.partner>=0:
		league.setup(w,self,road,yaw)
	racers = [w.car,rival.body]
	if league.mate:
		racers.append(league.mate.body)
		racers.append(league.wing.body)
	gate = 0
	rival_gate = 0
	gate_winners.clear()
	gate_times.clear()
	previous.resize(racers.size())
	_remember()
	police_live = false
	forfeit = 0
	for i in 3:
		w._arch(Vector3(mid,0,-grid-direction*split(i)),10,w.GOLD if i==2 else w.MINT,"FINISH" if i==2 else "SPLIT "+str(i+1),yaw)

func split(i: int) -> float:
	return LENGTH[crew]*(i+1)/3.0

func clear() -> void:
	for body in racers:
		body.drag_cut = 0.0
	racers.clear()
	closing = false
	league.clear()
	if chase:
		chase.body.queue_free()
		chase = null
	lights.clear()
	if rival:
		rival.body.queue_free()
		rival = null

func _raid(w) -> void:
	var police = w.job.police
	var point := Vector2(w.car.position.x,-w.car.position.z)
	if police.patrols.is_empty():
		police._dispatch("Street racing",rival.path,point)
	if police.patrols.is_empty():
		return
	police_live = true
	w._flash("Raid! Both crews are marked." if league.mate else "Raid! Both cars are marked.")
	var pos: Vector3 = rival.body.position
	for i in 10:
		var at := pos+Vector3.BACK*direction*(32+i*7)
		if league.mate and (at.distance_to(league.mate.body.position)<10 or at.distance_to(league.wing.body.position)<10):
			continue
		if at.distance_to(w.car.position)<12 or at.distance_to(police.patrols[0].body.position)<10 or not w.traffic.clear_at(at,9):
			continue
		chase = Driver.new(w.job.district,rival.path,0,0,true)
		chase.pursuit_target = rival.body
		chase.place(at,PI if direction<0 else 0.0)
		chase.highway_mode(true)
		chase.body.linear_velocity = rival.body.linear_velocity
		chase.seen = pos
		chase.tag.text = "POLICE   /   "+Driver.CREWS[crew]
		police.equip_unit(chase,lights)
		break

func drive_ai(w, driver: Driver, distance: float, boost_at: float, push := false) -> void:
	var body := driver.body
	var lane := driver.side
	body.freeze = false
	var mid: float = CENTER[crew]
	var speed: float = body.forward_speed()
	var target: float = body.spec.speed_limit
	var alternate := 2*mid-lane
	var center_open := true
	var blocked := false
	var open := true
	for other in w.traffic.hazards:
		if not is_instance_valid(other) or other==body or not other is RigidBody3D:
			continue
		var gap: float = (body.position.z-other.position.z)*direction
		if gap> -9 and gap<maxf(20,speed*1.5) and absf(other.position.x-mid)<2.1:
			center_open = false
		if gap>0 and gap<maxf(14,speed*1.3) and absf(other.position.x-lane)<2.15:
			blocked = true
		if gap> -10 and gap<maxf(18,speed) and absf(other.position.x-alternate)<2.15:
			open = false
	for v in w.traffic.fleet:
		var gap: float = (body.position.z-v.body.position.z)*direction
		if gap> -9 and gap<maxf(20,speed*1.5) and absf(v.body.position.x-mid)<2.1:
			center_open = false
		if gap>0 and gap<maxf(18,speed*1.7) and absf(v.body.position.x-lane)<2.3:
			blocked = true
			target = minf(target,maxf(8,-v.body.linear_velocity.z*direction+0.45*(gap-10)))
		if gap> -9 and gap<maxf(23,speed*1.3) and absf(v.body.position.x-alternate)<2.3:
			open = false
	if blocked and open and absf(lane-body.position.x)<1:
		lane = alternate
		driver.side = lane
		target = body.spec.speed_limit
	var aim := lane
	if center_open and (blocked or (speed>38 and crew>0)):
		aim = mid
		target = body.spec.speed_limit
	var steer := (clampf(aim-body.position.x,-2,2)*0.036-body.linear_velocity.x*0.027)*direction+body.angular_velocity.y*0.19
	var boost: bool = (push or distance>LENGTH[crew]*boost_at) and target>speed
	body.drive(steer,clampf((target-speed)*0.6,-1,1),false,boost)

# Night Stakes runs along straight highway lanes. Sample the strongest wake
# only, with the same rules for the player, teammate and both opponents.
func _draft(body,dt: float) -> void:
	var speed: float = -body.linear_velocity.z*direction
	if speed<=20 or body.freeze or body.global_basis.z.z*direction<0.96 or body.contacts<2:
		body.drag_cut = 0.0
		return
	var strength := 0.0
	var danger := false
	for lead in racers:
		if lead==body or lead.freeze or lead.global_basis.z.z*direction<0.96:
			continue
		var delta: Vector3 = lead.global_position-body.global_position
		var gap := -delta.z*direction
		var side := absf(delta.x)
		if gap<=0 or gap>=45 or side>=2.0 or absf(delta.y)>1.5:
			continue
		var pace: float = -lead.linear_velocity.z*direction
		if gap<9 or gap-5.0<(speed-pace)*1.25:
			danger = true
			break
		var wake := smoothstep(9,14,gap)*(1.0-smoothstep(20,45,gap))
		wake *= 1.0-smoothstep(0.35,2.0,side)
		strength = maxf(strength,wake*smoothstep(20,32,minf(speed,pace)))
	if body==racers[0]:
		closing = danger
	if danger or body._pedal<0 or body._brake:
		body.drag_cut = 0.0
	else:
		body.drag_cut = move_toward(body.drag_cut,strength*DRAG_CUT,dt*0.8)

func tick(w, dt: float) -> void:
	closing = false
	for body in racers:
		_draft(body,dt)
	forfeit = maxf(0,forfeit-dt)
	var you: float = (-w.car.position.z-GRID[crew])*direction
	var them: float = (-rival.body.position.z-GRID[crew])*direction
	drive_ai(w,rival,them,[0.68,0.31,0.045][crew])
	var leader := maxf(you,them)
	if league.mate:
		for racer in [league.mate,league.wing]:
			leader = maxf(leader,(-racer.body.position.z-GRID[crew])*direction)
	if not police_live and leader>=LENGTH[crew]*0.42:
		_raid(w)
	if chase:
		var seen := chase.look(rival.body.position+Vector3.UP*0.45,rival.body)
		chase.signals(dt,w.time,1,rival.body,w.car.reduced_effects)
		lights[0].visible = chase.flash_side==-1
		lights[1].visible = chase.flash_side==1
		chase.tick(dt,true,seen,w.time)
	w.fraction = you/LENGTH[crew]
	w.meter = ("1ST" if you>=them else "2ND")+"   /   %d m %s" % [roundi(absf(you-them)),"ahead" if you>=them else "behind"]
	w.goal = "%s   /   %d m to %s" % [Driver.CREWS[crew],ceili(split(gate)-you),"finish" if gate==2 else "split "+str(gate+1)]
	if forfeit>0:
		w.goal = "Press %s again to forfeit this race" % w.race_control("Q","View","Forfeit")
	var yours := INF
	if you>=split(gate):
		yours = crossing(0,split(gate),you)
		if yours==INF:
			w._finish(false,"Missed the marked gate.")
			return
		gate += 1
	if league.mate:
		league.tick(w,self,dt,you,them,yours)
		_remember()
		return
	var theirs := INF
	if them>=split(rival_gate):
		theirs = crossing(1,split(rival_gate),them)
		if theirs==INF:
			w._finish(true,Driver.CREWS[crew]+" missed a gate.")
			return
		rival_gate += 1
	# A trailing car can cross an earlier gate during the same tick.
	var scored := gate_winners.size()
	if gate<=scored:
		yours = INF
	if rival_gate<=scored:
		theirs = INF
	if minf(yours,theirs)<INF:
		record_gate(0 if yours<=theirs else 1,w.time,dt,minf(yours,theirs))
	if gate==3 or rival_gate==3:
		var win := yours<=theirs
		w.time -= dt*(1.0-minf(yours,theirs))
		var verdict: String = "First across the line   /   %.3f s" % w.time if win else Driver.CREWS[crew]+" took the flag."
		if gate==3 and rival_gate==3:
			verdict += "   /   Photo finish %.1f ms" % (absf(yours-theirs)*dt*1000)
		w._finish(win,verdict)
		return
	_remember()

func _remember() -> void:
	for i in racers.size():
		var pos: Vector3 = racers[i].position
		previous[i] = Vector2(pos.x,(-pos.z-GRID[crew])*direction)

# Intersect the swept car centre with the plane of the arch in race coordinates.
func crossing(i: int, line: float, distance: float) -> float:
	var start := previous[i]
	if start.y>=line or distance<line:
		return INF
	var fraction := inverse_lerp(start.y,distance,line)
	var x := lerpf(start.x,racers[i].position.x,fraction)
	return fraction if absf(x-CENTER[crew])<=5.0 else INF

func record_gate(first: int, time: float, dt: float, fraction: float) -> void:
	gate_winners.append(first)
	gate_times.append(roundi(1000*(time-dt*(1.0-fraction))))
