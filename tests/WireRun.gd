extends "res://tests/DistrictRun.gd"

func _initialize() -> void:
	slot = "res://build/wire-%d.json" % OS.get_process_id()
	await _scene()
	var passed: bool
	if "--direction" in OS.get_cmdline_user_args():
		passed = _direction_checks()
	elif "--ops" in OS.get_cmdline_user_args():
		passed = await _ops()
	elif "--turf" in OS.get_cmdline_user_args():
		passed = await _turf()
	elif "--teams" in OS.get_cmdline_user_args():
		passed = await _teams()
	elif "--races" in OS.get_cmdline_user_args():
		passed = await _races()
	elif "--showroom" in OS.get_cmdline_user_args():
		passed = await _showroom()
	elif "--crew" in OS.get_cmdline_user_args():
		passed = await _crew()
	elif "--city" in OS.get_cmdline_user_args():
		passed = await _city()
	else:
		passed = await _run_jobs()
	await _cleanup()
	# Fixed-FPS rendering can quit before the audio thread releases the stopped WAVs.
	if DisplayServer.get_name()!="headless":
		var drain_until := Time.get_ticks_msec()+350
		while Time.get_ticks_msec()<drain_until:
			await process_frame
	if passed:
		print("WIRE_OK")
	else:
		push_error("Night Wire failed at "+stage)
	quit(0 if passed else 1)

func _direction_checks() -> bool:
	var w = main.get_node("BeforeKickoff").jobs
	stage = "Workshop estimate with damage and garage engine"
	car.configure(40,1)
	var estimate: float = car.tuned_limit(2)
	car.workshop.builds[0][3] = 2
	car.apply_build()
	if not is_equal_approx(estimate,car.spec.speed_limit) or not is_equal_approx(estimate,(car.LIMITS[0]+10)*0.92):
		return false
	stage = "Survey rejects wrong-way driving, reversing and lateral slides"
	w.index = 5
	car.position = Vector3(322.5,0.64,-900)
	for motion in [Vector3.BACK,Vector3.FORWARD,Vector3.RIGHT]:
		car.rotation.y = PI if motion!=Vector3.RIGHT else -PI/2
		car.linear_velocity = motion*18
		w._contract(1)
		if w.progress!=0:
			return false
	car.rotation.y = 0
	car.linear_velocity = Vector3.FORWARD*18
	w._contract(1)
	if w.progress!=1:
		return false
	stage = "Side Channel requires northbound speed"
	w.index = 6
	w.illicit = true
	w.phase = 1
	w.progress = 0
	car.rotation.y = PI
	car.linear_velocity = Vector3.BACK*50
	w._contract(1)
	return w.progress==0

