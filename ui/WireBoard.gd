extends Control

const BRIEFS := [
	"Carry a pirate broadcast through six gates. Get 8 signal bars.",
	"Record a matatu's missing verse. Trail it at 15–50 m for 12 s.",
	"Slide 10 m around the right turn and finish on the bridge.",
	"Shake the helicopter, coast for 2 s, then exit at 180+ km/h."
]
const TIPS := [
	"Mint gives 1. Gold gives 2 above 120 km/h.",
	"Match its speed. Let it pull away if you get too close.",
	"Enter the mint gate near 55 km/h. Hold W + Space + D.",
	"Floor it to draw air support. Follow A1 through the tunnel."
]
const TEAL := Color("63f4d3")
const GOLD := Color("ffbc5f")
const PAPER := Color("f2f7ff")
const MUTED := Color("a4bbcd")
var jobs
var card := StyleBoxFlat.new()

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
	if jobs.running():
		_meter()
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("00081188"))
	var h := 504 if jobs.menu else 232
	draw_set_transform((size-Vector2(770,h))*0.5)
	draw_style_box(card,Rect2(0,0,770,h))
	for i in 17:
		var bar := 5+absf(sin(i*1.24))*22
		draw_rect(Rect2(30+i*4,41-bar/2,2,bar),TEAL)
	_text(114,49,"NIGHT WIRE",24,PAPER)
	if jobs.menu:
		_text(530,46,"JUNCTION   /   00:17",16,TEAL)
		_text(32,83,"Rebuild the station mix. Each first clear unlocks a track, cash and 10 REP.",16,MUTED)
		for i in 4:
			var y := 104+i*83
			draw_rect(Rect2(25,y,720,76),Color("112939"))
			draw_rect(Rect2(25,y,4,76),TEAL if jobs.best[i] else GOLD)
			_text(45,y+46,str(i+1),24,TEAL)
			_text(86,y+30,jobs.TITLES[i],21,PAPER)
			_text(86,y+56,BRIEFS[i],16,MUTED)
			var award := "Best %d" % jobs.best[i] if jobs.best[i] else "KSh %d" % jobs.PAY[i]
			_text(615,y+30,award,16,TEAL if jobs.best[i] else GOLD)
			_text(615,y+56,jobs.radio.PARTS[i].to_upper(),13,MUTED)
		_text(32,473,"1 – 4   Tune in       B   Close       J   "+("Mute" if jobs.radio.enabled else "Unmute"),17,PAPER)
		_text(493,473,"KSh %d     /     %d REP" % [jobs.job.ksh,jobs.job.reputation],16,TEAL)
	else:
		var i: int = jobs.index
		_text(540,47,jobs.TITLES[i].to_upper(),18,GOLD)
		if jobs.result=="":
			_text(32,99,BRIEFS[i],20,PAPER)
			_text(32,136,TIPS[i],18,MUTED)
			_text(32,195,"ON AIR IN   %d" % ceili(jobs.countdown),23,TEAL)
		else:
			_text(32,93,jobs.result,23,TEAL if jobs.result.begins_with("TRANSMISSION") else GOLD)
			var lines: PackedStringArray = jobs.summary.split("\n")
			for j in lines.size():
				_text(32,128+26*j,lines[j],18,PAPER)
			_text(32,201,"T   Retry          B   Missions          Q   Return to garage",17,MUTED)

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
	draw_set_transform(Vector2(24,170))
	draw_rect(Rect2(0,0,300,62),Color("061522e6"))
	draw_string(ThemeDB.fallback_font,Vector2(0,25),station,HORIZONTAL_ALIGNMENT_CENTER,300,16,tint)
	for i in 32:
		var filled := i<roundi(32*clampf(fraction,0,1))
		var height := 6+absf(sin(i*1.65+jobs.time*5))*12 if filled else 5.0
		draw_rect(Rect2(23+i*8,44-height/2,5,height),tint if filled else Color("486173"))
