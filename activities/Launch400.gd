extends RefCounted

# Standing start on closed A2. A driver enters only from their own garage.
const Ghost = preload("res://activities/LaunchGhost.gd")
const Grid = preload("res://core/LaunchGrid.gd")
const Gates = preload("res://world/RidgeGates.gd")
const Road = preload("res://world/Highway.gd")
const START := 500.0
const HALF_WIDTH := 2.9
var center := Road.EAST
var strips: MultiMeshInstance3D
var grid: Grid
var ghost: Ghost
var heat := 0
var lane := 0
var previous := 0.0
var previous_offset := 0.0
var marks: Array[int] = [0]
var split := 0
var finish := 0
var line := ""
var message := ""

func setup(w) -> void:
	w.traffic.course_closed = true
	var arches := Gates.new()
	w.gates.add_child(arches)
	arches.position = Vector3(Road.EAST-Road.WEST,0,Gates.Sprint.SOUTH-START)
	arches.orient(true)
	arches.labels[0].text = "A2   /   LAUNCH"
	arches.show()
	strips = _lane_markings()
	w.gates.add_child(strips)
	strips.position = Vector3(center,0.07,-START)
	w.job.story._seat(Vector3(Road.EAST,0.64,-START),0)
	var net = w.job.convoy
	if net.peer and net.peer.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED:
		grid = net.grid
		heat = grid.heat
		grid.request(Grid.READY)
	else:
		ghost = Ghost.new()
		ghost.setup(w,w.car.position)

# Two dashed edges mark the actual lane test. One batch, no colliders or lights.
func _lane_markings() -> MultiMeshInstance3D:
	var batch := MultiMeshInstance3D.new()
	var line_mesh := BoxMesh.new()
	line_mesh.size = Vector3(0.18,0.016,4)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Gates.MINT
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_mesh.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = line_mesh
	mm.instance_count = 103
	for i in 50:
		for side in 2:
			var at := Vector3((side*2-1)*HALF_WIDTH,0,-4-8*i)
			mm.set_instance_transform(i*2+side,Transform3D(Basis.IDENTITY,at))
	# Three transverse timing stripes share the lane mesh and draw call.
	var bar := Basis(Vector3.UP,PI/2).scaled(Vector3(HALF_WIDTH*0.5,1,2))
	for i in 3:
		mm.set_instance_transform(100+i,Transform3D(bar,Vector3(0,0,-100*(i+1))))
	batch.multimesh = mm
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return batch

func leave(w) -> void:
	if grid and grid==w.job.convoy.grid:
		grid.request(Grid.WITHDRAW)

func _stage(w,dt: float) -> void:
	if grid:
		if lane==0:
			var slot := grid.lanes.find(grid.net.peer.get_unique_id())
			if grid.heat==heat or slot<0:
				var count: int = grid.net.clients.size()+1 if grid.net.hosting else grid.net.riders.size()+1
				var hint := "Waiting for drivers"
				if grid.can_start_pair():
					hint = "%s  /  Start pair" % w.grid_key()
				elif grid.live():
					hint = "Next heat"
				line = "Ready %d/%d   /   %s" % [grid.ready_count,maxi(2,count),hint]
				return
			heat = grid.heat
			lane = slot+1
			center = Road.EAST+6*(slot-(grid.lanes.size()-1)*0.5)
			w.car.position.x = center
			strips.position.x = center
		w.countdown = maxf(0,(grid.go-Time.get_ticks_msec())/1000.0)
		line = "Lane %d   /   Start in %d" % [lane,ceili(w.countdown)]
	else:
		w.countdown = maxf(0,w.countdown-dt)
		var opponent := "Solo" if not ghost.body else "Ghost %.3f s" % (ghost.target.ms*0.001)
		line = "%s   /   Start in %d" % [opponent,ceili(w.countdown)]
	if w.countdown==0:
		w.car.freeze = false
		w.job.transfer.controls.challenge = "night_wire"

func _stop(w,reason: String) -> void:
	w.car.park()
	w.car.freeze = true
	w.countdown = 0
	w.job.transfer.controls.challenge = "countdown"
	w.result = "FINISH" if finish else "DID NOT FINISH"
	message = reason
	if grid and grid==w.job.convoy.grid and lane:
		grid.request(Grid.FINISH,finish if finish else Grid.DNF)
	if not finish:
		return
	var old: int = w.launch_best
	var prior: Dictionary = w.solo_ghost
	var replay := ghost.record(marks) if ghost else {}
	var best := old==0 or finish<old
	if not best and replay.is_empty():
		return
	if best:
		w.launch_best = finish
	if not replay.is_empty():
		w.solo_ghost = replay
	if not w.job.checkpoint():
		w.launch_best = old
		w.solo_ghost = prior
		message += "   /   Unsaved"
	elif best:
		message += "   /   New best"
	else:
		message += "   /   Ghost saved"

