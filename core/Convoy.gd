extends Node

# Private ENet transport. Never attach to SceneMultiplayer or accept RPCs.
const Grid = preload("res://core/LaunchGrid.gd")
var grid := Grid.new(self)
const Rider = preload("res://vehicles/ConvoyRider.gd")
const PORT := 27103
const MAGIC := 0x4e550001
const Sprint = preload("res://activities/RidgeSprint.gd")
const SCORE := 0x4e554001
const STYLE := 0x4e554002
const TRIM := 0x4e554004
const WEAVE_SCORE := 0x4e554003
const Weave = preload("res://activities/NeonWeave.gd")
const SIZE := 44
const INTERVAL := 0.05
const STALE := 1500
const TIMEOUT := 5000

@onready var transfer = $"../Transfer"
var scores := {}
var weave_scores := {}
var weave_board := ""
var weave_target := 0
var session := 0
var score_timer := 0.0
var board := ""
var peer: ENetMultiplayerPeer
var hosting := false
var host_delayed := false
var status := "Offline"
var riders := {}
var samples := {}
var clients := []
var last_seen := {}
var started := 0
var elapsed := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)

func host() -> void:
	leave()
	peer = ENetMultiplayerPeer.new()
	if peer.create_server(PORT,2)!=OK:
		leave("Cannot host  /  UDP %d unavailable" % PORT)
		return
	session += 1
	hosting = true
	peer.peer_connected.connect(func(id):
		clients.append(id)
		# A driver joining after the invitation must see the waiting count too.
		grid.dirty = true)
	peer.peer_disconnected.connect(_disconnected)
	status = "Hosting  /  UDP %d" % PORT
	set_process(true)

func valid_host(address: String) -> bool:
	return address.is_valid_ip_address() and not address.contains(":") and address!="0.0.0.0"

func join(address: String) -> void:
	leave()
	if not valid_host(address):
		status = "Enter the host's IPv4 address"
		return
	peer = ENetMultiplayerPeer.new()
	if peer.create_client(address,PORT)!=OK:
		leave("Cannot connect  /  Check address")
		return
	session += 1
	started = Time.get_ticks_msec()
	status = "Connecting to "+address
	set_process(true)

func _disconnected(id: int) -> void:
	grid.departed(id)
	clients.erase(id)
	_remove(id)

func _remove(id: int) -> void:
	if riders.has(id):
		riders[id].queue_free()
		riders.erase(id)
	if scores.erase(id):
		_update_board()
	if weave_scores.erase(id):
		_update_weave()
	samples.erase(id)
	last_seen.erase(id)

func leave(message := "Offline") -> void:
	set_process(false)
	if peer:
		peer.close()
		peer = null
	for id in riders.keys():
		_remove(id)
	scores.clear()
	weave_scores.clear()
	_update_weave()
	board = ""
	score_timer = 0.0
	clients.clear()
	grid = Grid.new(self)
	hosting = false
	host_delayed = false
	status = message
	elapsed = 0.0

func _exit_tree() -> void:
	leave()

# One fixed-size sample: protocol, sender, appearance, position, rotation, stride.
func _local_sample() -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(SIZE)
	data.encode_u32(0,MAGIC)
	data.encode_u32(4,peer.get_unique_id())
	var car = transfer.car
	var actor: Node3D = car if transfer.seated else transfer.player.runner
	data[8] = int(transfer.seated) | (int(get_tree().paused)<<1) | (int(car.get_node("Bodywork").brake_lights.visible)<<2)
	data[9] = car.model
	data[10] = car.workshop.builds[car.model][0]
	data[11] = car.workshop.builds[car.model][1]
	var rotation := actor.global_basis.get_rotation_quaternion()
	for i in 3:
		data.encode_float(12+i*4,actor.global_position[i])
	for i in 4:
		data.encode_float(24+i*4,[rotation.x,rotation.y,rotation.z,rotation.w][i])
	data.encode_float(40,transfer.player.runner.swing)
	return data

