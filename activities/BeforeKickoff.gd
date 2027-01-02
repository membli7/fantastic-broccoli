extends Node

const Store = preload("res://core/SaveStore.gd")
const Events = preload("res://activities/Challenges.gd")
var events: Events
var lights := preload("res://vehicles/AdaptiveLights.gd").new()
var sprint := preload("res://activities/RidgeSprint.gd").new()
@onready var gates := preload("res://world/RidgeGates.gd").new()
@onready var convoy = $"../Convoy"
const DESK := Vector3(42,0,-80)
const BALL := Vector3(43,0,-75)
const ORGANIZER := Vector3(269,1.2,-210)
const PARK := Vector3(305,0,-250)
const GATE := Vector3(284,1.2,-224)
const TITLES := ["Meet the dispatcher at the garage", "Collect the match ball", "Drive to the market approach", "Park at Soko and walk onto the pitch", "Give the ball to the organizer", "Free roam"]
var slot := "user://midnight-slot1.json"
@onready var drive_audio := preload("res://core/DriveAudio.gd").new()
@onready var story := preload("res://activities/LastLight.gd").new()
@onready var police := preload("res://activities/Police.gd").new()
@onready var jobs := preload("res://activities/NightJobs.gd").new()
var store: Store
var step := 0
var paid := false
var ksh := 0
var fines_due := 0
var reputation := 0
var elapsed := 0.0
var best_ms := 0
var initialized := false
var _timer := 0.0
var _was_driving := false
var _message := ""
var _message_time := 0.0
@onready var transfer = $"../Transfer"
@onready var player := $"../World/Player" as CharacterBody3D
@onready var car := $"../World/Hatchback" as RigidBody3D
@onready var district := $"../World/District"
@onready var hud := $"../YardHUD"
@onready var objective := Label.new()
@onready var marker := Label3D.new()
@onready var ball := MeshInstance3D.new()


func _ready() -> void:
	store = Store.new(slot)
	transfer.activity = interact
	transfer.activity_hint = hint
	transfer.controls.recall_allowed = _can_recall
	transfer.car_recalled.connect(checkpoint)
	_build()
	district.add_child(gates)
	events = Events.new()
	events.name = "Challenges"
	add_child(events)
	events.setup(self)
	add_child(story)
	story.setup(self)
	add_child(police)
	police.setup(self)
	add_child(jobs)
	jobs.setup(self)
	add_child(drive_audio)
	$"../Session/GameInput".pause_changed.connect(_pause)


func _build() -> void:
	hud.add_child(objective)
	objective.position = Vector2(24,22)
	objective.add_theme_font_size_override("font_size",17)
	objective.add_theme_color_override("font_color",Color("fff0cc"))
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("112635ed")
	panel.set_content_margin_all(13)
	panel.set_corner_radius_all(6)
	panel.border_width_left = 4
	panel.border_color = Color("ffb424")
	objective.add_theme_stylebox_override("normal",panel)
	objective.mouse_filter = Control.MOUSE_FILTER_IGNORE
	district.add_child(marker)
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.layers = 2
	marker.no_depth_test = true
	marker.fixed_size = true
	marker.pixel_size = 0.001
	marker.font_size = 32
	marker.modulate = Color("ffca55")
	marker.outline_size = 10
	district.add_child(ball)
	var sphere := SphereMesh.new()
	sphere.radius = 0.16
	sphere.height = 0.32
	ball.mesh = sphere
	ball.position = BALL + Vector3.UP*0.18
	for location in [DESK,ORGANIZER]:
		var person := Node3D.new()
		var shirt := Color("119e96") if location == DESK else Color("da4c24")
		var skin := Color("8c4e32")
		var navy := Color("172737")
		district.add_child(person)
		person.position = location
		person.rotation.y = PI/2 if location == DESK else PI/4
		_piece(person,Vector3(0,1.14,0),Vector3(0.47,0.6,0.31),shirt)
		_piece(person,Vector3(0,1.31,0),Vector3(0.48,0.085,0.32),Color("fff0bc"))
		_piece(person,Vector3(0,1.59,0),Vector3(0.31,0.34,0.3),skin)
		_piece(person,Vector3(0,1.75,0),Vector3(0.34,0.12,0.32),navy)
		_piece(person,Vector3(0,1.7,0.2),Vector3(0.34,0.04,0.14),shirt)
		for s in [-1,1]:
			_piece(person,Vector3(0.12*s,0.48,0),Vector3(0.21,0.81,0.27),navy)
			_piece(person,Vector3(0.12*s,0.08,0.04),Vector3(0.21,0.16,0.33),Color("f5eacf"))
			_piece(person,Vector3(0.31*s,1.27,0),Vector3(0.16,0.29,0.24),shirt)
			_piece(person,Vector3(0.31*s,0.94,0),Vector3(0.14,0.37,0.18),skin)
			_piece(person,Vector3(0.07*s,1.6,0.154),Vector3(0.038,0.04,0.01),navy)
		preload("res://core/RigidVisual.gd").combine(person,100)
		var nameplate := Label3D.new()
		nameplate.visibility_range_end = 45
		nameplate.text = "DISPATCH" if location == DESK else "ORGANIZER"
		nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		person.add_child(nameplate)
		nameplate.position.y = 2.15