func _ops() -> bool:
	var job = main.get_node("BeforeKickoff")
	var w = job.jobs
	var ops = w.ops
	w.race.league.roster = 7
	w.auction.owned = 15
	job.ksh = 2000
	car.workshop.builds[1] = [3,2,2,2,1,2]
	car.workshop.getaway = 1
	stage = "Training and loan"
	for key in [KEY_U,KEY_4,KEY_1,KEY_5]:
		await _key(key)
	job.store.locked = true
	await _key(KEY_1)
	await _key(KEY_2)
	job.store.locked = false
	if w.page!=7 or job.ksh!=2000 or ops.level[0] or ops.loan[0]!=-1 or car.workshop.getaway!=1:
		return false
	await _key(KEY_1)
	await _key(KEY_2)
	if job.ksh!=1800 or ops.level[0]!=1 or ops.loan[0]!=1 or car.workshop.getaway!=0:
		return false
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/crew-ops.png")
		return true
	stage = "Parallel dispatch"
	w.auction.choose(job,1)
	await _key(KEY_4)
	await _key(KEY_2)
	if w.auction.selected!=0 or ops.loan[0]!=1 or ops.route[0]!=0 or w.calls.available(w,0):
		return false
	for key in [KEY_Q,KEY_2,KEY_5,KEY_2,KEY_4,KEY_B]:
		await _key(key)
	if ops.route[1]!=1 or ops.loan[1]!=2 or w.menu:
		return false
	ops.results[0] = 3
	ops.results[1] = 1
	ops.advance(w,44)
	stage = "Resume attacks"
	if not job.checkpoint():
		return false
	await _reload()
	job = main.get_node("BeforeKickoff")
	w = job.jobs
	ops = w.ops
	if ops.level[0]!=1 or ops.route[1]!=1 or ops.results[0]!=3:
		return false
	w._start(5)
	for tick in 500:
		await physics_frame
	stage = "Takeover during Road Survey"
	if not w.running() or w.race.league.territory!=1 or ops.away(1) or ops.reports[1]=="" or w.calls.clocks[0]<=0:
		return false
	await _reload()
	w = main.get_node("BeforeKickoff").jobs
	stage = "District persisted before defence"
	if w.race.league.territory!=1:
		return false
	stage = "Loaned teammate build"
	for key in [KEY_U,KEY_4,KEY_1,KEY_ENTER,KEY_ENTER]:
		await _key(key)
	var mate = w.race.league.mate
	if not mate or mate.body.model!=1 or mate.body.workshop.builds[1]!=car.workshop.builds[1]:
		return false
	stage = "Defence stake and training after contact"
	if not w.race.league.defending or w.race.league.territory!=0:
		return false
	var grip: float = mate.body.spec.grip
	var power: float = mate.body.spec.acceleration
	mate.body.take_impact(20)
	return is_equal_approx(mate.body.spec.grip,grip) and is_equal_approx(mate.body.spec.acceleration,power*0.96)

func _turf() -> bool:
	var job = main.get_node("BeforeKickoff")
	var w = job.jobs
	var league = w.race.league
	var calls = w.calls
	stage = "Income and failed payout"
	league.territory = 7
	league.roster = 7
	calls.next = 100
	calls.clocks = [59.99,59.99,59.99]
	job.store.locked = true
	calls.tick(w,0.02)
	job.store.locked = false
	if job.ksh!=0:
		return false
	calls.retry = 0
	calls.tick(w,0.02)
	if job.ksh!=180 or job.store.load_slot().ksh!=180:
		return false
	stage = "Dispatch"
	calls.next = 0
	await physics_frame
	await physics_frame
	var zone: int = calls.zone
	if zone<0 or not calls.panel.visible:
		return false
	calls.rolls = [0,99,0]
	await _key(KEY_X)
	if calls.pick!=1:
		return false
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/challenge.png")
		await _key(KEY_U)
		await _key(KEY_4)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/territory.png")
		await _key(KEY_B)
		await _key(KEY_N)
		return calls.sent==1
	await _key(KEY_N)
	if calls.sent!=1:
		return false
	calls.tick(w,12)
	if not job.checkpoint():
		return false
	await _reload()
	job = main.get_node("BeforeKickoff")
	w = job.jobs
	league = w.race.league
	calls = w.calls
	stage = "Defender restored"
	if calls.zone!=zone or calls.sent!=1 or calls.remaining>12 or calls.wins(3,w)!=2 or job.ksh!=180:
		return false
	calls.tick(w,12)
	print(calls.message)
	if league.territory!=7 or calls.zone!=-1:
		return false
	stage = "Defender loses"
	calls.next = 0
	calls.tick(w,0.1)
	zone = calls.zone
	calls.rolls = [99,99,0]
	await _key(KEY_N)
	calls.tick(w,24)
	print(calls.message)
	if league.owns(zone) or calls.zone!=-1:
		return false
	stage = "Clock freezes during missions"
	calls.next = 0
	job.step = 1
	calls.tick(w,0.1)
	zone = calls.zone
	calls.tick(w,1)
	if calls.remaining!=90:
		return false
	job.step = 0
	calls.remaining = 0.01
	calls.tick(w,0.02)
	if league.owns(zone):
		return false
	stage = "Personal defence from the road"
	league.territory = 1
	calls.next = 0
	await _enter()
	job.events._place_car(Vector3(55,0.64,-950),0,false)
	for i in 30:
		await physics_frame
	await _key(KEY_Y)
	if w.index!=10 or calls.zone!=-1 or league.territory!=0 or not w.race.personal:
		return false
	for i in 4000:
		await physics_frame
		if w.result!="":
			break
		if w.running():
			car.drive((55-car.position.x)*0.036-car.linear_velocity.x*0.027+car.angular_velocity.y*0.19,1,false,true)
	print(w.result," ",w.summary)
	if w.result!="RACE WON" or not league.owns(0):
		return false
	await _key(KEY_Q)
	return transfer.seated and absf(car.position.z+950)<1 and job.store.load_slot().territory==1

