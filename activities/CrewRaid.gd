extends RefCounted

const DESK := Vector3(297,0,-243)
const CASES := [Vector3(297,0,-225),Vector3(285,0,-224)]
const VAULT := Vector3(271,0,-211)
const NAMES := ["MINT","GOLD"]
var scores := [0,0]
var quiet := true
var stage := 0
var code := 0
var hold := 0.0
var runner: Node3D
var limbs := []
var cargo: Node3D
var target := Vector3.ZERO
var alarm := false
var route := []

func _prop(w, at: Vector3, title: String, tint: Color, person := -1) -> Node3D:
	var node := Node3D.new()
	w.gates.add_child(node)
	node.position = at
	if person>=0:
		limbs = w.job.police.life.build_person(node,person)
	else:
		var life = w.job.police.life
		life._part(node,Vector3(0,0.38,0),Vector3(1.1,0.74,0.72),"182834")
		life._part(node,Vector3(0,0.74,0),Vector3(1.13,0.09,0.75),tint.to_html(false))
		for side in [-1,1]:
			life._part(node,Vector3(0.35*side,0.4,0),Vector3(0.065,0.8,0.76),"b7c6d2")
	var label := Label3D.new()
	label.text = title
	label.position.y = 2.2 if person>=0 else 1.25
	label.modulate = tint
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 48
	label.outline_size = 10
	label.visibility_range_end = 38
	node.add_child(label)
	return node

func setup(w) -> void:
	stage = 0
	code = randi_range(0,1)
	hold = 0
	alarm = false
	route = []
	_prop(w,Vector3(304,0,-252),"KITO   /   Lookout",w.GOLD,1)
	runner = _prop(w,Vector3(298,0,-243),"NIA   /   Runner",w.MINT,3)
	_prop(w,DESK,"MANIFEST" if w.index==8 else "SYNC",w.MINT)
	if w.index==8:
		for i in 2:
			var box := _prop(w,CASES[i],NAMES[i],w.MINT if i==0 else w.GOLD)
			if i==code:
				cargo = box
	else:
		cargo = _prop(w,VAULT,"MASTER TAPES",w.GOLD)
	w.tag.modulate = w.MINT
	w.tag.show()

func _advance(w) -> void:
	stage = 2
	route = [Vector3(298,0,-224)]
	if w.index==9:
		route.append_array([Vector3(280,0,-224),VAULT+Vector3.RIGHT])
	elif code==1:
		route.append(CASES[1]+Vector3.RIGHT)
	w._flash("Nia   /   Follow me through the market.")

func _collect(w) -> void:
	stage = 3
	route = []
	if runner.position.x<294:
		route.append(Vector3(280,0,-224) if runner.position.x<280 else Vector3(runner.position.x,0,-224))
	route.append_array([Vector3(297,0,-224),Vector3(297,0,-250),Vector3(306,0,-250)])
	cargo.reparent(runner,false)
	cargo.position = Vector3(0.41,0.63,0)
	cargo.scale = Vector3.ONE*0.44
	cargo.get_child(-1).hide()
	w._flash("Nia has the bag. Back to the "+w.car.MODELS[w.car.model]+"!")

func interact(w) -> bool:
	# Consume E during the job, except when the driver can board for extraction.
	var p: Vector3 = w.job.player.position
	if stage==3:
		if not route.is_empty():
			w._flash("Wait for Nia to load the bag.")
			return true
		return false
	if stage==1 and p.distance_to(DESK)<2.7:
		if w.index==9 and not _in_sync(w.time):
			alarm = true
			w._flash("Alarm! Retry on green. Extra patrol incoming.")
		else:
			_advance(w)
	elif stage==2 and w.index==8:
		if p.distance_to(CASES[code])<2.7 and route.is_empty():
			_collect(w)
		elif p.distance_to(CASES[1-code])<2.7:
			alarm = true
			w._flash("Decoy! Extra patrol incoming. Find "+NAMES[code])
	return true

