extends RefCounted

# Each highway leg has a city approach and an upland sector.
const NAMES := ["Ridge","Eastbank","Skyline","Afterglow"]
const RIVALS := ["REDLINE","PHANTOM","KINGSWAY","REDLINE"]
const NORTH := [480,500,2330,2350]
const X := [55,325,55,325]
const WAVE := [0,1,0,1,1,0]
var crown_ms := 0
var held := 0

var dispute := -1
var remaining := 0
var clears := 0
var scores := [0,0,0,0]
var previous := Vector3.ZERO
var initial_hits := 0
var overdrive := false
var mirrored := false

func unlocked() -> bool:
	return crown_ms>0 or (held==15 and dispute<0)

func record() -> Dictionary:
	return {"crown_ms":crown_ms,"held":held,"dispute":dispute,"remaining":remaining,"clears":clears,"scores":scores.duplicate()}

func restore(data: Dictionary) -> void:
	if data.is_empty():
		return
	crown_ms = int(data.get("crown_ms",0))
	held = int(data.held)
	dispute = int(data.dispute)
	remaining = int(data.remaining)
	clears = int(data.clears)
	for i in 4:
		scores[i] = int(data.scores[i])

func owner(i: int) -> String:
	if dispute==i:
		return "DISPUTED"
	return "OUR CREW" if held & (1<<i) else RIVALS[i]

func bonus() -> int:
	var total := 0
	for i in 4:
		if i!=dispute and held & (1<<i):
			total += 50
	return total

func settle(w,score: int) -> String:
	var i: int = w.index-11
	if i==4:
		var previous_ms := crown_ms
		var elapsed := maxi(1,roundi(w.time*1000))
		crown_ms = mini(elapsed,crown_ms) if crown_ms else elapsed
		var medal := "Gold" if elapsed<=165000 else "Silver" if elapsed<=200000 else "Bronze"
		var purse := 2500 if elapsed<=165000 else 2000 if elapsed<=200000 else 1500
		var slip: String = w.job.save_reward(purse,40 if previous_ms==0 else 0)
		if slip=="":
			crown_ms = previous_ms
			return "Save failed. No time or prize recorded."
		return "%s    %.2f s    /    Best %.2f s\n%s" % [medal,elapsed/1000.0,crown_ms/1000.0,slip]
	var before := record()
	var first: bool = scores[i]==0
	var defence := dispute==i
	var reward: int = w.PAY[w.index]+bonus()+(250 if defence else 0)
	if i==3 and overdrive:
		reward += 350
	var report: String = NAMES[i]+(" defended" if defence else " secured")
	held |= 1<<i
	scores[i] = maxi(score,scores[i])
	clears += 1
	if defence:
		dispute = -1
		remaining = 0
	elif dispute>=0:
		remaining -= 1
		if remaining==0:
			held &= ~(1<<dispute)
			report += "   /   Lost "+NAMES[dispute]
			dispute = -1
	elif clears%2==0:
		for step in range(1,4):
			var rival := (i+step)%4
			if held & (1<<rival):
				dispute = rival
				remaining = 2
				report += "   /   Defend "+NAMES[rival]
				break
	var receipt: String = w.job.save_reward(reward,15 if first else 0)
	if receipt=="":
		restore(before)
		return "Save failed. No territory or payment changed."
	if held==15 and dispute<0:
		report = "All sectors secure! Press 6 on the territory board."
	return report+"\n"+receipt+"   /   Best %d" % scores[i]

func setup(w) -> void:
	var i: int = w.index-11
	if i==4:
		w.job.story._seat(Vector3(55,0.64,-480),0)
		for gate in [Vector3(55,0,-2300),Vector3(55,0,-4310),Vector3(335,0,-4310),Vector3(335,0,-2300),Vector3(335,0,-480)]:
			w._arch(gate,10,w.GOLD if gate.z==-480 else w.MINT,"CROWN",PI if gate.x>300 else 0)
		return
	w.job.story._seat(Vector3(X[i],0.64,-NORTH[i]),0)
	previous = w.car.position
	initial_hits = w.car.impact_total
	overdrive = false
	mirrored = dispute==i
	if i==0:
		for z in [780,1210]:
			w._arch(Vector3(55,0,-z),9,w.MINT,"TRANSFER",0)
	elif i==1:
		for j in 3:
			w._arch(Vector3(325,0,-820-j*280),9,w.MINT,band(j),0)
	elif i==2:
		for j in 6:
			w._arch(Vector3(lane(j),0,-2590-j*235),4.8,w.GOLD,str(j+1),0)
	else:
		w._arch(Vector3(322.5,0,-3260),4.8,w.MINT,"COAST",0)
		w._arch(Vector3(327.5,0,-3260),4.8,w.GOLD,"SURGE +350",0)
		w._arch(Vector3(325,0,-3960),9,w.GOLD,"EXIT",0)

func lane(j: int) -> float:
	return 52.5 if (WAVE[j]==0)!=mirrored else 57.5

func band(j: int) -> String:
	var low: int = [80,135,95][j]
	return "%d–%d km/h" % [low,low+30]