func _gate_results(r, team: bool) -> bool:
	print("Gate winners ",r.gate_winners," at ms ",r.gate_times)
	if r.gate_winners.size()!=3 or r.gate_times.size()!=3:
		return false
	if not (0<r.gate_times[0] and r.gate_times[0]<r.gate_times[1] and r.gate_times[1]<r.gate_times[2]):
		return false
	if team:
		if r.gate_winners.count(2)!=r.league.mate_points or r.gate_winners.count(0)+r.league.mate_points!=r.league.team_points:
			return false
		if r.gate_winners[2]!=0:
			return r.gate_times[2]<=r.times[r.crew]
	return r.gate_winners[2]==0 and r.gate_times[2]==r.times[r.crew]

func _teams() -> bool:
	var job = main.get_node("BeforeKickoff")
	var wire = job.jobs
	var r = wire.race
	var league = r.league
	stage = "Recruitment"
	await _key(KEY_U)
	await _key(KEY_4)
	await _key(KEY_2)
	await _key(KEY_ENTER)
	if league.roster or wire.page!=6:
		return false
	job.ksh = 3000
	job.store.locked = true
	if league.select_driver(job) or league.roster or job.ksh!=3000:
		return false
	job.store.locked = false
	wire.auction.owned = 9
	car.workshop.builds[0] = [3,2,2,3,4,3]
	car.apply_build()
	for c in 3:
		stage = "Team race "+str(c)
		if c:
			await _key(KEY_1)
			await _key(KEY_4)
		await _key(KEY_1+c)
		await _key(KEY_ENTER)
		if wire.page!=5 or league.partner!=c:
			return false
		r.bet = [1,4,0][c]
		await _key(KEY_ENTER)
		if not league.mate or not league.wing or not r.gate_winners.is_empty() or not r.gate_times.is_empty():
			return false
		var police := false
		var team_distance := 0.0
		var wing_distance := 0.0
		for tick in 6500:
			await physics_frame
			if wire.result!="":
				break
			if not wire.running():
				continue
			if tick==215:
				await _key(KEY_F)
				if not league.used:
					return false
			var steer: float = ((r.CENTER[c]-car.position.x)*0.036-car.linear_velocity.x*0.027)*r.direction+car.angular_velocity.y*0.19
			car.drive(steer,1,false,true)
			team_distance = maxf(team_distance,(-league.mate.body.position.z-r.GRID[c])*r.direction)
			wing_distance = maxf(wing_distance,(-league.wing.body.position.z-r.GRID[c])*r.direction)
			police = police or (r.police_live and r.chase!=null)
		print(stage," ",wire.result," ",wire.summary," AI metres ",team_distance," ",wing_distance," zones ",league.territory)
		if not _gate_results(r,true) or wire.result!="RACE WON" or league.scored!=3 or not league.owns(c) or minf(team_distance,wing_distance)<400 or not police:
			return false
		await _key(KEY_B)
	stage = "Persistent crew and bonuses"
	await _key(KEY_Q)
	await _reload()
	job = main.get_node("BeforeKickoff")
	wire = job.jobs
	league = wire.race.league
	if league.territory!=7 or league.roster!=7 or league.partner!=2 or job.ksh!=2440 or wire.auction.owned!=13:
		return false
	car.configure(30,0)
	if job.story.repair_cost()!=30 or wire.city_pay(4)!=400 or wire.city_pay(7,true)!=950:
		return false
	stage = "Wing driver can score independently"
	await _key(KEY_U)
	await _key(KEY_5)
	await _key(KEY_ENTER)
	for i in 2300:
		await physics_frame
		if not wire.running():
			if wire.result!="":
				break
			continue
		var steer: float = (52.5-car.position.x)*0.036-car.linear_velocity.x*0.027+car.angular_velocity.y*0.19
		car.drive(steer,clampf((24-car.forward_speed())*0.5,-1,1),false)
		if league.scored>=2:
			break
	print("Teammate scored ",league.mate_points," / ",league.scored," ",wire.ticker)
	if not league.mate_points or wire.race.gate_winners.count(2)!=league.mate_points:
		return false
	stage = "Lost defence and solo selection"
	await _key(KEY_Q)
	await _key(KEY_Q)
	await _key(KEY_B)
	await _key(KEY_4)
	await _key(KEY_4)
	await _key(KEY_ENTER)
	return league.territory==6 and league.partner==-1 and league.roster==7 and job.store.load_slot().territory==6