func _receive(data: PackedByteArray, sender: int, now: int) -> void:
	if data.size()!=SIZE or data.decode_u32(0)!=MAGIC:
		return
	var id := data.decode_u32(4)
	if id<1 or id>2147483647 or id==peer.get_unique_id():
		return
	if (hosting and (sender!=id or not clients.has(id))) or (not hosting and sender!=1):
		return
	if not riders.has(id) and riders.size()>=2:
		return
	if data[8]>7 or data[9]>3 or data[10]>8 or data[11]>3:
		return
	var pos := Vector3(data.decode_float(12),data.decode_float(16),data.decode_float(20))
	var q := Quaternion(data.decode_float(24),data.decode_float(28),data.decode_float(32),data.decode_float(36))
	var swing := data.decode_float(40)
	if not pos.is_finite() or pos.length()>100000 or not q.is_finite() or absf(q.length_squared()-1)>0.01:
		return
	if not is_finite(swing) or absf(swing)>1:
		return
	if not riders.has(id):
		var rider := Rider.new()
		transfer.car.get_parent().add_child(rider)
		rider.setup(id,transfer)
		riders[id] = rider
	riders[id].update_pose(Transform3D(q.normalized(),pos),data,swing)
	last_seen[id] = now
	if hosting:
		samples[id] = data
	elif id==1:
		status = "Connected"

func _process(delta: float) -> void:
	peer.poll()
	var now := Time.get_ticks_msec()
	if peer.get_connection_status()==MultiplayerPeer.CONNECTION_DISCONNECTED:
		leave("Session ended  /  Offline")
		return
	for i in mini(peer.get_available_packet_count(),64):
		var sender := peer.get_packet_peer()
		var packet := peer.get_packet()
		if packet.size()==Grid.SIZE and packet.decode_u32(0)==Grid.MAGIC:
			grid.receive(sender,packet)
			continue
		if packet.size()==12:
			var id := packet.decode_u32(4)
			var value := packet.decode_u32(8)
			match packet.decode_u32(0):
				SCORE: _accept_score(sender,id,value)
				WEAVE_SCORE: _accept_weave(sender,id,value)
				STYLE: _accept_style(sender,id,value,now)
				TRIM: _accept_trim(sender,id,value,now)
			continue
		if hosting:
			_receive(packet,sender,now)
		elif sender==1 and packet.size() in [SIZE,2*SIZE] and packet.decode_u32(4)==1 and packet.decode_u32(0)==MAGIC:
			# Every host packet contains the full roster except the recipient.
			_receive(packet.slice(0,SIZE),sender,now)
			var other := packet.decode_u32(SIZE+4) if packet.size()==2*SIZE else 0
			for id in riders.keys():
				if id!=1 and id!=other:
					_remove(id)
			if other>1:
				_receive(packet.slice(SIZE),sender,now)
	if not hosting:
		var age: int = now-last_seen.get(1,started)
		if age>TIMEOUT:
			leave("Host timed out  /  Offline")
			return
		# A roster comes from one host packet. Keep the last valid timestamp
		# and scores until timeout, even in sessions older than TIMEOUT.
		host_delayed = last_seen.has(1) and age>STALE
		if host_delayed:
			status = "Waiting for host  /  %.1f s to timeout" % ((TIMEOUT-age)*0.001)
	for id in riders.keys():
		if host_delayed:
			riders[id].hide()
			riders[id].first = true
		elif now-last_seen[id]>STALE:
			_remove(id)
		else:
			riders[id].advance(delta,transfer.car if transfer.seated else transfer.player)
	if peer.get_connection_status()!=MultiplayerPeer.CONNECTION_CONNECTED:
		return
	grid.poll(now)
	elapsed += delta
	if elapsed<INTERVAL:
		return
	elapsed = fmod(elapsed,INTERVAL)
	peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED
	score_timer -= INTERVAL
	if score_timer<=0:
		score_timer = 0.5
		_send_updates()
	var local := _local_sample()
	if not hosting:
		peer.set_target_peer(1)
		peer.put_packet(local)
		return
	for recipient in clients:
		var roster := local.duplicate()
		for id in samples:
			if id!=recipient:
				roster.append_array(samples[id])
		peer.set_target_peer(recipient)
		peer.put_packet(roster)

