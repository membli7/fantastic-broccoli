extends RefCounted

const Driver = preload("res://activities/NightDriver.gd")
const NAMES := ["Zuri","Kamau","Amani"]
const FEES := [0,450,900]
const CARS := [1,2,3]
const STYLE := ["Quick launch • F grants 5 s of nitro","High grip • F restores both cars’ tyres","High top speed • F works within 140 m"]
const SKILL := ["5 s nitro","Tyre rescue","Long-range boost"]

const ZONES := ["Bridge","Soko","Junction"]
const PERKS := ["+100 KSh per cash race win","+100 KSh per City Job","Half-price repairs"]
const MINT := Color("5dfad5")
var roster := 0
var partner := -1
var lead := false
var choice := 0
var territory := 0
var notice := ""
var mate: Driver
var wing: Driver
var team_points := 0
var rival_points := 0
var scored := 0
var mate_points := 0
var boost_time := 0.0
var used := false
var defending := false
var previous := []

func reach() -> int:
	return 140 if partner==2 else 65

func owns(zone: int) -> bool:
	return (territory & (1<<zone))!=0

func write(data: Dictionary) -> void:
	data.roster = roster
	data.partner = partner
	data.territory = territory

func restore(data: Dictionary) -> void:
	roster = int(data.get("roster",0))
	partner = int(data.get("partner",-1))
	territory = int(data.get("territory",0))

func select_driver(job) -> bool:
	if choice>=0 and (job.jobs.ops.away(choice) or job.jobs.calls.sent==choice):
		notice = "Driver away. Choose another driver or solo."
		return false
	var old := partner
	var original := roster
	var cost := 0
	if choice>=0 and not (roster & (1<<choice)):
		cost = FEES[choice]
		if job.ksh<cost:
			notice = "Need KSh %d more" % (cost-job.ksh)
			return false
		roster |= 1<<choice
	partner = choice
	job.ksh -= cost
	if not job.checkpoint():
		partner = old
		roster = original
		job.ksh += cost
		notice = "Save failed. No change."
		return false
	return true

func setup(w, race, road: Curve2D, yaw: float) -> void:
	team_points = 0
	rival_points = 0
	scored = 0
	mate_points = 0
	used = false
	boost_time = 0
	previous = [-10.0,0.0,0.0,-10.0] if lead else [0.0,0.0,-10.0,-10.0]
	var mid: float = race.CENTER[race.crew]
	var z: float = -race.GRID[race.crew]+10*race.direction
	var loan: int = w.ops.loan[partner]
	var model: int = loan if loan>=0 else CARS[partner]
	mate = race.make_driver(w,road,partner,model,Vector3(mid-2.5*race.direction,0.64,-race.GRID[race.crew] if lead else z),yaw)
	mate.tag.text = NAMES[partner].to_upper()+"   /   CREW"
	mate.tag.modulate = MINT
	if loan>=0:
		mate.body.workshop.kits[loan] = w.car.workshop.kits[loan]
		mate.body.workshop.builds[loan] = w.car.workshop.builds[loan].duplicate()
		mate.body.race_rival = false
		mate.body.configure(0,w.car.upgrades)
		mate.body.apply_build()
		mate.body.spec.grip *= 1.08 if partner==1 else 1.0
	else:
		mate.body.spec.acceleration = [7.9,7.15,7.8][partner]
		mate.body.spec.speed_limit = [60,68,78][partner]
		mate.body.spec.grip = [1.1,1.24,1.14][partner]
		mate.body.get_node("Bodywork").style([2,1,1,0,1,0],mate.body.model)
	var training: int = w.ops.level[partner]
	mate.body.spec.acceleration *= 1.0+training*0.05
	mate.body.spec.grip *= 1.0+training*0.025
	wing = race.make_driver(w,road,race.crew,CARS[(race.crew+1)%3],Vector3(mid+2.5*race.direction,0.64,z),yaw)
	wing.tag.text += "   /   02"
	wing.body.spec.acceleration *= 1.04
	wing.body.get_node("Bodywork").style([[1,6,7][race.crew],2,1,0,0,0],wing.body.model)

func clear() -> void:
	for driver in [mate,wing]:
		if driver:
			driver.body.queue_free()
	mate = null
	wing = null

func call_boost(w) -> void:
	if not mate or used:
		return
	if mate.body.position.distance_to(w.car.position)>reach():
		w._flash("Get within %d m of %s" % [reach(),NAMES[partner]])
		return
	used = true
	boost_time = 5 if partner==0 else 3
	for body in [w.car,mate.body]:
		if partner==1:
			body.restore_tyres()
		body.nitro = 1
		body.nitro_depleted = false
	w._flash(NAMES[partner]+"   /   "+SKILL[partner]+"   /   Shift + W")

func tick(w, race, dt: float, you: float, them: float) -> void:
	boost_time = maxf(0,boost_time-dt)
	if partner==0 and boost_time>3:
		for body in [mate.body,w.car]:
			body.nitro = 1
			body.nitro_depleted = false
	var ally: float = (-mate.body.position.z-race.GRID[race.crew])*race.direction
	var enemy: float = (-wing.body.position.z-race.GRID[race.crew])*race.direction
	race.drive_ai(w,mate,ally,[0.015,0.38,0.69][partner],boost_time>0)
	race.drive_ai(w,wing,enemy,[0.38,0.045,0.52][race.crew])
	var distances := [you,them,ally,enemy]
	var bodies := [w.car,race.rival.body,mate.body,wing.body]
	# Compare interpolated crossing times so the physics order cannot decide a split.
	if scored<3:
		var first := -1
		var earliest := 2.0
		var line: float = race.split(scored)
		for i in 4:
			if distances[i]<line or previous[i]>=line or absf(bodies[i].position.x-race.CENTER[race.crew])>5:
				continue
			var fraction: float = (line-previous[i])/(distances[i]-previous[i])
			if fraction<earliest:
				earliest = fraction
				first = i
		if first>=0:
			scored += 1
			if first==2:
				mate_points += 1
			if first in [0,2]:
				team_points += 1
			else:
				rival_points += 1
			w._flash("%s scored gate %d" % [["You",Driver.CREWS[race.crew],NAMES[partner],"Rival wing"][first],scored])
	previous = distances
	w.meter = "CREW   %d  –  %d   %s" % [team_points,rival_points,Driver.CREWS[race.crew]]
	var gap := roundi(ally-you)
	w.goal += "\n%s  %+d m   /   " % [NAMES[partner],gap]+("Boost used" if used else "F   %s   /   %d m" % [SKILL[partner],reach()])
	if race.gate==3:
		var win := team_points>=2
		var outcome := "secured" if win else "lost"
		w._finish(win,"%s %s   /   %d – %d   /   %.2f s" % [ZONES[race.crew],outcome,team_points,rival_points,w.time])
