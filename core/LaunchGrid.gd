extends RefCounted

# Reliable race control on the existing trusted LAN. No changes to pose packets.
# Times are self-reported. The host locks the roster and publishes the standings.
const MAGIC := 0x4e554003
const SIZE := 36
const READY := 1
const WITHDRAW := 2
const FINISH := 3
const STATE := 4
# Optional reliable reports at 100, 200 and 300 m. The finish still uses FINISH.
const FIRST_MARK := 5
const SPLITS := 8
const DNF := 65535
const LIMIT := 30000
const COUNTDOWN := 3000
var net
var heat := 0
var lanes := []
var times := []
var marks := []
var splits_dirty := false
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
	elif kind>=FIRST_MARK and kind<SPLITS:
		if round_id!=heat or slot<0 or times[slot]!=0:
			return
		var index := kind-FIRST_MARK+1
		var prior: int = marks[slot][index-1]
		if marks[slot][index] or (index>1 and not prior) or ms<=prior or ms>=LIMIT:
			return
		if ms>=index*1000 and Time.get_ticks_msec()>=go+ms-500:
			marks[slot][index] = ms
			splits_dirty = true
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
	_reset_marks()
	waiting.clear()
	ready_count = 0
	go = now+COUNTDOWN
	dirty = true

func _reset_marks() -> void:
	marks.clear()
	for i in lanes.size():
		marks.append([0,0,0,0])
	splits_dirty = false

# Up to nine cumulative times fit in one existing 36-byte control packet.
# A snapshot also lets a late spectator see all the earlier splits.
func _send_marks() -> void:
	var data := _packet(SPLITS)
	for slot in marks.size():
		for i in 3:
			data.encode_u16(12+6*slot+2*i,marks[slot][i+1])
	_send(data)

func _receive_marks(data: PackedByteArray) -> void:
	var next := []
	for slot in marks.size():
		var row := [0]
		for i in 3:
			var ms := data.decode_u16(12+6*slot+2*i)
			if marks[slot][i+1] and marks[slot][i+1]!=ms:
				return
			if ms and (ms<(i+1)*1000 or ms>=LIMIT or ms<=row[i] or (i>0 and not row[i])):
				return
			row.append(ms)
		next.append(row)
	marks = next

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
		# Resend on roster changes, including a spectator joining mid-race.
		splits_dirty = marks.any(func(row): return row[1]>0)
	if splits_dirty and not net.clients.is_empty():
		_send_marks()
		splits_dirty = false

func receive(sender: int,data: PackedByteArray) -> void:
	var kind := data.decode_u32(4)
	var round_id := data.decode_u32(8)
	var value := data.decode_u32(12)
	if net.hosting:
		if net.clients.has(sender):
			_command(sender,kind,round_id,value)
		return
	if sender==1 and kind==SPLITS and round_id==heat:
		_receive_marks(data)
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
	if round_id==heat and ids!=lanes:
		return
	ready_count = value
	lanes = ids
	if round_id>heat:
		go = Time.get_ticks_msec()+COUNTDOWN
		_reset_marks()
	heat = round_id
	times = results

func sector_ms(slot: int, sector: int) -> int:
	var start: int = marks[slot][sector]
	var end: int = times[slot] if sector==3 else marks[slot][sector+1]
	if times[slot]==DNF or (sector>0 and not start) or end<=start:
		return 0
	return end-start

func fastest_rival(slot: int, sector: int) -> int:
	var fastest := -1
	var best := LIMIT+1
	for other in lanes.size():
		if other==slot:
			continue
		var ms := sector_ms(other,sector)
		if ms>0 and ms<best:
			fastest = other
			best = ms
	return fastest

# Competition ranking at millisecond precision. Shared places skip the next
# position, and a result is provisional until every lane has reported.
func place(slot: int) -> String:
	var ms: int = times[slot]
	if ms==DNF:
		return "DNF"
	if not ms:
		return "Racing"
	var rank := 1
	for other in times:
		if other and other<ms:
			rank += 1
	return ("T" if times.count(ms)>1 else "P")+str(rank)

func verdict() -> String:
	if live():
		return "Live"
	var winners := PackedStringArray()
	var second := DNF
	var best := DNF
	for slot in times.size():
		var ms: int = times[slot]
		if ms==DNF:
			continue
		if ms<best:
			second = best
			best = ms
			winners.clear()
		if ms==best:
			winners.append("L%d" % (slot+1))
		else:
			second = mini(second,ms)
	if winners.is_empty():
		return "No finishers"
	if winners.size()>1:
		return " + ".join(winners)+" tied for first"
	if second==DNF:
		return winners[0]+" only finisher"
	return "%s wins by %.3f s" % [winners[0],(second-best)*0.001]

func standings() -> String:
	# Show the furthest timed stripe until the first finisher reports.
	var stripe := 0
	if live():
		for slot in lanes.size():
			if times[slot]==DNF:
				continue
			if times[slot]:
				stripe = 0
				break
			while stripe<3 and marks[slot][stripe+1]:
				stripe += 1
	var board := times
	if stripe:
		board = times.duplicate()
		for slot in lanes.size():
			if times[slot]!=DNF:
				board[slot] = marks[slot][stripe]
	var order := []
	for i in lanes.size():
		order.append(i)
	order.sort_custom(func(a,b):
		var x: int = board[a] if board[a] else LIMIT+1
		var y: int = board[b] if board[b] else LIMIT+1
		return x<y or (x==y and a<b))
	var entries := PackedStringArray()
	for i in order:
		var who := "YOU" if lanes[i]==net.peer.get_unique_id() else "L%d" % (i+1)
		var mark := "..." if not board[i] else ("DNF" if board[i]==DNF else "%.3f" % (board[i]/1000.0))
		entries.append(who+" "+mark)
	return ("%d m   " % (stripe*100) if stripe else "")+"    /    ".join(entries)