func _races() -> bool:
	var job = main.get_node("BeforeKickoff")
	var wire = job.jobs
	var r = wire.race
	stage = "Protected car and insufficient cash"
	await _key(KEY_U)
	if wire.page!=5:
		return false
	await _key(KEY_3)
	await _key(KEY_ENTER)
	if wire.index!=-1:
		return false
	for i in 3:
		await _key(KEY_3)
	await _key(KEY_ENTER)
	if wire.index!=-1 or wire.auction.owned!=1:
		return false
	job.ksh = 2000
	wire.auction.owned = 9
	car.workshop.builds[0] = [3,2,2,3,4,3]
	car.apply_build()
	r.bet = 1
	job.store.locked = true
	if r.enter(wire) or job.ksh!=2000:
		return false
	job.store.locked = false
	for c in 3:
		stage = "Run "+str(c)
		r.crew = c
		r.bet = [1,4,0][c]
		await _key(KEY_ENTER)
		if wire.index!=10 or car.model!=0:
			return false
		var both := false
		var rival_m := 0.0
		for tick in 6700:
			await physics_frame
			if wire.result!="":
				break
			if not wire.running():
				continue
			var steer: float = ((r.CENTER[c]-car.position.x)*0.036-car.linear_velocity.x*0.027)*r.direction+car.angular_velocity.y*0.19
			car.drive(steer,1,false,true)
			rival_m = maxf(rival_m,(-r.rival.body.position.z-r.GRID[c])*r.direction)
			if not job.police.patrols.is_empty() and r.chase and r.chase.pursuit_target==r.rival.body:
				both = true
			if tick%900==0:
				print(car.position," rival ",r.rival.body.position," ",wire.goal)
		print(stage," ",wire.result," ",wire.summary," both ",both," rival ",rival_m," cash ",job.ksh)
		if not _gate_results(r,false) or not both or rival_m<400 or wire.result!="RACE WON":
			return false
		await _key(KEY_B)
	if job.ksh!=2650 or wire.auction.owned!=13 or r.times.min()<=0:
		return false
	stage = "Rival wins"
	r.crew = 0
	r.bet = 1
	await _key(KEY_ENTER)
	for tick in 6600:
		await physics_frame
		if wire.result!="":
			break
		if wire.running():
			car.drive(0,clampf((19-car.forward_speed())*0.5,-1,1),false)
	print("Loss ",wire.summary)
	if r.gate_winners.back()!=1 or wire.result!="RACE LOST" or job.ksh!=2550 or not wire.summary.contains("took the flag"):
		return false
	await _key(KEY_B)
	stage = "Forfeit and reload"
	r.bet = 4
	await _key(KEY_ENTER)
	await _key(KEY_T)
	await _key(KEY_Q)
	if wire.result!="":
		return false
	await _key(KEY_Q)
	if wire.result!="RACE LOST":
		return false
	await _key(KEY_Q)
	if car.model==0 or wire.auction.owned!=12:
		return false
	await _key(KEY_U)
	await _key(KEY_3)
	await _key(KEY_ENTER)
	await _reload()
	job = main.get_node("BeforeKickoff")
	return job.ksh==2450 and job.jobs.auction.owned==12 and car.model!=0 and car.workshop.getaway!=0 and job.jobs.race.times.min()>0

