extends "res://tests/LaunchRun.gd"

class TestSession extends Node:
	var peer := OfflineMultiplayerPeer.new()

func _places() -> bool:
	var session := TestSession.new()
	var grid = w.launch.Grid.new(session)
	grid._start_heat([1,2,3],0)
	grid.times = [0,grid.DNF,0]
	grid.marks[0][1] = 5900
	var board: String = grid.standings()
	session.free()
	print("Order with a retirement ",board)
	if not board.ends_with("L3 ...    /    L2 DNF") or grid.verdict()!="Live":
		return false
	grid.times = [13207,13199,13957]
	if grid.place(0)!="P2" or grid.place(1)!="P1" or grid.verdict()!="L2 wins by 0.008 s":
		return false
	grid.times = [13207,13957,13207]
	if grid.place(0)!="T1" or grid.place(1)!="P3" or grid.place(2)!="T1" or grid.verdict()!="L1 + L3 tied for first":
		return false
	grid.times = [grid.DNF,13957,grid.DNF]
	if grid.place(0)!="DNF" or grid.verdict()!="L2 only finisher":
		return false
	grid.times.fill(grid.DNF)
	return grid.verdict()=="No finishers"

# Repeat the final tick with a finish just before, on, or after the limit.
func _drive_heat() -> bool:
	await _tap(KEY_B)
	await _tap(KEY_6)
	stage = "live DNF order and millisecond ties"
	if not _places():
		return false
	stage = "heat and lane isolation"
	if not _grid_checks():
		return false
	stage = "outside before the finish"
	w.countdown = 0
	car.position.x = w.launch.center-w.launch.HALF_WIDTH-0.01
	w.launch.tick(w,0.01)
	if w.result!="DID NOT FINISH" or not "Outside your lane" in w.summary:
		return false
	await _tap(KEY_T)
	for offset in [0.25,0.5,0.75]:
		stage = "finish before timeout"
		if not w.launch:
			return false
		w.countdown = 0
		var run = w.launch
		# Sample a controlled pace in the real lane, then cross on a long tick.
		for i in range(1,301):
			var now := 29.99*i/300.0
			car.position.z = -run.START-(400-offset)*i/300.0
			if offset==0.25 and i==300:
				car.position.x = run.center+run.HALF_WIDTH-0.02
			run.tick(w,now-w.time)
		# Clear the finish inside the line, then drift out before the tick ends.
		if offset==0.25:
			car.position.x = run.center+run.HALF_WIDTH+0.01
		car.position.z = -run.START-401+offset
		run.tick(w,0.02)
		print("At ",offset," m to go   ",w.result,"   ",w.summary)
		if offset>0.5:
			if w.result!="DID NOT FINISH" or run.finish or w.launch_best!=29995:
				return false
		else:
			if w.result!="FINISH" or run.finish!=roundi(29990+offset*20):
				return false
			await _tap(KEY_T)
	return true

func _grid_checks() -> bool:
	var grid = w.launch.Grid.new(net)
	grid._start_heat([1,2,3],Time.get_ticks_msec()-20000)
	var first: int = grid.FIRST_MARK
	grid._command(2,first,0,4999) # old heat
	grid._command(2,first+1,1,8100) # skipped first stripe
	grid._command(2,first,1,21100) # ahead of host clock
	grid._command(4,first,1,5000) # spectator
	if grid.fastest_rival(0,0)!=-1 or grid.marks[1]!=[0,0,0,0]:
		return false
	grid._command(2,first,1,6000)
	grid._command(2,first,1,5500) # duplicate
	grid._command(2,first+1,1,5700) # backwards
	grid._command(3,first,1,5900)
	if grid.marks[1]!=[0,6000,0,0] or grid.fastest_rival(0,0)!=2:
		return false
	grid._command(2,first+1,1,8600)
	grid._command(3,first+1,1,8700)
	if grid.fastest_rival(0,1)!=1 or grid.sector_ms(1,1)!=2600:
		return false
	grid.departed(2)
	grid._command(2,first+2,1,11000)
	if grid.fastest_rival(0,1)!=2 or grid.marks[1][3]!=0:
		return false
	var packet: PackedByteArray = grid._packet(grid.SPLITS)
	packet.encode_u16(12,6100)
	grid._start_heat([1,3],Time.get_ticks_msec())
	grid.receive(1,packet)
	if grid.marks[0][1]!=0:
		return false
	packet.encode_u32(8,grid.heat)
	grid.receive(3,packet)
	if grid.marks[0][1]!=0:
		return false
	packet.encode_u16(18,6200)
	packet.encode_u16(20,5500)
	grid.receive(1,packet)
	if grid.marks[0][1]!=0: # no partial updates on invalid rows
		return false
	packet.encode_u16(20,8750)
	grid.receive(1,packet)
	return grid.marks==[[0,6100,0,0],[0,6200,8750,0]]
