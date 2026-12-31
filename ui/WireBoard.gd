extends Control

const BRIEFS := [
	"Carry a pirate broadcast through six gates. Get 8 signal bars.",
	"Record a matatu's missing verse. Trail it at 15–50 m for 12 s.",
	"Slide 10 m around the right turn and finish on the bridge.",
	"Shake the helicopter, coast for 2 s, then exit at 180+ km/h.",
	"Pick up a passenger and drive across the bridge to Soko.",
	"Scan the highway at two speeds before the survey ends.",
	"Steal a relay feed from a moving vehicle. Outrun the patrol.",
	"Deliver to the clinic or risk a chase for the broker.",
	"Meet Nia, identify the right case and get back to your car.",
	"Sync with Nia, recover the missing tapes and escape on A2.",
	"Pass both mint gates. Be first through the gold finish.",
	"Protect two fragile deliveries on A1. Stop at both arches.",
	"Cross three A2 speed traps inside the marked speed bands.",
	"Weave through six narrow gates on A1. Watch for patrols.",
	"Choose a tunnel lane on A2. Charge for 2 s in the dark.",
	"Rule the full loop. A1 north, North Turn, then A2 south.",
	"Break three crew drones. Steer away from the striped attack lane.",
	"Standing 400 m. Hold W or GAS and stay in your starting lane.",
	"Slide 4 m with the arrows in four of six strips. Finish in 35 s."
]
const TIPS := [
	"Mint gives 1. Gold gives 2 above 120 km/h.",
	"Match its speed. Let it pull away if you get too close.",
	"Enter the mint gate near 55 km/h. Hold W + Space + D.",
	"Floor it to draw air support. Follow A1 through the tunnel.",
	"Stop for 2 seconds at both arches. Stay under 50 km/h.",
	"Hold 55–75, then 85–105 km/h. Sirens cancel the job.",
	"Pull alongside for 4 seconds. Then spend 5 seconds at 150+ km/h.",
	"Stay under 110 until the split. Left is legal. Right starts a chase.",
	"E to get out, inspect and board. Shift to sprint. Watch for decoys.",
	"Press E on green at the console. Stay close while Nia packs.",
	"Draft 14–20 m behind a racer. Police join mid-race. Q twice forfeits.",
	"Hold each stop for 1.5 s. No more than 8 new damage.",
	"Targets in km/h   •   80–110   /   135–165   /   95–125",
	"Read the next lane early. Defences reverse the pattern.",
	"Left coast, exit 160+. Right nitro, exit 210+ for KSh 350 extra.",
	"Gold 165 s   /   Silver 200 s   /   Bronze 255 s. Brake for the bend.",
	"Line up at 50+ km/h. Hold F or PULSE. Three shots per charge.",
	"Try nitro after launch. LAN clock keeps running while paused.",
	"Tap Space or DRIFT while steering. Straighten between strips."
]
const TYPES := ["LEGAL","LEGAL","ILLEGAL","YOUR CALL"]
const TEAL := Color("63f4d3")
const GOLD := Color("ffbc5f")
const PAPER := Color("f2f7ff")
const MUTED := Color("a4bbcd")
var jobs
var card := StyleBoxFlat.new()
var showroom: SubViewport
var display_body: Node3D
var shown := -1
var look := []
var shown_livery := -1
var mounts := []

func preview(id: int, dt: float, build := [], livery := 0) -> void:
	if shown!=id:
		shown = id
		mounts.clear()
		look = []
		if showroom:
			showroom.queue_free()
			showroom = null
		if id<0:
			return
		showroom = SubViewport.new()
		showroom.size = Vector2i(576,300)
		showroom.own_world_3d = true
		showroom.transparent_bg = true
		add_child(showroom)
		var lens := Camera3D.new()
		showroom.add_child(lens)
		lens.projection = Camera3D.PROJECTION_ORTHOGONAL
		lens.size = 2.95
		lens.position = Vector3(0,2.9,8)
		lens.look_at(Vector3(0,0.11,0))
		for yaw in [-35,135]:
			var light := DirectionalLight3D.new()
			showroom.add_child(light)
			light.rotation_degrees = Vector3(-42,yaw,0)
			light.light_energy = 1.45
		var shell = jobs.car.auction_body(id)
		display_body = shell
		showroom.add_child(shell)
		shell.rotation.y = -0.93
		for ray in jobs.car.rays:
			var wheel := RayCast3D.new()
			wheel.enabled = false
			shell.add_child(wheel)
			wheel.position = Vector3(ray.position.x,-0.302,ray.position.z)
			mounts.append(wheel)
			shell.make_wheel(wheel,jobs.car.spec.wheel_radius)
	if id>=0:
		if (build!=look or shown_livery!=livery) and not build.is_empty():
			shown_livery = livery
			display_body.call("style",build,id,livery)
			display_body.call("condition",jobs.car.damage,(jobs.car.upgrades&8)!=0)
			for mount in mounts:
				display_body.call("make_wheel",mount,jobs.car.spec.wheel_radius,build[1])
			look = build.duplicate()
		display_body.rotate_y(dt*0.42)

func setup(source: Node) -> void:
	jobs = source
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	card.bg_color = Color("061522fa")
	card.set_corner_radius_all(16)
	card.set_border_width_all(1)
	card.border_color = Color("356279")
	hide()