func _showroom() -> bool:
	stage = "Garage preview"
	var job = main.get_node("BeforeKickoff")
	job.ksh = 2500
	job.jobs.auction.owned = 9
	await _key(KEY_U)
	await _key(KEY_4)
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png("res://build/roster.png")!=OK:
			return false
	await _key(KEY_ENTER)
	for i in 4:
		await _key(KEY_3)
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png("res://build/race-board.png")!=OK:
			return false
	await _key(KEY_B)
	await _key(KEY_G)
	await _key(KEY_V)
	if job.jobs.page!=4 or not job.jobs.menu:
		return false
	for key in [KEY_1,KEY_1,KEY_2,KEY_3,KEY_3,KEY_4,KEY_5]:
		await _key(key)
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png("res://build/workshop.png")!=OK:
			return false
	await _key(KEY_B)
	return job.ksh==2500 and not job.jobs.busy() and car.workshop.builds[0]==car.workshop.BASE

func _workshop(job) -> bool:
	stage = "Workshop preview"
	var bench = car.workshop
	var before: int = job.ksh
	var power: float = car.spec.acceleration
	await _key(KEY_V)
	for key in [KEY_1,KEY_2,KEY_3,KEY_3,KEY_4,KEY_5]:
		await _key(key)
	print("Preview ",bench.draft," price ",bench.price())
	if bench.draft!=[1,1,2,1,1,0] or job.jobs.board.look!=bench.draft or car.spec.acceleration!=power:
		return false
	stage = "Workshop rollback"
	job.ksh = 0
	await _key(KEY_ENTER)
	if job.ksh!=0 or bench.builds[1]!=bench.BASE:
		return false
	job.ksh = before
	job.store.locked = true
	bench.install(job)
	job.store.locked = false
	if job.ksh!=before or bench.builds[1]!=bench.BASE:
		return false
	stage = "Workshop install"
	await _key(KEY_ENTER)
	if car.spec.acceleration<=power or car.spec.speed_limit!=62 or job.ksh!=before-350:
		return false
	await _key(KEY_4)
	if bench.price()!=500:
		return false
	await _key(KEY_ENTER)
	for i in 3:
		await _key(KEY_4)
	await _key(KEY_ENTER)
	if job.ksh!=before-850 or bench.builds[1]!=[1,1,2,1,1,2] or car.spec.speed_limit!=62:
		return false
	if car.get_node("Bodywork").kit.get_child_count()<5 or car.rays[0].get_node("Hub").get_meta("rim")!=1:
		return false
	await _key(KEY_Q)
	return job.jobs.page==3

