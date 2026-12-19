extends RefCounted

const RENT := [40,60,80]
const PERIOD := 60.0
const RESPONSE := 90.0
const RUN := 24.0
const CHANCE := [[75,53,46],[58,76,55],[61,64,79]]
var clocks := [0.0,0.0,0.0]
var next := randf_range(100,190)
var zone := -1
var remaining := 0.0
var sent := -1
var pick := -1
var rolls := [0,0,0]
var message := ""
var ttl := 0.0
var retry := 0.0
var panel := Label.new()

func setup(job) -> void:
	job.hud._badge(panel,Control.PRESET_TOP_RIGHT,Vector2(-24,282),15)
	panel.grow_vertical = Control.GROW_DIRECTION_END
	panel.custom_minimum_size.x = 210
	panel.hide()

func record() -> Dictionary:
	return {"clocks":clocks.duplicate(),"next":next,"zone":zone,"remaining":remaining,
		"sent":sent,"rolls":rolls.duplicate()}

func restore(data: Dictionary) -> void:
	if data.is_empty():
		return
	clocks = data.clocks.duplicate()
	next = data.next
	zone = int(data.zone)
	remaining = data.remaining
	sent = int(data.sent)
	rolls = data.rolls.duplicate()
	pick = -1

func _say(text: String) -> void:
	message = text
	ttl = 5

func _save(w, old: Dictionary, territory: int, cash: int) -> bool:
	if w.job.checkpoint():
		return true
	restore(old)
	w.race.league.territory = territory
	w.job.ksh = cash
	retry = 3
	_say("Save failed   /   Retrying")
	return false

func can_race(w) -> bool:
	return not w.busy() and w.job.story.available() and w.job.story.stage==0 and not w.job.story.menu and not w.job.story.mobile and w.job.police.patrols.is_empty()

func available(w, id: int) -> bool:
	var league = w.race.league
	return id>=0 and (league.roster & (1<<id))!=0 and not w.ops.away(id) and not (league.mate and league.partner==id)

func cycle(w) -> void:
	for i in range(1,4):
		var id := (pick+i)%3
		if available(w,id):
			pick = id
			return
	pick = -1

func respond(w, key: Key) -> void:
	if zone<0 or sent>=0:
		return
	if key==KEY_X:
		cycle(w)
	elif key==KEY_N and available(w,pick):
		var old := record()
		sent = pick
		remaining = RUN
		_save(w,old,w.race.league.territory,w.job.ksh)
	elif key==KEY_Y:
		if not can_race(w):
			_say("Race when free roaming")
		elif w.car.linear_velocity.length()>=0.5:
			_say("Stop the car to race")
		else:
			w.command = "defend"

func reset_call() -> void:
	zone = -1
	sent = -1
	pick = -1
	remaining = 0
	next = randf_range(100,190)

func wins(gates: int, w) -> int:
	var total := 0
	var chance: int = w.ops.odds(w,sent,zone)
	for i in gates:
		if rolls[i]<chance:
			total += 1
	return total

func _resolve(w) -> void:
	var league = w.race.league
	var old := record()
	var original: int = league.territory
	var result := "No response"
	var held := false
	if sent>=0:
		var points := wins(3,w)
		held = points>=2
		result = "%s   %d – %d" % [league.NAMES[sent],points,3-points]
	if not held:
		league.territory &= ~(1<<zone)
		clocks[zone] = 0.0
	var place: String = league.ZONES[zone]
	reset_call()
	if _save(w,old,original,w.job.ksh):
		_say(result+"\n"+place+(" defended" if held else " lost"))

func _advance(w, dt: float) -> void:
	var league = w.race.league
	if league.territory==0 or retry>0:
		return
	var zones := []
	var earned := 0
	for i in 3:
		if league.owns(i):
			zones.append(i)
			clocks[i] = minf(PERIOD,clocks[i]+dt)
			if clocks[i]>=PERIOD:
				earned += RENT[i]
	if earned:
		var old := record()
		var cash: int = w.job.ksh
		for i in zones:
			if clocks[i]>=PERIOD:
				clocks[i] = 0.0
		w.job.ksh += earned
		if not _save(w,old,league.territory,cash):
			return
		_say("Districts   +KSh %d" % earned)
	if zone<0:
		next = maxf(0,next-dt)
		if next<=0:
			var old := record()
			zone = zones.pick_random()
			remaining = RESPONSE
			for i in 3:
				rolls[i] = randi_range(0,99)
			cycle(w)
			_save(w,old,league.territory,w.job.ksh)
	elif sent>=0 or can_race(w):
		remaining = maxf(0,remaining-dt)
		if remaining<=0:
			_resolve(w)

func tick(w, dt: float) -> void:
	var league = w.race.league
	var blocked: bool = w.menu or (w.index>=0 and not w.running()) or w.job.story.menu or w.job.story.mobile
	if blocked:
		panel.hide()
		return
	retry = maxf(0,retry-dt)
	ttl = maxf(0,ttl-dt)
	_advance(w,dt)
	w.ops.advance(w,dt)
	var text := ""
	if zone>=0:
		text = "DEFEND %s\nvs %s\n" % [league.ZONES[zone].to_upper(),league.Driver.CREWS[zone]]
		if sent>=0:
			var gates := clampi(floori((RUN-remaining)/8),0,3)
			var score := wins(gates,w)
			text += "%s   %d – %d   /   %d s" % [league.NAMES[sent],score,gates-score,ceili(remaining)]
		else:
			text += "Y   Race   /   %d s%s" % [ceili(remaining),"" if can_race(w) else " paused"]
			if not available(w,pick):
				cycle(w)
			if pick>=0:
				text += "\n%s   •   %d%% per gate\nX   Switch     N   Send" % [league.NAMES[pick],w.ops.odds(w,pick,zone)]
			else:
				text += "\nNo free driver"
	for i in 3:
		if w.ops.away(i):
			text += ("\n" if text!="" else "")+league.NAMES[i]+"   /   "+w.ops.status(w,i)
	if ttl>0:
		text += ("\n" if text!="" else "")+message
	panel.visible = text!=""
	if panel.visible and panel.text!=text:
		panel.text = text
		panel.add_theme_color_override("font_color",Color("ffcf80") if zone>=0 and sent<0 else Color("63f4d3"))
		panel.reset_size()