func _text(x: float,y: float,value: String,px: int,color: Color) -> void:
	draw_string(ThemeDB.fallback_font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _draw() -> void:
	if jobs.launch and not jobs.result and jobs.time<0.8:
		_launch_lights()
		if not jobs.running():
			return
	if jobs.running():
		_meter()
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("00081188"))
	var slip: bool = jobs.launch!=null and jobs.launch.finish>0 and jobs.result=="FINISH"
	var gates: bool = jobs.index==10 and jobs.result!="" and not jobs.race.gate_winners.is_empty()
	var h := 504 if jobs.menu else (296 if slip or gates else 232)
	draw_set_transform((size-Vector2(770,h))*0.5)
	draw_style_box(card,Rect2(0,0,770,h))
	for i in 17:
		var bar := 5+absf(sin(i*1.24))*22
		draw_rect(Rect2(30+i*4,41-bar/2,2,bar),TEAL)
	_text(114,49,"NIGHT WIRE",24,PAPER)
	if jobs.menu:
		if jobs.pad_radio():
			_pad_radio()
			return
		if jobs.page==7:
			_ops()
			return
		if jobs.page==6:
			_roster()
			return
		if jobs.page==5:
			_race()
			return
		if jobs.page==4:
			_workshop()
			return
		_text(211,46,"U  Races      A / D",15,MUTED)
		for tab in 4:
			_text(370+tab*94,46,["Radio","City jobs","Heists","Auctions"][tab],16,TEAL if jobs.page==tab else MUTED)
		if jobs.page>=2:
			_club()
			return
		if jobs.contracts and jobs.frontier_open:
			_frontier()
			return
		if jobs.contracts:
			_text(32,83,"Legal jobs build crew trust. Sirens cancel them." if jobs.trust<2 else "Press H at Heat 2 for air diversion and a full nitro tank.",16,MUTED)
			_text(513,83,"GHOST CONVOY   READY" if jobs.trust==2 else "CREW TRUST     %d / 2" % jobs.trust,15,TEAL)
		else:
			_text(32,83,"1–4  Unlock tracks   /   5  Duel   /   6  Drag   /   7  Drift   /   B  Close   /   J  Radio",16,MUTED)
		for i in 4:
			var slot := i+4 if jobs.contracts else i
			var accent := GOLD if jobs.contracts and i>=2 else TEAL
			var y := 104+i*83
			draw_rect(Rect2(25,y,720,76),Color("112939"))
			draw_rect(Rect2(25,y,4,76),accent if jobs.contracts or jobs.best[i] else GOLD)
			_text(45,y+46,str(i+1),24,accent)
			_text(86,y+30,jobs.TITLES[slot],21,PAPER)
			_text(86,y+56,BRIEFS[slot],16,MUTED)
			if jobs.contracts:
				if jobs.records[i]:
					_text(345,y+28,"Best %d" % jobs.records[i],14,MUTED)
				_text(615,y+30,"KSh %d / %d" % [jobs.city_pay(7),jobs.city_pay(7,true)] if i==3 else "KSh %d" % jobs.city_pay(slot),16,PAPER)
				_text(615,y+56,TYPES[i],13,accent)
				continue
			var award := "Best %d" % jobs.best[i] if jobs.best[i] else "KSh %d" % jobs.PAY[i]
			_text(615,y+30,award,16,TEAL if jobs.best[i] else GOLD)
			_text(615,y+56,jobs.radio.PARTS[i].to_upper(),13,MUTED)
		if jobs.contracts:
			_text(32,473,"1–4   Start     5   Territories     B   Close",17,PAPER)
			_text(493,473,"KSh %d     /     %d REP" % [jobs.job.ksh,jobs.job.reputation],16,TEAL)
		else:
			var reward := "Best %d" % jobs.pulse_best if jobs.pulse_best else "KSh %d" % jobs.PAY[jobs.PULSE]
			_text(32,473,"5  SIGNAL BREAK   "+reward,15,GOLD)
			var mode := "LAN" if jobs.job.convoy.peer else ("Ghost" if jobs.solo_ghost else "Solo")
			_text(286,473,"6  A2 LAUNCH   "+mode,16,TEAL)
			var prize := "Best %d" % jobs.weave_best if jobs.weave_best else "KSh %d" % jobs.PAY[jobs.WEAVE]
			_text(493,473,"7  NEON WEAVE   "+prize,15,GOLD)
	else:
		var i: int = jobs.index
		_text(540,47,jobs.TITLES[i].to_upper(),18,GOLD)
		if jobs.result=="":
			if i==10 and jobs.race.league.mate:
				_text(32,99,"First car through each gate earns one point. Take two and finish.",19,PAPER)
				_text(32,136,"%s within %d m   /   Refill both tanks + %s" % [jobs.race_control("F","B","CREW"),jobs.race.league.reach(),jobs.race.league.SKILL[jobs.race.league.partner]],17,MUTED)
			else:
				_text(32,99,BRIEFS[i],20,PAPER)
				var tip: String = pad_tip(i) if jobs.pad_radio() else TIPS[i]
				if i==10:
					tip = tip.replace("Q twice",jobs.race_control("Q","View","Tap Forfeit")+" twice")
				_text(32,136,tip,18,MUTED)
			var start := "START IN   %d" % ceili(jobs.countdown)
			if i==10 and jobs.race.forfeit>0:
				start = jobs.race_control("Q","View","Forfeit")+" again to forfeit"
			_text(32,195,start,23,TEAL)
		else:
			var title: String = jobs.result
			if slip:
				var run = jobs.launch
				if run.grid and run.grid==jobs.job.convoy.grid and run.heat==run.grid.heat and run.lane and not run.grid.live():
					title += "   /   %s   /   %s" % [run.grid.place(run.lane-1),run.grid.verdict()]
			_text(32,93,title,23,TEAL if jobs.result=="FINISH" or jobs.result.ends_with("COMPLETE") or jobs.result=="RACE WON" else GOLD)
			var lines: PackedStringArray = jobs.summary.split("\n")
			for j in lines.size():
				_text(32,128+26*j,lines[j],18,PAPER)
			if jobs.weave_online() and jobs.job.convoy.weave_board!="":
				_text(32,177,"LAN BEST   /   "+jobs.job.convoy.weave_board,16,TEAL)
			var actions := "T   Retry          B   Missions          Q   Return to garage"
			if jobs.pad_radio():
				actions = "A   Retry          D-pad up   Jobs          View   Return to garage"
			if i==10:
				actions = jobs.race_control("Q","B","Leave")+("   Return to your starting point" if jobs.race.personal else "   Return to garage")
				if not jobs.race.personal:
					actions = jobs.race_control("B   Race board","D-pad left   Race board","Race board")+"          "+actions
			if slip:
				_sector_card()
			elif gates:
				_gate_board(true)
			_text(32,273 if slip or gates else 201,actions,17,MUTED)