func _crew() -> bool:
	var job = main.get_node("BeforeKickoff")
	var wire = job.jobs
	var sale = wire.auction
	stage = "Auction"
	await _key(KEY_B)
	await _key(KEY_A)
	await _key(KEY_2)
	await _key(KEY_SPACE)
	if sale.lot!=1 or sale.leading:
		return false
	await _key(KEY_Q)
	job.ksh = 6000
	stage = "Lost bid and failed save"
	sale.choose(job,1)
	sale.bid(job)
	sale.tick(job,2)
	sale.tick(job,12)
	if sale.owned!=1 or job.ksh!=6000:
		return false
	sale.choose(job,1)
	sale.rival_limit = 0
	sale.bid(job)
	job.store.locked = true
	sale.tick(job,12)
	job.store.locked = false
	if sale.owned!=1 or job.ksh!=6000 or car.model!=0:
		return false
	for id in [1,2,3]:
		var before: int = job.ksh
		await _key(KEY_1+id)
		sale.rival_limit = sale.OPEN[id]+50
		await _key(KEY_SPACE)
		sale.tick(job,2)
		if sale.leading:
			return false
		await _key(KEY_SPACE)
		sale.tick(job,12)
		print(sale.message,"  limit ",car.spec.speed_limit)
		if car.model!=id or job.ksh!=before-sale.OPEN[id]-100:
			return false
	await _key(KEY_1)
	if car.model!=0:
		return false
	await _key(KEY_2)
	if not await _workshop(job):
		return false
	await _key(KEY_4)
	if car.spec.speed_limit!=78 or car.rays[0].get_node("Hub").get_meta("rim")!=0:
		return false
	await _key(KEY_A)
	stage = "Abort on foot and restore auction car"
	await _key(KEY_1)
	for i in 205:
		await physics_frame
	transfer.request()
	for i in 8:
		await physics_frame
	await _key(KEY_Q)
	if transfer.seated or car.model!=3 or wire.busy() or not job.story.at_garage():
		return false
	await _key(KEY_B)
	for id in 2:
		stage = "Heist "+str(id)
		if id==1:
			await _key(KEY_4)
		await _key(KEY_1+id)
		for i in 205:
			await physics_frame
		if not wire.heist_live() or car.model!=id:
			return false
		if id==1 and car.rays[0].get_node("Hub").get_meta("rim")!=1:
			return false
		transfer.request()
		for i in 9:
			await physics_frame
		print(stage," exit ",player.position," ",wire.goal)
		if transfer.seated:
			return false
		if not await _walk([Vector2(305,252),Vector2(305,250),Vector2(297,250),Vector2(297,243)]):
			return false
		if id==1:
			while wire.raid._in_sync(wire.time):
				await physics_frame
			transfer.request()
			if not wire.raid.alarm or wire.raid.stage!=1:
				return false
			while not wire.raid._in_sync(wire.time):
				await physics_frame
		transfer.request()
		if wire.raid.stage!=2:
			return false
		var points := [Vector2(297,225)]
		if id==1:
			points.append_array([Vector2(280,224),Vector2(271,211)])
		elif wire.raid.code:
			points.append(Vector2(285,224))
		if not await _walk(points):
			return false
		player.take_input(Vector2.ZERO,false,false)
		for i in 480:
			await physics_frame
			if id==0 and wire.raid.route.is_empty():
				transfer.request()
			if wire.raid.stage==3:
				break
		if wire.raid.stage!=3:
			return false
		points.reverse()
		points.append_array([Vector2(297,250),Vector2(305,250),Vector2(305,252),Vector2(308,252)])
		if not await _walk(points):
			return false
		player.take_input(Vector2.ZERO,false,false)
		for i in 360:
			if wire.raid.route.is_empty():
				break
			await physics_frame
		await _enter()
		print("Chase ",wire.raid.stage," units ",job.police.patrols.size()," ",car.position)
		if job.police.patrols.is_empty():
			return false
		var path := Curve2D.new()
		for p in [Vector2(308,250),Vector2(318,250),Vector2(324,252),Vector2(327,258),Vector2(327,280),Vector2(325,330)]:
			path.add_point(p)
		var lane_x := 325.0
		for i in 3000:
			await physics_frame
			if not wire.running():
				break
			if -car.position.z<310:
				var pos := Vector2(car.position.x,-car.position.z)
				var aim := path.sample_baked(path.get_closest_offset(pos)+6)
				var error := Vector2(-car.global_basis.z.x,car.global_basis.z.z).angle_to(aim-pos)
				car.drive(-error*2.6,(10-car.forward_speed())*0.7,false)
			else:
				# Take the open lane and hold it through roadblock release.
				if job.police.roadblock:
					lane_x = 322.5 if job.police.roadblock.body.position.x>325 else 327.5
				car.drive((lane_x-car.position.x)*0.036-car.linear_velocity.x*0.027+car.angular_velocity.y*0.19,1,false,true)
			if i%360==0:
				print(car.position," ",wire.goal)
		print(wire.result," ",wire.summary)
		if wire.result!="JOB COMPLETE":
			return false
		await _key(KEY_B)
		if car.model!=3:
			return false
	await _key(KEY_Q)
	await _reload()
	job = main.get_node("BeforeKickoff")
	if car.workshop.getaway!=1 or car.workshop.builds[1]!=[1,1,2,1,1,2] or car.workshop.builds[3]!=car.workshop.BASE:
		return false
	return job.jobs.auction.owned==15 and car.model==3 and job.ksh==4600 and job.reputation==30 and job.jobs.raid.scores.min()>0