# Session-only, self-timed competition among trusted players. Separate messages
# leave the 44-byte pose format intact. No score grants money or unlocks.
func _from_rider(sender: int,id: int) -> bool:
	return riders.has(id) and sender==(id if hosting else 1)

func _accept_style(sender: int,id: int,value: int,now: int) -> void:
	if _from_rider(sender,id):
		riders[id].apply_style(value,now)

func _accept_trim(sender: int,id: int,value: int,now: int) -> void:
	if _from_rider(sender,id):
		riders[id].apply_trim(value,now)

func _accept_score(sender: int,id: int,ms: int) -> void:
	if _from_rider(sender,id):
		_score(id,ms)

func _score(id: int,ms: int) -> void:
	if ms>=Sprint.MIN_MS and ms<=Sprint.MAX_MS and ms<scores.get(id,Sprint.MAX_MS+1):
		scores[id] = ms
		_update_board()

func submit(ms: int,started_in: int) -> void:
	if peer and started_in==session and peer.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED:
		_score(peer.get_unique_id(),ms)
		score_timer = 0.0

# Drift scores are independent of flying sprint times and local save records.
func _accept_weave(sender: int,id: int,points: int) -> void:
	if _from_rider(sender,id):
		_record_weave(id,points)

func _record_weave(id: int,points: int) -> void:
	if points>=Weave.MIN_SCORE and points<=Weave.MAX_SCORE and points>weave_scores.get(id,0):
		weave_scores[id] = points
		_update_weave()

func submit_weave(points: int,started_in: int) -> void:
	if peer and started_in==session and peer.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED:
		_record_weave(peer.get_unique_id(),points)
		score_timer = 0.0

func _update_weave() -> void:
	weave_target = 0
	var order := weave_scores.keys()
	order.sort_custom(func(a,b): return weave_scores[a]>weave_scores[b] or (weave_scores[a]==weave_scores[b] and a<b))
	var entries := PackedStringArray()
	for id in order:
		var driver := "YOU"
		if riders.has(id):
			driver = riders[id].callsign
			weave_target = maxi(weave_target,weave_scores[id])
		entries.append("%s  %d" % [driver,weave_scores[id]])
	weave_board = "    •    ".join(entries)

func _send_updates() -> void:
	if hosting and clients.is_empty():
		return
	var local := peer.get_unique_id()
	_send_value(STYLE,local,transfer.player.runner.code)
	_send_value(TRIM,local,Rider.trim_code(transfer.car))
	if hosting:
		for id in riders:
			_send_value(STYLE,id,riders[id].runner.code)
			if riders[id].trim>=0:
				_send_value(TRIM,id,riders[id].trim)
	for id in scores:
		if not hosting and id!=peer.get_unique_id():
			continue
		_send_value(SCORE,id,scores[id])
	for id in weave_scores:
		if hosting or id==local:
			_send_value(WEAVE_SCORE,id,weave_scores[id])

func _send_value(kind: int,id: int,value: int) -> void:
	var data := PackedByteArray()
	data.resize(12)
	data.encode_u32(0,kind)
	data.encode_u32(4,id)
	data.encode_u32(8,value)
	peer.set_target_peer(0 if hosting else 1)
	peer.put_packet(data)

func standings() -> String:
	return board

func _update_board() -> void:
	if scores.is_empty():
		board = ""
		return
	var order := scores.keys()
	order.sort_custom(func(a,b): return scores[a]<scores[b] or (scores[a]==scores[b] and a<b))
	var entries := PackedStringArray()
	for id in order:
		var nameplate: String = riders[id].callsign if riders.has(id) else "YOU"
		entries.append("%s %.3f" % [nameplate,scores[id]/1000.0])
	board = "LAN   /   "+"    •    ".join(entries)