func _gate_board(results: bool) -> void:
	var race = jobs.race
	for i in 3:
		var winner: int = race.gate_winners[i] if i<race.gate_winners.size() else -1
		var nameplate := "—"
		match winner:
			0: nameplate = "YOU"
			1: nameplate = "RIVAL 1" if race.league.partner>=0 else "RIVAL"
			2: nameplate = race.league.NAMES[race.league.partner].to_upper()
			3: nameplate = "RIVAL 2"
		var tint := MUTED if winner<0 else (TEAL if winner in [0,2] else GOLD)
		if results:
			var x := 32+i*236
			draw_rect(Rect2(x,192,226,56),Color("11283a"))
			var label := "FINISH" if i==2 else "SPLIT "+str(i+1)
			_text(x+12,214,label+"   /   "+nameplate,16,tint)
			var stamp := "%.3f s" % (race.gate_times[i]/1000.0) if winner>=0 else "Unclaimed"
			_text(x+12,239,stamp,18,PAPER)
		else:
			var x := 6+i*98
			draw_rect(Rect2(x,30,92,25),Color("11283a"))
			draw_string(ThemeDB.fallback_font,Vector2(x,49),str(i+1)+"  "+nameplate,HORIZONTAL_ALIGNMENT_CENTER,92,14,tint)

func _sector_card() -> void:
	var run = jobs.launch
	for i in 4:
		var x := 32+i*178
		draw_rect(Rect2(x,166,170,81),Color("11283a"))
		_text(x+10,186,"%d–%d m" % [i*100,(i+1)*100],15,MUTED)
		_text(x+10,214,"%.3f s" % (run.sector_ms(i)*0.001),22,PAPER)
		var rival: int = run.rival_for(i)
		if rival>=0 or run.comparing():
			var label := "L%d" % (rival+1) if rival>=0 else "Ghost"
			var delta: int = run.sector_delta(i,rival)
			_text(x+10,237,"%s  %+.3f s" % [label,delta*0.001],15,TEAL if delta<=0 else GOLD)
		else:
			_text(x+10,237,"Total  %.3f s" % (run.marks[i+1]*0.001),15,TEAL)

func _sector_meter() -> void:
	var run = jobs.launch
	for n in range(1,4):
		draw_rect(Rect2(23+63*n,29,2,29),PAPER)
	var i: int = run.marks.size()-2
	if i<0:
		return
	var line := "%d–%d m    %.3f s" % [100*i,100*(i+1),run.sector_ms(i)*0.001]
	var tint := PAPER
	var rival: int = run.rival_for(i)
	if rival>=0 or run.comparing():
		var delta: int = run.sector_delta(i,rival)
		line += ("   L%d " % (rival+1) if rival>=0 else "    ")+"%+.3f s" % (delta*0.001)
		tint = TEAL if delta<=0 else GOLD
	draw_rect(Rect2(0,62,300,43),Color("061522e6"))
	draw_string(ThemeDB.fallback_font,Vector2(0,89),line,HORIZONTAL_ALIGNMENT_CENTER,300,16,tint)

func pad_tip(id: int) -> String:
	if id==2:
		return "Enter the mint gate near 55 km/h. Hold RT + X and steer right."
	if id==jobs.PULSE:
		return "Hold RT to drive. Line up above 50 km/h and hold B to fire."
	if id==jobs.LAUNCH:
		return "Hold RT and stay in lane. A adds nitro. LAN time runs on pause."
	if id==jobs.WEAVE:
		return "Tap X while steering. Straighten between strips."
	return TIPS[id]