func _city() -> bool:
	var job = main.get_node("BeforeKickoff")
	var wire = job.jobs
	stage = "City board"
	await _key(KEY_B)
	await _key(KEY_D)
	if not wire.menu or not wire.contracts:
		return false
	var earned := 0
	for choice in [5,7,8,6,4]:
		var i := mini(choice,7)
		stage = wire.TITLES[i]
		await _key(KEY_1+i-4)
		if wire.index!=i:
			return false
		var pursuit := false
		for tick in 6000:
			await physics_frame
			if wire.result!="":
				break
			if not wire.running():
				continue
			pursuit = pursuit or not job.police.patrols.is_empty()
			if choice==4:
				var path := Curve2D.new()
				if wire.phase==0:
					path.add_point(Vector2(57,164))
					path.add_point(Vector2(57,240))
				else:
					path.add_point(Vector2(57,236))
					path.add_point(Vector2(57,269))
					await _drive(path,0)
					car.park()
					while wire.running() and wire.crossing_busy():
						await physics_frame
					if not wire.running():
						break
					path.clear_points()
					for point in [Vector2(57,265),Vector2(57,281),Vector2(59,294),Vector2(66,303),Vector2(76,307),Vector2(84,308),Vector2(270,308)]:
						path.add_point(point)
				await _drive(path,0)
				car.park()
				for wait in 145:
					await physics_frame
				continue
			var x := 322.5
			var speed := 18.0 if wire.phase==0 else 26.0
			if i==7:
				x = 52.5 if choice==7 else 57.5
				speed = 25
				if wire.phase==1:
					speed = 74 if wire.illicit else clampf((1060+car.position.z)*0.55,0,25)
			elif i==6:
				x = 327.5
				speed = 70
				if wire.phase==0:
					var van: RigidBody3D = wire.van.body
					x = 327.5 if van.position.x<325 else 322.5
					speed = -van.linear_velocity.z+clampf((car.position.z-van.position.z)*0.45,-10,12)
			var steer := (x-car.position.x)*0.036-car.linear_velocity.x*0.027+car.angular_velocity.y*0.19
			car.drive(steer,clampf((speed-car.forward_speed())*0.4,-1,1),false,speed>=70)
			if tick%600==0:
				print(car.position," ",wire.goal)
		stage = wire.TITLES[i]
		print(stage," ",wire.result," ",wire.summary," pursuit ",pursuit," ",car.position)
		earned += wire.BUYER_PAY if choice==8 else wire.PAY[i]
		if wire.trust!={5:1,7:2,8:1,6:1,4:2}[choice]:
			return false
		if wire.result!="JOB COMPLETE" or job.ksh!=earned or pursuit!=(choice in [6,8]):
			return false
		await _key(KEY_B)
	await _key(KEY_Q)
	var saved: Array = wire.records.duplicate()
	await _reload()
	job = main.get_node("BeforeKickoff")
	if job.ksh!=earned or job.reputation!=40 or job.jobs.records!=saved or job.jobs.trust!=2:
		return false
	stage = "Ghost Convoy"
	await _enter()
	var police = job.police
	var point := Vector2(55,795)
	job.events._place_car(Vector3(55,0.64,-795),0,false)
	car.linear_velocity = Vector3.FORWARD*45
	car.drive(0,0.35,false)
	police.life.motorway.last_focus = point
	police.life.motorway.refresh = 30
	var lane = police.highway.lane_at(point)
	police._dispatch("Speeding",lane,point)
	if police.call_crew() or not police._spawn(lane,point,60,false):
		return false
	for i in 12:
		await physics_frame
	if not police.air:
		return false
	car.nitro = 0
	await _key(KEY_H)
	if police.air or police.convoy<11 or car.nitro<0.99 or police.call_crew():
		return false
	var pressure: float = police.pressure
	for i in 60:
		await physics_frame
	print("Convoy ",police.banner.text)
	return police.pressure==pressure and police.air==null and job.store.load_slot().crew_trust==0