func _in_sync(time: float) -> bool:
	return fmod(time,3.0)<1.15

func _guide(w, at: Vector3, title: String) -> void:
	target = at
	w.tag.position = at+Vector3.UP*3.2
	w.tag.text = "%s   %d m" % [title,roundi(w.job.player.position.distance_to(at))]

func _move_runner(w, dt: float) -> void:
	if route.is_empty():
		return
	runner.position = runner.position.move_toward(route[0],dt*5.4)
	for i in limbs.size():
		limbs[i].rotation.x = sin(w.time*13)*0.55*(1 if i in [0,3] else -1)
	if runner.position.is_equal_approx(route[0]):
		route.pop_front()
		if route.is_empty():
			for limb in limbs:
				limb.rotation.x = 0
			if stage==3:
				runner.hide()

func _dispatch(w) -> void:
	var police = w.job.police
	var point := Vector2(w.car.position.x,-w.car.position.z)
	var lane = police._nearest_lane(point)
	police._dispatch("Crew heist",lane,point)
	if not police.patrols.is_empty():
		police.pressure = 10 if alarm else (0 if quiet else 6)
		stage = 4
		w.tag.hide()
		w._arch(Vector3(325,0,-900),10,w.GOLD,"EXTRACT",0)
		w._flash("Kito   /   Take the left onto A2!")

func tick(w, dt: float) -> void:
	var job = w.job
	_move_runner(w,dt)
	if stage==0 and not job.transfer.seated:
		stage = 1
		job.transfer.rig.rotation.y = PI/2
	if stage<4 and w.car.position.distance_to(Vector3(308,0.64,-250))>9:
		w._finish(false,"The crew lost its getaway car. Park at Soko.")
		return
	if stage==3 and job.transfer.seated:
		_dispatch(w)
	w.fraction = stage/4.0
	w.meter = ["PARKED","MEET NIA","SECURE LOOT","REGROUP","GETAWAY"][stage]
	match stage:
		0:
			w.goal = "E   Exit the %s   /   Leave it parked here" % w.car.MODELS[w.car.model]
			_guide(w,DESK,"NIA")
		1:
			_guide(w,DESK,"NIA")
			w.goal = "Pass the bollards and turn left   /   E at the manifest"
			if w.index==9:
				w.fraction = fmod(w.time,3.0)/3
				w.illicit = not _in_sync(w.time)
				w.meter = "SYNC NOW   /   E" if not w.illicit else "WAIT FOR GREEN"
				w.goal = "Meet Nia at SYNC   /   Tap E on green to avoid the alarm"
		2:
			w.illicit = true
			if w.index==8:
				_guide(w,CASES[code],NAMES[code])
				w.goal = "Find the %s case   /   Press E with Nia beside it" % NAMES[code]
			else:
				_guide(w,VAULT,"TAPES")
				var near: bool = job.player.position.distance_to(VAULT)<3 and route.is_empty()
				hold = hold+dt if near else 0.0
				w.goal = "Follow Nia   /   Stay by the tapes for 4 s while she packs"
				w.fraction = hold/4
				if hold>=4:
					_collect(w)
		3:
			_guide(w,w.car.position,w.car.MODELS[w.car.model].to_upper())
			w.goal = "Retrace your steps to Soko   /   "+("Wait for Nia" if not route.is_empty() else "E at the door to escape")
		4:
			var north: float = -w.car.position.z
			w.goal = "Drive east, turn left onto A2 and head north" if north<320 else "Reach the gold arch   /   %d m   •   Shift + W" % ceili(900-north)
			w.fraction = (north-250)/650
			if north>=900:
				w.points = 600 if alarm else 1000
				w._finish(absf(w.car.position.x-325)<=5,"Crew extracted at A2." if absf(w.car.position.x-325)<=5 else "Missed the extraction lane.")