func _pad_radio() -> void:
	_text(428,47,"D-pad up / down     A   Start     B   Back",16,MUTED)
	for row in jobs.RADIO_JOBS.size():
		var id: int = jobs.RADIO_JOBS[row]
		var selected: bool = row==jobs.radio_cursor
		var y: int = 70+row*46
		var tint := TEAL if selected else PAPER
		draw_rect(Rect2(26,y,718,41),Color("154449") if selected else Color("112939"))
		if selected:
			draw_rect(Rect2(26,y,718,41),TEAL,false,2)
			_text(37,y+28,">",20,TEAL)
		_text(62,y+28,"%d     %s" % [row+1,jobs.TITLES[id]],20,tint)
		var mode := "Solo"
		var record := ""
		if id==jobs.LAUNCH:
			mode = "LAN grid" if jobs.job.convoy.peer else ("Ghost" if jobs.solo_ghost else "Solo")
			record = "Best %.3f s" % (jobs.launch_best/1000.0) if jobs.launch_best else "400 m"
		else:
			var best: int = jobs.best[id] if id<4 else (jobs.pulse_best if id==jobs.PULSE else jobs.weave_best)
			if id==jobs.WEAVE and jobs.job.convoy.peer:
				mode = "LAN points"
			record = "Best %d" % best if best else "KSh %d" % jobs.PAY[id]
		_text(412,y+27,mode,16,MUTED)
		_text(566,y+27,record,17,tint)
	var current: int = jobs.RADIO_JOBS[jobs.radio_cursor]
	_text(32,428,BRIEFS[current] if current!=jobs.LAUNCH else "Standing 400 m. Stay between the mint stripes.",19,GOLD)
	_text(32,464,pad_tip(current),17,PAPER)

func _launch_lights() -> void:
	var go: bool = jobs.running()
	var waiting: bool = jobs.launch.grid!=null and not jobs.launch.lane
	var count := ceili(jobs.countdown)
	var x := (size.x-524)*0.5
	draw_style_box(card,Rect2(x,120,524,104))
	for i in 3:
		var lit := not waiting and i<=3-count
		draw_circle(Vector2(x+34+i*37,151),13,TEAL if go else (GOLD if lit else Color("344b63")))
	_text(x+150,159,"GO" if go else jobs.launch.line,20,TEAL if go else PAPER)
	var tip := "Hold RT   /   Stay in lane" if jobs.pad_radio() else "Hold W or GAS   /   Stay between the mint stripes"
	if jobs.launch.ghost and jobs.launch.ghost.body:
		tip = "Beat the blue ghost   /   Stay inside the mint stripes"
	if waiting:
		if jobs.launch.grid.can_start_pair():
			tip = "Start with two or wait for the third driver."
		else:
			tip = "Waiting for the grid   /   %s to leave" % ("View" if jobs.pad_radio() else "Q")
	_text(x+24,202,tip,18,MUTED)

func _frontier() -> void:
	var f = jobs.frontier
	var status := "Each held sector adds KSh 50 per territory job."
	if f.dispute>=0:
		status = "Defend %s before %d other wins   /   +KSh 250" % [f.NAMES[f.dispute],f.remaining]
	_text(30,84,status,16,GOLD)
	_text(570,84,"+KSh %d / run" % f.bonus(),16,TEAL)
	for i in 4:
		var y := 102+i*83
		var tint := GOLD if f.dispute==i else TEAL if f.held & (1<<i) else Color("ff8598")
		draw_rect(Rect2(25,y,720,76),Color("112939"))
		draw_rect(Rect2(25,y,4,76),tint)
		_text(43,y+45,str(i+1),22,tint)
		_text(82,y+29,jobs.TITLES[11+i],20,PAPER)
		_text(268,y+29,f.NAMES[i]+"   /   "+f.owner(i),15,tint)
		_text(82,y+55,BRIEFS[11+i],15,MUTED)
		_text(602,y+29,"KSh %d" % (jobs.PAY[11+i]+f.bonus()+(250 if f.dispute==i else 0)),16,PAPER)
		_text(602,y+55,"Best %d" % f.scores[i] if f.scores[i] else "Uncleared",14,MUTED)
	_text(30,472,"1–4   Start     5   City jobs     B   Close",17,PAPER)
	if f.unlocked():
		var best := "   %.2f s" % (f.crown_ms/1000.0) if f.crown_ms else ""
		_text(445,472,"6   CROWN CIRCUIT"+best,16,GOLD)
	else:
		_text(430,472,"Secure all four to unlock a final",15,MUTED)

