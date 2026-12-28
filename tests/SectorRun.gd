extends "res://tests/LaunchRun.gd"

# Repeat the final tick with a finish just before, on, or after the limit.
func _drive_heat() -> bool:
	await _tap(KEY_B)
	await _tap(KEY_6)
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
			run.tick(w,now-w.time)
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
