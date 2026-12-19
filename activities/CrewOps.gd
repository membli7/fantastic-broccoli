extends RefCounted

const COST := [200,400,650]
const DURATION := 48.0
const FIT := [[4,1,2],[6,0,0],[0,6,0],[1,2,6]]
var level := [0,0,0]
var loan := [-1,-1,-1]
var route := [-1,-1,-1]
var left := [0.0,0.0,0.0]
var results := [0,0,0]
var reports := ["","",""]
var target := 0
var notice := ""
var retry := 0.0

func record() -> Dictionary:
	return {"level":level.duplicate(),"loan":loan.duplicate(),"route":route.duplicate(),
		"left":left.duplicate(),"results":results.duplicate(),"reports":reports.duplicate()}

func restore(data: Dictionary) -> void:
	if data.is_empty():
		return
	for i in 3:
		level[i] = int(data.level[i])
		loan[i] = int(data.loan[i])
		route[i] = int(data.route[i])
		left[i] = float(data.left[i])
		results[i] = int(data.results[i])
		reports[i] = data.reports[i]

func fleet(owned: int) -> int:
	for id in loan:
		if id>=0:
			owned &= ~(1<<id)
	return owned

func away(id: int) -> bool:
	return id>=0 and route[id]>=0

func odds(w, id: int, zone: int, attack := false) -> int:
	var chance: int = w.calls.CHANCE[id][zone]+4*level[id]
	var car: int = loan[id]
	if car>=0:
		chance += FIT[car][zone]+2*w.car.workshop.builds[car][3]
	return mini(95,chance-(10 if attack else 0))

func change(w, id: int, action: int) -> void:
	var league = w.race.league
	if id<0 or not (league.roster & (1<<id)):
		notice = "Recruit this driver first."
		return
	if away(id) or w.calls.sent==id:
		notice = "Driver is on a run."
		return
	if action==3:
		target = (target+1)%3
		notice = ""
		return
	var old := record()
	var cash: int = w.job.ksh
	var getaway: int = w.car.workshop.getaway
	var ride: int = w.race.ride
	var partner: int = league.partner
	match action:
		1:
			var n: int = level[id]
			if n>=COST.size():
				notice = "Training complete."
				return
			if cash<COST[n]:
				notice = "Need KSh %d more." % (COST[n]-cash)
				return
			w.job.ksh -= COST[n]
			level[id] += 1
			notice = "Training saved   /   Level %d" % level[id]
		2:
			var previous: int = loan[id]
			for step in range(1,6):
				var car := (previous+1+step)%5-1
				if car<0 or (car!=w.auction.selected and fleet(w.auction.owned)&(1<<car)):
					loan[id] = car
					break
			if previous==loan[id]:
				notice = "No spare car. Buy one or return a loan."
				return
			notice = "Loan returned." if loan[id]<0 else "Car assigned. Cycle back to return it."
			if loan[id]==getaway:
				w.car.workshop.getaway = w.auction.selected
				notice = "Assigned. Getaway switched to your current car."
			if loan[id]==w.race.ride:
				w.race.ride = w.auction.selected
		4:
			if league.owns(target) or route.has(target):
				notice = "Already held or targeted. Choose another district."
				return
			route[id] = target
			left[id] = DURATION
			results[id] = 0
			for gate in 3:
				if randi_range(0,99)<odds(w,id,target,true):
					results[id] |= 1<<gate
			if partner==id:
				league.partner = -1
			notice = "Sent to "+league.ZONES[target]+(". Race mode is solo." if partner==id else ".")
		_:
			return
	if not w.job.checkpoint():
		restore(old)
		w.job.ksh = cash
		w.car.workshop.getaway = getaway
		w.race.ride = ride
		league.partner = partner
		notice = "Save failed. No change."

func score(id: int, gates: int) -> int:
	var points := 0
	for i in gates:
		if results[id] & (1<<i):
			points += 1
	return points

func status(w, id: int) -> String:
	var gates := clampi(floori((DURATION-left[id])/16.0),0,3)
	var points := score(id,gates)
	return "%s   %d–%d   %ds" % [w.race.league.ZONES[route[id]],points,gates-points,ceili(left[id])]

func advance(w, dt: float) -> void:
	retry = maxf(0,retry-dt)
	if retry>0:
		return
	var league = w.race.league
	var finished := PackedStringArray()
	for i in 3:
		if not away(i):
			continue
		left[i] = maxf(0,left[i]-dt)
		if left[i]>0:
			continue
		var old := record()
		var original: int = league.territory
		var zone: int = route[i]
		var clock: float = w.calls.clocks[zone]
		var points := score(i,3)
		if points>=2:
			league.territory |= 1<<zone
			w.calls.clocks[zone] = 0.0
		reports[i] = "%s %s   %d–%d" % [league.ZONES[zone],"taken" if points>=2 else "failed",points,3-points]
		route[i] = -1
		if not w.job.checkpoint():
			restore(old)
			league.territory = original
			w.calls.clocks[zone] = clock
			retry = 3
			finished.append("Save failed. Retrying.")
			break
		finished.append(league.NAMES[i]+"   /   "+reports[i])
	if not finished.is_empty():
		w.calls._say("\n".join(finished))