func _ops() -> void:
	var league = jobs.race.league
	var ops = jobs.ops
	var id: int = league.choice
	var n: int = ops.level[id]
	var loan: int = ops.loan[id]
	var zone: int = ops.route[id] if ops.away(id) else ops.target
	if jobs.calls.sent==id:
		zone = jobs.calls.zone
	var busy: bool = ops.away(id) or jobs.calls.sent==id
	_text(310,47,"%s    /    LV %d" % [league.NAMES[id],n],20,TEAL)
	_text(590,47,"KSh %d" % jobs.job.ksh,18,GOLD)
	draw_rect(Rect2(26,74,348,232),Color("102737"))
	_text(42,102,"GARAGE LOAN" if loan>=0 else "DRIVER’S CAR",14,TEAL)
	if showroom:
		draw_texture_rect(showroom.get_texture(),Rect2(26,94,348,181),false)
	_text(42,287,jobs.car.MODELS[loan if loan>=0 else league.CARS[id]],19,PAPER)
	var price := "Max level" if n==3 else "KSh %d" % ops.COST[n]
	var action := "Send driver"
	if busy:
		action = "Defending" if jobs.calls.sent==id else "On the road"
	elif league.owns(zone):
		action = "Already held"
	elif ops.route.has(zone):
		action = "In progress"
	var labels := ["Train", "Cycle car", "Target", "Takeover"]
	var values := [price,"Next / return" if loan>=0 else "Assign spare",league.ZONES[zone],action]
	for i in 4:
		var y := 74+i*60
		draw_rect(Rect2(390,y,354,52),Color("174047") if i==3 else Color("102737"))
		_text(404,y+33,str(i+1),18,MUTED if busy else TEAL)
		_text(438,y+33,labels[i],17,PAPER)
		_text(577,y+33,values[i],16,MUTED if busy else GOLD)
	_text(32,339,"Per gate     Attack %d%%     Defence %d%%" % [ops.odds(jobs,id,zone,true),ops.odds(jobs,id,zone)],16,TEAL)
	_text(412,339,"Win 2 of 3 gates   /   48s on the road",16,PAPER)
	_text(32,372,"Training improves acceleration, grip and gate odds (+4 points per level).",16,MUTED)
	var report: String = ops.status(jobs,id) if ops.away(id) else "Defending" if busy else ops.reports[id]
	_text(32,413,report if busy else ops.notice if ops.notice else report if report else "Loans stay with this driver until you cycle back to their own car.",16,GOLD)
	_text(32,469,"1–4   Manage driver           Q   Roster           B   Close",17,PAPER)

func _roster() -> void:
	var league = jobs.race.league
	var calls = jobs.calls
	var pick: int = league.choice
	_text(318,47,"CREW ROSTER",19,TEAL)
	_text(590,47,"KSh %d" % jobs.job.ksh,18,GOLD)
	for i in 3:
		var y := 70+i*65
		var hired: bool = (league.roster & (1<<i))!=0
		draw_rect(Rect2(26,y,718,59),Color("174047") if pick==i else Color("102737"))
		if pick==i:
			draw_rect(Rect2(26,y,4,59),TEAL)
		_text(44,y+35,(">" if pick==i else "") if jobs.pad_races() else str(i+1),19,TEAL)
		var loan: int = jobs.ops.loan[i]
		var model: int = loan if loan>=0 else league.CARS[i]
		_text(83,y+25,"%s    /    %s    /    LV %d" % [league.NAMES[i],jobs.car.MODELS[model],jobs.ops.level[i]],17,PAPER)
		_text(83,y+47,league.STYLE[i].replace(" F "," "+jobs.race_control("F","B","CREW")+" "),14,MUTED)
		var price := "KSh %d" % league.FEES[i] if league.FEES[i] else "Free"
		var state := ("Active" if league.partner==i else "Recruited") if hired else price
		if jobs.ops.away(i):
			state = "Attacking"
		_text(604,y+35,"Defending" if calls.sent==i else state,16,TEAL if hired else GOLD)
	_text(34,291,"DISTRICT",13,MUTED)
	_text(156,291,"CONTROL",13,MUTED)
	_text(300,291,"KSh / MIN",13,MUTED)
	_text(420,291,"PERK",13,MUTED)
	for i in 3:
		var y := 316+i*25
		_text(34,y,league.ZONES[i],16,PAPER)
		var holder: String = "YOUR CREW" if league.owns(i) else league.Driver.CREWS[i]
		if jobs.ops.route.has(i):
			holder = "ATTACKING"
		_text(156,y,"CONTESTED" if calls.zone==i else holder,15,GOLD if calls.zone==i else TEAL if league.owns(i) else Color(league.Driver.COLORS[i]))
		var rate := str(calls.RENT[i])
		if league.owns(i):
			rate += "   •   %ds" % ceili(calls.PERIOD-calls.clocks[i])
		_text(300,y,rate,15,TEAL if league.owns(i) else MUTED)
		_text(420,y,league.PERKS[i],15,MUTED)
	var prompt := "Return to solo racing"
	if pick>=0:
		prompt = ("Select " if league.roster & (1<<pick) else "Recruit ")+league.NAMES[pick]+" for 2v2"
	_text(33,410,league.notice if league.notice else prompt,18,GOLD)
	_text(33,465,jobs.race_control("1–3   Driver      4   Solo      5   Manage      Enter   Confirm      Q   Back",
		"D-pad up / down   Driver or solo       A   Confirm       B   Back",
		"Choose a driver or Solo, then tap Select."),17,PAPER)