func _piece(parent: Node3D, offset: Vector3, size: Vector3, tint: Color) -> void:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	part.mesh = mesh
	part.material_override = material
	parent.add_child(part)
	part.position = offset


func _near(point: Vector3) -> bool:
	return player.global_position.distance_to(point) <= 2.0


func _can_recall() -> bool:
	return story.player_at_garage() and jobs.garage_available() and not car.freeze \
			and (player.position.distance_to(car.position)>4 or car.global_basis.y.y<0.7)


func hint() -> String:
	if not initialized or transfer.seated or store.locked or story.stage or story.menu or jobs.busy():
		return ""
	if step == 5 and events.offer() != "":
		return events.offer()
	if step in [0,5] and _near(DESK):
		return "Replay Before Kickoff" if paid else "Accept Before Kickoff"
	if step == 1 and _near(BALL):
		return "Collect match ball"
	if step == 4 and _near(ORGANIZER):
		return "Hand over ball"
	return ""


func interact() -> bool:
	if jobs.heist_live():
		return jobs.raid.interact(jobs)
	if jobs.busy() or story.menu or (story.stage==2 and story.countdown>0):
		return true
	if story.stage:
		return false
	if step == 5 and not store.locked and events.interact():
		return true
	if hint().is_empty():
		return false
	_advance(1 if step == 5 else step + 1)
	return true


func _credit(record: Dictionary, amount: int, rep: int) -> String:
	var payment := mini(record.fines_due, floori(amount*0.5))
	record.fines_due -= payment
	record.ksh += amount-payment
	record.reputation += rep
	var receipt := "+KSh %d   +%d REP" % [amount-payment,rep]
	if payment:
		receipt += "   /   KSh %d to fines" % payment
	return receipt


func save_reward(amount: int, rep: int) -> String:
	if not initialized or transfer.ticket or store.locked:
		return ""
	var record := _snapshot()
	var receipt := _credit(record,amount,rep)
	if not store.save(record):
		return ""
	ksh = record.ksh
	fines_due = record.fines_due
	reputation = record.reputation
	return receipt


func _advance(next: int) -> void:
	var first := next == 5 and not paid
	var receipt := ""
	var record := _snapshot()
	record.step = next
	record.items = ["match_ball"] if next in [2,3,4] else []
	if next == 1:
		record.elapsed_ms = 0
	if next == 5:
		if first:
			record.completed.append(Store.JOB)
			record.claimed.append(Store.JOB)
			receipt = _credit(record,500,10)
		var time := maxi(1,roundi(elapsed*1000))
		record.best_ms = time if best_ms == 0 else mini(time,best_ms)
	if not store.save(record):
		_warn("Save failed. Progress unchanged.")
		return
	_apply(record)
	if next == 5:
		_warn("Delivered   "+receipt if first else "Replay complete   Best %.1f s" % (best_ms/1000.0))


func _warn(text: String) -> void:
	_message = text
	_message_time = 4.0


func _in_lot() -> bool:
	return Rect2(300.5,239,20.5,22).has_point(Vector2(car.position.x,-car.position.z)) and car.linear_velocity.length() < 0.5


func _physics_process(delta: float) -> void:
	if not initialized:
		_restore()
		initialized = true
		events.resume()
		story.resume()
		district.get_node("StreetLife").clear_restored_positions()
		_was_driving = transfer.seated
		_display()
		return
	lights.tick(self,delta)
	if transfer.ticket:
		sprint.reset()
		gates.hide()
		return
	if step in [1,2,3,4]:
		elapsed += delta
	if store.locked:
		_display()
		return
	events.tick(delta)
	story.tick(delta)
	jobs.tick(delta)
	_sprint(delta)
	if step == 2 and transfer.seated and Rect2(300,239,38,22).has_point(Vector2(car.position.x,-car.position.z)):
		_advance(3)
	elif step == 3 and not transfer.seated and _in_lot() and player.is_on_floor() and player.position.y > 1.1 and Rect2(205,175,80,60).has_point(Vector2(player.position.x,-player.position.z)):
		_advance(4)
	_timer += delta
	_message_time -= delta
	if _timer >= 10 or _was_driving != transfer.seated:
		_timer = 0
		_was_driving = transfer.seated
		checkpoint()
	_display()