func _results(w) -> void:
	w.summary = message+"\n"
	if grid and grid!=w.job.convoy.grid:
		w.summary += "LAN ended   /   Retry offline or return to the garage."
	elif grid and lane and grid.heat==heat:
		w.summary += ("Live   " if grid.live() else "Final   ")+grid.standings()
	else:
		w.summary += "Best   %.3f s" % (w.launch_best/1000.0) if w.launch_best else "Keep inside the marked lane."
		if ghost and finish:
			w.summary += ghost.comparison

func tick(w,dt: float) -> void:
	if grid and grid!=w.job.convoy.grid and not w.result:
		_stop(w,"Session ended")
	if w.result:
		_results(w)
		return
	if w.countdown>0:
		_stage(w,dt)
		return
	var prior: float = w.time
	# Pausing solo suspends the clock. LAN timing includes time spent paused.
	w.time = maxf(prior,(Time.get_ticks_msec()-grid.go)/1000.0) if grid else prior+dt
	var position: Vector3 = w.car.position
	var metres := -position.z-START
	# Timing and lane legality both stop where the car centre crosses the finish.
	var offset := position.x-center
	var crossing := INF
	if previous<400 and metres>=400:
		var fraction := inverse_lerp(previous,metres,400)
		crossing = lerpf(prior,w.time,fraction)*1000
		offset = lerpf(previous_offset,offset,fraction)
	if w.time*1000>=Grid.LIMIT and crossing>Grid.LIMIT+0.000001:
		_stop(w,"Time expired")
	elif absf(offset)>HALF_WIDTH or metres< -1 or w.car.global_basis.y.y<0.3:
		_stop(w,"Outside your lane")
	else:
		# Only count the first forward crossing, even after reversing.
		while marks.size()<4 and metres>=marks.size()*100:
			var fraction := inverse_lerp(previous,metres,marks.size()*100)
			marks.append(roundi(1000*lerpf(prior,w.time,fraction)))
			if grid:
				grid.request(Grid.FIRST_MARK+marks.size()-2,marks.back())
			if marks.size()==3:
				split = marks[2]
		if crossing<INF:
			finish = roundi(crossing)
			marks.append(finish)
		if ghost:
			ghost.advance(prior,w.time,previous,metres,finish)
		if finish:
			_stop(w,"%.3f s   /   200 m %.3f s   /   %d km/h" % [finish/1000.0,split/1000.0,roundi(w.car.forward_speed()*3.6)])
		previous = metres
		previous_offset = offset
	if w.result:
		_results(w)
		return
	w.meter = "A2    /    %d m left" % ceili(400-metres)
	w.fraction = metres/400.0
	var pace := "GO   /   Keep straight" if not split else "200 m   %.3f s" % (split/1000.0)
	w.goal = "%.2f s   /   %s" % [w.time,pace]
	if ghost and ghost.body:
		w.goal += "\nYou vs ghost   /   "+ghost.gap
		if split:
			w.goal += "   /   Split %+.3f s" % ((split-ghost.target.split)*0.001)
	if grid and grid.net.host_delayed:
		w.goal += "\nLane %d   /   Waiting for host" % lane
	elif grid:
		var place := 1
		for i in grid.lanes.size():
			if i==lane-1 or grid.times[i]==Grid.DNF:
				continue
			var rider = grid.net.riders.get(grid.lanes[i])
			if grid.times[i] or (rider and rider.target.origin.z<position.z):
				place += 1
		w.goal += "\nLane %d   /   P%d of %d" % [lane,place,grid.lanes.size()]

func sector_ms(i: int) -> int:
	return marks[i+1]-marks[i]

func comparing() -> bool:
	return ghost!=null and ghost.target.has("marks")

func sector_delta(i: int, rival := -1) -> int:
	if rival>=0:
		return sector_ms(i)-grid.sector_ms(rival,i)
	var target: Array = ghost.target.marks
	return sector_ms(i)-(target[i+1]-target[i])

# Select independently for each sector. A disconnected or replaced grid has
# no usable opponents, even if the next host reuses the same heat number.
func rival_for(i: int) -> int:
	if not grid or grid!=grid.net.grid or heat!=grid.heat or not lane:
		return -1
	return grid.fastest_rival(lane-1,i)