func _race() -> void:
	var r = jobs.race
	var c: int = r.crew
	var cash: int = r.STAKES[r.bet]
	var color := Color(r.Driver.COLORS[c])
	var team: bool = r.league.partner>=0
	_text(310,47,"NIGHT STAKES",19,TEAL)
	_text(590,47,"KSh %d" % jobs.job.ksh,18,GOLD)
	draw_rect(Rect2(26,76,360,237),Color("112939"))
	draw_rect(Rect2(26,76,360,4),color)
	_text(44,111,("Down    " if jobs.pad_races() else "2    ")+jobs.car.MODELS[r.ride].to_upper(),18,PAPER)
	if showroom and shown==r.ride:
		draw_texture_rect(showroom.get_texture(),Rect2(29,113,354,184),false)
	if team:
		_text(45,302,("LB    " if jobs.pad_races() else "5    ")+"Front row   /   "+(r.league.NAMES[r.league.partner] if r.league.lead else "You"),16,TEAL)
	else:
		var bench = jobs.car.workshop
		var motor: String = bench.OPTIONS[3][bench.builds[r.ride][3]]
		_text(45,302,"%s   /   %s   /   %s" % [motor,bench.HANDLING[bench.handling[r.ride]].name,bench.KITS[bench.kits[r.ride]]],16,TEAL)
	_text(410,101,("Up    " if jobs.pad_races() else "1    ")+r.Driver.CREWS[c],22,color)
	_text(410,133,r.ROUTES[c],18,PAPER)
	_text(410,161,"%d m    /    " % r.LENGTH[c]+("Best %.2f s" % (r.times[c]/1000.0) if r.times[c] else "No time yet"),16,MUTED)
	_text(410,205,("X    " if jobs.pad_races() else "3    ")+r.stake_text(jobs),18,GOLD)
	var reward := "KSh %d" % r.winnings(jobs)
	if cash<0 and r.winnings(jobs)==0:
		reward = jobs.car.MODELS[r.PRIZE[c]]
	_text(410,239,"Win   +"+reward+"    /    +10 REP",16,TEAL)
	if team:
		_text(410,270,"2v2   /   "+r.league.NAMES[r.league.partner]+"   •   "+("Defend " if r.league.owns(c) else "Take ")+r.league.ZONES[c],16,TEAL)
		_text(410,299,r.league.PERKS[c],15,MUTED)
	else:
		_text(410,270,"Keep your car if you win" if cash<0 else "Winner also gets the stake back",15,MUTED)
	var warning := "Free run   /   No stake at risk. Police fines and damage still apply."
	if cash:
		warning = "Lose, quit or reload and you lose your "+("car." if cash<0 else "stake.")
	var hint := "Two mint gates. One gold finish. Police chase both drivers mid-race."
	if team:
		hint = "First at each gate scores. Win two gates and cross the finish yourself."
		if r.league.owns(c):
			warning = "Lose, quit or reload and you lose "+r.league.ZONES[c]+(" and your car." if cash<0 else " and your stake." if cash else ".")
	var locked: bool = cash<0 and jobs.ops.fleet(jobs.auction.owned)==(1<<r.ride)
	if cash>jobs.job.ksh:
		locked = true
		warning = "Need KSh %d more for this stake. Choose a smaller wager." % (cash-jobs.job.ksh)
	elif locked:
		warning = "Pink slips locked   /   Need two available cars."
		hint = "Your last car is protected. Choose free entry or a cash wager."
	_text(31,348,warning,17,GOLD if cash else PAPER)
	_text(31,386,r.message if r.message else hint,16,MUTED)
	_text(31,429,jobs.race_control("1   Rival       2   Car       3   Stake       4   Recruit / select teammate",
		"D-pad up   Rival      Down   Car      X   Stake      Y   Crew"+("      LB   Front row" if team else ""),
		"Tap Crew to recruit a driver or choose Solo."),16,MUTED)
	var start: String = jobs.race_control("Enter   Confirm & race","RB   Confirm & race","Start Race   Confirm entry")
	if locked:
		start = jobs.race_control("3","X","Stake")+"   Change stake"
	_text(31,471,start+jobs.race_control("       V   Tune       Q   Board       B   Close","       D-pad right   Tune       B   Close","       Tune   Edit car       Back   Jobs"),18,PAPER)