func _sprint(delta: float) -> void:
	var point := car.position
	if not transfer.seated or car.freeze or not story.available() or story.stage or story.menu or story.mobile \
			or not police.patrols.is_empty() or absf(point.x-sprint.A1)>20 or -point.z<320 or -point.z>1900:
		sprint.reset()
		gates.hide()
		return
	var heading := car.global_basis.z.z
	gates.visible = -point.z<1320
	if gates.visible:
		gates.orient(heading>0)
	if sprint.sample(point,heading,delta,convoy.session if convoy.peer else 0):
		convoy.submit(sprint.last_ms,sprint.session)
		if sprint.last_ms==sprint.best_ms and not checkpoint():
			sprint.result += "   /   Unsaved"

func _display() -> void:
	ball.visible = step < 2
	var target: Vector3 = [DESK,BALL,PARK,GATE,ORGANIZER,DESK][step]
	var goal: String = TITLES[step]
	if step == 2 and not transfer.seated:
		target = car.position
		goal = "Enter your car"
	if step == 3 and not _in_lot():
		target = PARK
		if not transfer.seated:
			target = car.position
			goal = "Return to the car and park at Soko"
	if step == 3 and _in_lot():
		goal = "Leave the car and take the stairs or ramp" if transfer.seated else "Reach the pitch by stairs or ramp"
	if step == 5:
		goal = "Passing gates at pitch   /   Relay at Soko   /   Replay at garage"
	var distance := roundi(player.position.distance_to(target))
	marker.visible = step != 5 and distance > 2
	marker.position = target + Vector3.UP*3.1
	marker.text = "%d m\nv" % distance
	if store.locked:
		goal = "Save protected   /   Progress disabled"
	elif _message_time > 0:
		goal = _message
	var caption := "BEFORE KICKOFF    /    KSh %d    /    REP %d\n%s" % [ksh,reputation,goal]
	if events.active != "" and not store.locked:
		caption = events.status()
	elif step == 5 and _message_time <= 0 and not store.locked:
		caption = "JUNCTION   /   KSh %d   /   REP %d   /   Best %.1f s\n%s" % [ksh,reputation,best_ms/1000.0,goal]
	if story.available():
		caption = story.status()
		marker.visible = story.target.is_finite() and story.target.distance_to(player.position)>2
		if marker.visible:
			marker.position = story.target+Vector3.UP*(7.0 if story.stage==2 else 3.1)
			marker.text = "%d m\nv" % roundi(story.target.distance_to(player.position))
		if _message_time>0:
			caption += "\n"+_message
	if jobs.busy():
		caption = jobs.status()
		marker.hide()
	elif jobs.can_open():
		if transfer.controls.pad_device>=0:
			caption += "\nD-pad up   Radio jobs     •     D-pad left   Night Stakes"
		else:
			caption += "\n[B] Jobs • Heists • Auctions    [V] Workshop    [U] Street races"
		if jobs.grid_action()=="queue":
			var ready: int = convoy.grid.ready_count
			caption += "\n%s  A2 GRID    /    %s" % [jobs.grid_key(),"%d ready" % ready if ready else "Invite convoy"]
		elif convoy.peer and convoy.grid.live():
			caption += "\n%s  WATCH A2   /   %s" % [jobs.grid_key(),convoy.grid.standings()]
	elif convoy.peer and convoy.grid.ready_count>0 and story.available() and not story.stage and not story.menu and not story.mobile and police.patrols.is_empty():
		caption += "\nA2 GRID   /   %d ready at Junction Garage" % convoy.grid.ready_count
	if fines_due>0 and not jobs.busy() and events.active=="" and story.stage==0:
		caption += "\nFines due   KSh %d   /   Up to 50%% of payouts" % fines_due
	var ridge := sprint.caption(car.global_basis.z.z)
	if ridge!="" and not store.locked and _message_time<=0:
		caption = ridge
		marker.hide()
		var board: String = convoy.standings()
		if board!="":
			caption += "\n"+board
	if objective.text != caption:
		objective.text = caption
		objective.reset_size()


