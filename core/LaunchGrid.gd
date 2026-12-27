extends RefCounted

# Reliable race control on the existing trusted LAN. No changes to pose packets.
# Times are self-reported. The host locks the roster and publishes the standings.
const MAGIC := 0x4e554003
const SIZE := 36
const READY := 1
const WITHDRAW := 2
const FINISH := 3
const STATE := 4
const DNF := 65535
const LIMIT := 30000
const COUNTDOWN := 3000
var net
var heat := 0
var lanes := []
var times := []
var go := 0
var waiting := {}
var ready_count := 0
var dirty := false

func _init(owner_net: Node) -> void:
	net = owner_net

func live() -> bool:
	return times.has(0)

func _packet(kind: int) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(SIZE)
	data.encode_u32(0,MAGIC)
	data.encode_u32(4,kind)
	data.encode_u32(8,heat)
	return data

func _send(data: PackedByteArray) -> void:
	net.peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE
	net.peer.set_target_peer(0 if net.hosting else 1)
	net.peer.put_packet(data)

func request(kind: int,ms := 0) -> void:
	if net.hosting:
		_command(1,kind,heat,ms)
	else:
		var data := _packet(kind)
		data.encode_u32(12,ms)
		_send(data)

func _command(id: int,kind: int,round_id: int,ms: int) -> void:
	var slot := lanes.find(id)
	if kind==READY:
		if not waiting.has(id):
			waiting[id] = true
			dirty = true
	elif kind==WITHDRAW:
		if waiting.erase(id):
			dirty = true
		if slot>=0 and times[slot]==0:
			times[slot] = DNF
			dirty = true
	elif kind==FINISH and round_id==heat and slot>=0 and times[slot]==0:
		if ms==DNF or (ms>=4000 and ms<=LIMIT and Time.get_ticks_msec()>=go+ms-500):
			times[slot] = ms
			dirty = true

func departed(id: int) -> void:
	_command(id,WITHDRAW,heat,0)

# With three connected drivers the host can race the other ready driver.
# Keep the spectator connected and send the same standings to everyone.
func can_start_pair() -> bool:
	return net.hosting and not live() and net.clients.size()==2 and waiting.has(1) and waiting.size()==2

func start_pair() -> void:
	if can_start_pair():
		for id in net.clients:
			if waiting.has(id):
				_start_heat([1,id],Time.get_ticks_msec())
				return

func _start_heat(roster: Array,now: int) -> void:
	heat += 1
	lanes = roster
	times.resize(lanes.size())
	times.fill(0)
	waiting.clear()
	ready_count = 0
	go = now+COUNTDOWN
	dirty = true

func poll(now: int) -> void:
	if not net.hosting:
		return
	if live() and now>go+LIMIT+1500:
		for i in times.size():
			if times[i]==0:
				times[i] = DNF
		dirty = true
	if not live() and not net.clients.is_empty() and waiting.has(1) and net.clients.all(func(id): return waiting.has(id)):
		_start_heat([1]+net.clients,now)
	if dirty:
		dirty = false
		ready_count = waiting.size()
		if net.clients.is_empty():
			return
		var data := _packet(STATE)
		# First lane is always the host. Use its word for the waiting count.
		data.encode_u32(12,ready_count)
		for i in lanes.size():
			if i>0:
				data.encode_u32(12+4*i,lanes[i])
			data.encode_u32(24+4*i,times[i])
		_send(data)

func receive(sender: int,data: PackedByteArray) -> void:
	var kind := data.decode_u32(4)
	var round_id := data.decode_u32(8)
	var value := data.decode_u32(12)
	if net.hosting:
		if net.clients.has(sender):
			_command(sender,kind,round_id,value)
		return
	if sender!=1 or kind!=STATE or round_id<heat or value>3:
		return
	if round_id==0:
		ready_count = value
		return
	var ids := [1,data.decode_u32(16)]
	var third := data.decode_u32(20)
	if third:
		ids.append(third)
	if ids[1]<=1 or (third and (third==1 or third==ids[1])):
		return
	var results := []
	for i in ids.size():
		var ms := data.decode_u32(24+i*4)
		if ms!=0 and ms!=DNF and (ms<4000 or ms>LIMIT):
			return
		results.append(ms)
	ready_count = value
	if round_id>heat:
		go = Time.get_ticks_msec()+COUNTDOWN
	heat = round_id
	lanes = ids
	times = results

func standings() -> String:
	var order := []
	for i in lanes.size():
		order.append(i)
	order.sort_custom(func(a,b):
		var x: int = times[a] if times[a] else DNF+1
		var y: int = times[b] if times[b] else DNF+1
		return x<y or (x==y and a<b))
	var entries := PackedStringArray()
	for i in order:
		var who := "YOU" if lanes[i]==net.peer.get_unique_id() else "L%d" % (i+1)
		var mark := "..." if not times[i] else ("DNF" if times[i]==DNF else "%.3f" % (times[i]/1000.0))
		entries.append(who+" "+mark)
	return "    /    ".join(entries)