func _workshop() -> void:
	var car = jobs.car
	var bench = car.workshop
	var id: int = bench.target
	var build: Array = bench.draft
	var tune: int = build[3]
	var kit_due: int = bench.kit_cost(id)
	var due: int = bench.price()+kit_due
	var wallet: int = jobs.job.ksh
	_text(311,47,"WORKSHOP    /    "+car.MODELS[id].to_upper(),18,TEAL)
	_text(602,47,"KSh %d" % wallet,18,GOLD)
	draw_rect(Rect2(24,83,395,308),Color("112939"))
	_text(43,113,"8    Livery    /    "+bench.LIVERIES[bench.preview_livery],18,GOLD)
	_text(350,113,"Free",16,TEAL)
	if showroom and shown==id:
		draw_texture_rect(showroom.get_texture(),Rect2(25,127,392,204),false)
	var speed: float = car.tuned_limit(tune,id)
	var current: int = bench.builds[id][3]
	_text(43,350,"+%d%% power" % roundi((bench.POWER[tune]-1)*100),20,TEAL)
	_text(225,350,"%d → %d km/h" % [roundi(car.tuned_limit(current,id)*3.6),roundi(speed*3.6)],18,PAPER)
	_text(43,375,"Stage %d → %d" % [current,tune],14,MUTED)
	_text(225,375,"Limiter at current wear",14,MUTED)
	for i in 5:
		var y := 83+i*63
		draw_rect(Rect2(435,y,310,56),Color("122c3d"))
		_text(450,y+35,str(i+1),20,TEAL)
		_text(481,y+23,bench.LABELS[i],14,MUTED)
		_text(481,y+46,bench.OPTIONS[i][build[i]],18,PAPER)
		if i==0 or i==4:
			var hex: String = bench.COLORS[build[i]] if i==0 else bench.LIGHTS[build[i]]
			if hex!="":
				draw_circle(Vector2(712,y+28),12,Color(hex))
		elif i==3:
			_text(627,y+34,"KSh %d" % bench.price() if bench.price() else "Owned",15,GOLD)
	var kit: int = bench.preview_kit
	_text(28,416,"6    "+bench.KITS[kit]+"    /    "+bench.DETAILS[kit],16,TEAL)
	_text(594,416,"KSh %d" % kit_due if kit_due else "Owned",16,GOLD)
	var tune_preview: Dictionary = bench.HANDLING[bench.preview_handling]
	_text(28,444,"7    Handling    /    "+tune_preview.name,17,GOLD)
	_text(271,444,tune_preview.tip,16,PAPER)
	_text(690,444,"Free",16,TEAL)
	var cost := "KSh %d" % due if due else "Free"
	var action := "Enter   Fit   /   "+cost+"     Q   Back     B   Close"
	if jobs.pad_races():
		var row: int = jobs.tune_cursor
		var focus := Rect2(435,83+row*63,310,56)
		if row==7:
			focus = Rect2(24,83,395,42)
		elif row>=5:
			focus = Rect2(21,395+(row-5)*28,724,28)
		draw_rect(focus,TEAL,false,3)
		action = "↑↓ Row   ←→ Change   A Fit "+cost+"   B Back"
	elif jobs.job.hud.touch_active:
		action = "Fit build   /   "+cost+"     Back     Close"
	_text(28,478,action,16,PAPER)
	_text(426,478,bench.message,15,TEAL if bench.message.begins_with("Saved") else GOLD)

func _club() -> void:
	var sale = jobs.auction
	var wallet: int = jobs.job.ksh
	var raid = jobs.raid
	if jobs.page==2:
		_text(32,83,"Kito watches the street. Nia takes the bag. You drive the getaway.",16,MUTED)
		for i in 2:
			var y := 105+i*106
			draw_rect(Rect2(25,y,720,98),Color("112939"))
			_text(42,y+37,str(i+1),24,GOLD)
			_text(85,y+32,jobs.TITLES[8+i],22,PAPER)
			_text(85,y+59,BRIEFS[8+i],16,MUTED)
			_text(85,y+83,"%d s    /    Best %d    /    On foot + getaway" % [jobs.LIMITS[8+i],raid.scores[i]],14,TEAL)
			_text(609,y+32,"KSh %d" % (jobs.PAY[8+i]-(200 if raid.quiet else 0)),17,GOLD)
		_text(38,362,"3    "+("Lookout   /   Kito delays backup for KSh 200" if raid.quiet else "Rush   /   Keep the full cut, face earlier backup"),18,TEAL)
		var getaway: int = jobs.car.workshop.getaway
		_text(38,401,"4    Getaway   /   "+jobs.car.MODELS[getaway],18,PAPER)
		_text(84,428,"Buy another car at Auctions" if sale.owned==1 else "Cycle owned cars",14,MUTED)
		if showroom and shown==getaway:
			draw_texture_rect(showroom.get_texture(),Rect2(502,321,228,119),false)
	elif sale.lot>=0:
		var id: int = sale.lot
		draw_rect(Rect2(25,96,720,276),Color("112939"))
		_text(50,151,"LOT 0%d    /    %s" % [id,jobs.car.MODELS[id]],26,PAPER)
		_text(50,186,sale.NOTES[id],17,MUTED)
		_text(50,252,"KSh %d" % (sale.price if sale.leading else sale.price+50),37,TEAL if sale.leading else GOLD)
		_text(260,248,"Leading bid" if sale.leading else "Next bid",18,MUTED)
		if showroom and shown==id:
			draw_texture_rect(showroom.get_texture(),Rect2(437,173,288,150),false)
		_text(614,151,"%.1f s" % sale.seconds,21,GOLD)
		_text(50,304,sale.message,18,PAPER)
		draw_rect(Rect2(50,335,660*sale.seconds/10,5),TEAL)
		_text(38,421,"Space    Bid       Q    Withdraw       Only the winning bid is charged",17,PAPER)
	else:
		_text(32,83,"Choose an owned car or open an auction. Press V to customise your current car.",16,MUTED)
		for i in 4:
			var y := 105+75*i
			draw_rect(Rect2(25,y,720,69),Color("112939"))
			draw_rect(Rect2(25,y,7,69),Color(["ff681c","ffd43a","137983","944ce5"][i]))
			_text(45,y+43,str(i+1),22,TEAL)
			_text(84,y+28,jobs.car.MODELS[i],20,PAPER)
			_text(84,y+52,sale.NOTES[i],15,MUTED)
			_text(420,y+40,"%d km/h" % roundi(jobs.car.LIMITS[i]*3.6),16,MUTED)
			var owned: bool = (sale.owned & (1<<i))!=0
			var label := "Driving" if sale.selected==i else "Select" if owned else "From KSh %d" % sale.OPEN[i]
			if jobs.ops.loan.has(i):
				label = "On loan"
			_text(580,y+40,label,16,TEAL if owned else GOLD)
		_text(35,429,sale.message,16,GOLD)
	_text(34,474,"1 – 4   Choose       B   Close" if sale.lot<0 else "Westlands Motor Exchange",17,PAPER)
	_text(580,474,"KSh %d" % wallet,17,TEAL)