func _pause(value: bool) -> void:
	if value:
		checkpoint()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and initialized:
		checkpoint()


func checkpoint() -> bool:
	if not initialized or transfer.ticket or store.locked:
		return false
	if not store.save(_snapshot()):
		_warn("Unable to save progress")
		return false
	return true


func _pose(body: Node3D, yaw: float) -> Array:
	return [body.position.x,body.position.y,body.position.z,yaw]


func _snapshot() -> Dictionary:
	var data := {
		"ridge_ms":sprint.best_ms, "ridge_split":sprint.best_split,
		"passing_best":events.passing_best, "relay_ms":events.relay_ms, "event":events.active,
		"return_car":events.return_car, "return_player":events.return_player,
		"schema":Store.VERSION, "slot":"slot1", "timestamp":int(Time.get_unix_time_from_system()),
		"district":"junction_estate", "spawn":"garage", "job":Store.JOB, "step":step,
		"items":["match_ball"] if step in [2,3,4] else [],
		"claimed":[Store.JOB] if paid else [], "completed":[Store.JOB] if paid else [],
		"ksh":ksh, "fines_due":fines_due, "reputation":reputation, "elapsed_ms":roundi(elapsed*1000), "best_ms":best_ms,
		"mode":"driving" if transfer.seated else "foot", "vehicle":Store.CAR,
		"car":_pose(car,car.rotation.y) if car.global_basis.y.y > 0.7 else [],
		"player":_pose(player,player.get_node("Runner").rotation.y)
	}
	if events.active != "" and events.result != "":
		data.event = ""
		data.mode = "foot"
		data.player = events.return_player
		data.car = events.return_car
	story.write(data)
	jobs.write(data)
	return data


func _apply(record: Dictionary) -> void:
	step = int(record.step)
	ksh = int(record.ksh)
	fines_due = int(record.get("fines_due",0))
	reputation = int(record.reputation)
	paid = record.claimed.has(Store.JOB)
	best_ms = int(record.best_ms)
	elapsed = float(record.elapsed_ms)/1000.0


func _safe(values: Variant, vehicle: bool) -> bool:
	if not values is Array or values.size() != 4:
		return false
	for value in values:
		if not (value is float or value is int) or not is_finite(value) or absf(value) > 4700:
			return false
	var point := Vector3(values[0],values[1],values[2])
	if not Rect2(2,2,396,4696).has_point(Vector2(point.x,-point.z)) or point.y < -0.1 or point.y > 2.1:
		return false
	var space := car.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(point+Vector3.UP,point+Vector3.DOWN*2,1)
	var hit := space.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y < 0.8:
		return false
	var height: float = hit.position.y
	if absf(point.y-height-(0.62 if vehicle else 0.0)) > 0.35:
		return false
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = 1
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.88,1.45,4.05) if vehicle else Vector3(0.68,1.8,0.68)
	query.shape = shape if vehicle else player.get_node("CollisionShape3D").shape
	point.y = height + (0.96 if vehicle else 0.95)
	query.transform = Transform3D(Basis(Vector3.UP,values[3]),point)
	if not space.intersect_shape(query,1).is_empty():
		return false
	values[1] = height + (0.64 if vehicle else 0.04)
	return true


func _restore() -> void:
	var record := store.load_slot()
	if record.is_empty():
		return
	_apply(record)
	story.load_record(record)
	jobs.load_record(record)
	events.load_scores(record)
	sprint.load_record(record)
	if store.recovered:
		_warn("Recovered the last valid backup")
	var pose = record.get("car")
	var foot = record.get("player")
	if record.get("vehicle") != Store.CAR or record.get("spawn") != "garage" or not _safe(pose,true):
		_warn("Vehicle unavailable. Returned to garage.")
		return
	car.call("park")
	car.global_transform = Transform3D(Basis(Vector3.UP,pose[3]),Vector3(pose[0],pose[1],pose[2]))
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	if record.mode == "driving":
		transfer.restore_driver()
		return
	if _safe(foot,false):
		var at := Vector3(foot[0],foot[1],foot[2])
		var relative := car.to_local(at)
		if absf(relative.x) > 1.3 or absf(relative.z) > 2.42:
			player.global_position = at
			player.get_node("Runner").rotation.y = foot[3]
			return
	car.global_transform = district.get_node("CarSpawn").global_transform.translated(Vector3.UP*0.64)
	_warn("Player position unavailable. Returned to garage.")