func _run_jobs() -> bool:
	var job = main.get_node("BeforeKickoff")
	var wire = job.jobs
	stage = "open board"
	await _key(KEY_B)
	if not wire.menu:
		return false
	stage = "station audio"
	var tracks = wire.radio.compose()
	if tracks.size()!=4:
		return false
	for track in tracks:
		var bytes: PackedByteArray = track.data
		var peak := 0
		for i in range(0,track.loop_end,17):
			peak = maxi(peak,absi(bytes.decode_s16(i*2)))
		print("Station peak ",peak)
		if peak<1000 or bytes.size()!=track.loop_end*2:
			return false
	await _key(KEY_J)
	if wire.radio.enabled:
		return false
	await _key(KEY_J)
	var cash := 0
	var order := [2,1,0,3]
	if "--air" in OS.get_cmdline_user_args():
		order = [3]
	for i in order:
		stage = wire.TITLES[i]
		await _key(KEY_1+i)
		if wire.index!=i or not transfer.seated:
			return false
		for tick in 3900:
			await physics_frame
			if wire.result!="":
				break
			if not wire.running():
				continue
			match i:
				0:
					var x := 54.45 if wire.HOT_LEFT[wire.phase] else 55.55
					car.drive((x-car.position.x)*0.036-car.linear_velocity.x*0.027+car.angular_velocity.y*0.19,1,false)
				1:
					var van: RigidBody3D = wire.van.body
					var gap := car.position.z-van.position.z
					var speed := -van.linear_velocity.z+clampf((gap-32)*0.35,-8,12)
					var steer := (van.position.x-car.position.x)*0.045-car.linear_velocity.x*0.045+car.angular_velocity.y*0.19
					car.drive(steer,clampf((speed-car.forward_speed())*0.4,-1,1),false)
				2:
					if car.rotation.y> -0.03 and -car.position.z<285:
						car.drive(0,clampf((15-car.forward_speed())*0.5,-1,1),false)
					elif car.rotation.y> -1.24:
						car.drive(1,1,true)
					else:
						var steer := (-305-car.position.z)*0.045-car.linear_velocity.z*0.05+car.angular_velocity.y*0.15
						car.drive(steer,0.65,false)
				3:
					var x := 55.0
					if job.police.roadblock:
						var distance: float = car.position.z-job.police.roadblock.body.position.z
						if distance>0 and distance<120:
							x = 53.8
					var steer := (x-car.position.x)*0.036-car.linear_velocity.x*0.027+car.angular_velocity.y*0.19
					car.drive(steer,0 if wire.phase==2 else 1,false,wire.phase==3)
			if tick%360==0:
				print(car.position," ",wire.status())
		print(stage," ",wire.result," ",wire.summary," at ",car.position," wear ",car.damage)
		cash += wire.PAY[i]
		if wire.result!="TRANSMISSION COMPLETE" or job.ksh!=cash:
			return false
		await _key(KEY_B)
		if not wire.menu:
			return false
	await _key(KEY_Q)
	if transfer.seated or wire.busy():
		return false
	stage = "records after reload"
	var saved: Array = wire.best.duplicate()
	await _reload()
	job = main.get_node("BeforeKickoff")
	wire = job.jobs
	if job.ksh!=cash or wire.best!=saved or job.reputation!=order.size()*10:
		return false
	if order.has(2):
		stage = "replay pays once"
		await _key(KEY_B)
		await _key(KEY_3)
		for i in 190:
			await physics_frame
		wire._finish(true,"Replay")
		if job.ksh!=cash or job.reputation!=40 or wire.best!=saved:
			return false
		await _key(KEY_Q)
	stage = "retry and return"
	await _enter()
	await _key(KEY_B)
	await _key(KEY_1)
	await _key(KEY_T)
	if wire.countdown<=2:
		return false
	if not job.checkpoint():
		return false
	await _key(KEY_Q)
	if not transfer.seated or wire.busy() or not job.story.at_garage() or car.freeze:
		return false
	stage = "interrupted mission restores garage"
	await _key(KEY_B)
	await _key(KEY_2)
	if not job.checkpoint():
		return false
	await _reload()
	job = main.get_node("BeforeKickoff")
	return transfer.seated and job.story.at_garage() and not job.jobs.busy() and job.jobs.best==saved