func tick(w,dt: float) -> void:
	var pos: Vector3 = w.car.position
	var start := previous
	previous = pos
	var north := -pos.z
	var speed: float = w.car.forward_speed()*3.6
	var j: int = w.phase
	var police = w.job.police
	var i: int = w.index-11
	if i==4:
		_circuit(w,pos,start)
		return
	if i<2 and not police.patrols.is_empty():
		w._finish(false,"The client cancelled after a traffic incident.")
		return
	if i==0:
		var stop := 780 if j==0 else 1210
		var damage: int = w.car.impact_total-initial_hits
		if damage>8:
			w._finish(false,"The glass cracked. Keep impact damage at 8 or below.")
			return
		var gap := pos.distance_to(Vector3(55,0.64,-stop))
		w.progress = w.progress+dt if gap<6 and w.car.linear_velocity.length()<0.6 else 0.0
		w.meter = "FRAGILE    /    %d wear left" % (8-damage)
		w.fraction = w.progress/1.5
		w.goal = "Stop %d / 2   •   %d m   •   Hold 1.5 s" % [j+1,roundi(gap)]
		if w.progress>=1.5:
			if j==1:
				w._finish(true,"Both crates delivered intact.")
			else:
				w.phase = 1
				w.progress = 0
				w.gates.get_child(0).free()
		return
	if i==3:
		if j==0 and north>2420:
			var point := Vector2(pos.x,north)
			if police.patrols.is_empty():
				police._dispatch("Blackout run",police.highway.lane_at(point),point)
			if not police.patrols.is_empty():
				w.phase = 1
				police.pressure = police.BACKUP_AT
		if w.phase==1 and north>=3260:
			w.phase = 2
			w.job.story.night.switch_off(true)
			overdrive = pos.x>325 and pos.x<330
			if overdrive:
				w.car.nitro = 1
				w.car.nitro_depleted = false
			w._flash("Surge! Burn nitro for 2 s." if overdrive else "Blackout! Release throttle for 2 s.")
		if w.phase==2 and north>=3260 and north<3960:
			var charging: bool = w.car.boosting if overdrive else absf(w.car._pedal)<0.01 and not w.car.boosting
			w.progress = w.progress+dt if charging and speed>90 and absf(pos.x-325)<=5 else 0.0
			if w.progress>=2:
				w.phase = 3
		w.meter = ["GET MOVING","SHAKE THE PATROL","COAST ABOVE 90","SPRINT TO THE EXIT"][w.phase]
		w.fraction = 1.0 if w.phase==3 else w.progress/2.0
		w.goal = "A2 north   /   %d m to tunnel exit   /   Exit at 160+ km/h" % maxi(0,ceili(3960-north))
		var required := 210 if overdrive else 160
		if w.phase<2:
			w.goal = "Tunnel in %d m   /   Left coast   •   Right nitro +KSh 350" % ceili(3260-north)
		elif overdrive:
			w.goal = "Surge   /   Hold nitro 2 s   •   Exit at 210+ km/h"
			w.meter = "BURN NITRO" if w.phase==2 else "SURGE CHARGED"
		if north>=3960:
			var ok: bool = w.phase==3 and speed>=required and absf(pos.x-325)<=5 and pos.z<start.z
			var success := "Surge delivered   /   +KSh 350" if overdrive else "Power restored."
			w._finish(ok,success if ok else "Charge for 2 s and exit above %d km/h." % required)
		return
	var line := 820+j*280 if i==1 else 2590+j*235
	var x := 325.0 if i==1 else lane(j)
	var count := 3 if i==1 else 6
	w.meter = band(j) if i==1 else ("LEFT" if x<55 else "RIGHT")
	w.fraction = float(j)/count
	w.goal = "Gate %d / %d   •   %d m   •   " % [j+1,count,maxi(0,ceili(line-north))]+w.meter
	if north<line:
		return
	var cross_x := lerpf(start.x,pos.x,inverse_lerp(start.z,pos.z,-line)) if start.z>pos.z else INF
	if absf(cross_x-x)>(4.5 if i==1 else 2.4) or speed<=0:
		w._finish(false,"Missed gate %d." % (j+1))
		return
	if i==1:
		var low: int = [80,135,95][j]
		if speed<low or speed>low+30:
			w._finish(false,"Recorded %d km/h. Target %s." % [roundi(speed),band(j)])
			return
	w.phase += 1
	w.points += 100
	w.gates.get_child(0).free()
	if w.phase==count:
		w._finish(true,"All gates cleared.")

func _circuit(w,pos: Vector3,start: Vector3) -> void:
	var gate: Node3D = w.gates.get_child(0)
	var sign_z := -1 if w.phase<2 else 1
	var gap := (gate.position.z-pos.z)*sign_z
	w.fraction = w.phase/5.0
	w.meter = "GOLD" if w.time<=165 else "SILVER" if w.time<=200 else "BRONZE"
	w.goal = "Gate %d / 5   •   %s   •   %d m" % [w.phase+1,"A1 NORTH" if sign_z<0 else "A2 SOUTH",maxi(0,ceili(gap))]
	if (w.phase==2 and pos.x<300) or (w.phase==1 and gap<500):
		w.goal = "North Turn   /   Right to A2 south   /   80 km/h"
	if gap>0 or (gate.position.z-start.z)*sign_z<=0:
		return
	var cross_x := lerpf(start.x,pos.x,inverse_lerp(start.z,pos.z,gate.position.z))
	if absf(cross_x-gate.position.x)>5:
		w._finish(false,"Missed gate %d. Keep left of the centre lines." % (w.phase+1))
		return
	gate.free()
	w.phase += 1
	if w.phase==5:
		w._finish(true,"Crown Circuit complete")
	else:
		w.car.nitro = 1
		w.car.nitro_depleted = false
		w._flash("Split %.2f s   /   Nitro refilled" % w.time)