func weave_target() -> int:
	return jobs.job.convoy.weave_target if jobs.weave_online() else 0

func weave_gap() -> String:
	return jobs.Weave.chase_text(jobs.points,jobs.weave_best,weave_target())

func _meter() -> void:
	var fraction := 0.0
	var station := ""
	var tint := TEAL
	match jobs.index:
		0:
			fraction = jobs.points/8.0
			station = "SIGNAL    /    %d OF 8" % jobs.points
			if jobs.points>=8:
				station = "LOCKED    /    %d BARS" % jobs.points
				tint = GOLD
		1:
			fraction = jobs.progress/12.0
			station = "RECORDING    /    %.1f s" % jobs.progress
			if jobs.danger>0:
				station = "BACK OFF    /    %.1f s" % (1.5-jobs.danger)
				tint = Color("ff665c")
				fraction = jobs.danger/1.5
			elif not jobs.van.is_empty() and jobs.tag.modulate==GOLD:
				station = "OUT OF RANGE"
				tint = GOLD
		2:
			fraction = jobs.progress/10.0
			station = "SLIDE    /    %.1f m" % jobs.progress
			if fraction>=1:
				station = "BANK IT    /    FINISH"
				tint = GOLD
		3:
			station = ["DRAW AIR SUPPORT","BREAK SIGHT","RADIO SILENCE","EXIT    /    180 km/h"][jobs.phase]
			fraction = [jobs.car.forward_speed()/41.67,float(jobs.covered),jobs.progress/2.0,jobs.car.forward_speed()/50.0][jobs.phase]
			if jobs.phase==3:
				tint = GOLD
		_:
			station = jobs.meter
			fraction = jobs.fraction
			tint = GOLD if jobs.illicit else TEAL
	draw_set_transform(Vector2(24,170))
	draw_rect(Rect2(0,0,300,62),Color("061522e6"))
	draw_string(ThemeDB.fallback_font,Vector2(0,25),station,HORIZONTAL_ALIGNMENT_CENTER,300,16,tint)
	if jobs.index==10:
		var cut: float = jobs.car.drag_cut
		var danger: bool = jobs.race.closing
		if danger or cut>=0.005:
			var cue := "CLOSE   /   Lift or pass" if danger else "DRAFT   /   Drag -%d%%" % roundi(cut*100)
			draw_rect(Rect2(0,62,300,43),Color("061522e6"))
			draw_string(ThemeDB.fallback_font,Vector2(0,88),cue,HORIZONTAL_ALIGNMENT_CENTER,300,17,GOLD if danger else TEAL)
		_gate_board(false)
		draw_rect(Rect2(6,57,288*clampf(fraction,0,1),3),tint)
		return
	if jobs.weave:
		# Keep the comparison above the touch buttons at y=288.
		var gap := weave_gap()
		if gap!="":
			var rival := weave_target()
			var target: int = rival if rival else jobs.weave_best
			draw_rect(Rect2(0,62,300,45),Color("061522e6"))
			draw_string(ThemeDB.fallback_font,Vector2(0,84),gap,HORIZONTAL_ALIGNMENT_CENTER,300,16,PAPER)
			draw_rect(Rect2(24,93,252,5),Color("486173"))
			draw_rect(Rect2(24,93,252*minf(1,float(jobs.points)/target),5),GOLD if jobs.points>target else TEAL)
		# OK or X keeps the six results readable without colour.
		var run = jobs.weave
		for i in run.COUNT:
			var x: int = 24+i*43
			if i<run.zone:
				var hit: bool = (run.marks & (1<<i))!=0
				_text(x+8,51,"OK" if hit else "X",15,TEAL if hit else GOLD)
			else:
				draw_rect(Rect2(x,39,37,10),Color("486173"))
				if i==run.zone:
					draw_rect(Rect2(x,39,37*clampf(fraction,0,1),10),TEAL)
					draw_rect(Rect2(x-2,37,41,14),PAPER,false,1.5)
		return
	for i in 32:
		var filled := i<roundi(32*clampf(fraction,0,1))
		var height := 6+absf(sin(i*1.65+jobs.time*5))*12 if filled else 5.0
		draw_rect(Rect2(23+i*8,44-height/2,5,height),tint if filled else Color("486173"))
	if jobs.launch:
		_sector_meter()
	if jobs.launch and jobs.launch.ghost and jobs.launch.ghost.body:
		var x: float = 23+253*jobs.launch.ghost.distance/400.0
		draw_rect(Rect2(x-2,32,4,24),Color("a8faff"))
