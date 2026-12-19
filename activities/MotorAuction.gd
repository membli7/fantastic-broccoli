extends RefCounted

const OPEN := [1200,450,750,1650]
const NOTES := ["Six-speed coupe   •   Balanced","City hatch   •   Quick launch and braking","Sport pickup   •   Highest grip","Midnight GT   •   Long straights"]
var owned := 1
var selected := 0
var lot := -1
var price := 0
var rival_limit := 0
var leading := false
var seconds := 0.0
var reply := 0.0
var message := ""

func close() -> void:
	lot = -1
	message = ""

func choose(job, id: int) -> void:
	if lot>=0:
		return
	if owned & (1<<id):
		if job.jobs.ops.loan.has(id):
			message = "On loan. Return it from the crew roster first."
			return
		var old := selected
		selected = id
		if not job.checkpoint():
			selected = old
			message = "Could not save selection"
			return
		job.car.select_model(id)
		message = job.car.MODELS[id]+" ready outside"
		return
	lot = id
	price = OPEN[id]-50
	rival_limit = OPEN[id]+50*randi_range(1,4+id)
	leading = false
	seconds = 10
	message = "Opening bid   KSh %d" % OPEN[id]

func bid(job) -> void:
	if lot<0 or leading:
		return
	if job.ksh<price+50:
		message = "Insufficient cash   /   Q to withdraw"
		return
	price += 50
	leading = true
	reply = randf_range(0.65,1.6)
	seconds = maxf(seconds,2.5)
	message = "Your bid leads"

func tick(job, dt: float) -> void:
	if lot<0:
		return
	seconds -= dt
	reply -= dt
	if leading and reply<=0 and price+50<=rival_limit:
		price += 50
		leading = false
		seconds = maxf(seconds,3)
		message = "Outbid by the Westlands crew"
	if seconds>0:
		return
	var id := lot
	lot = -1
	if not leading or job.ksh<price:
		message = "Lot lost   /   No charge"
		return
	var old := selected
	selected = id
	owned |= 1<<id
	job.ksh -= price
	if not job.checkpoint():
		selected = old
		owned &= ~(1<<id)
		job.ksh += price
		message = "Save failed   /   Bid refunded"
		return
	job.car.select_model(id)
	message = "Sold to you   /   %s   •   KSh %d" % [job.car.MODELS[id],price]
