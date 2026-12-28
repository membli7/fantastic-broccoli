extends "res://tests/ShiftRun.gd"

func _initialize() -> void:
	slot = "user://comfort-%d.json" % OS.get_process_id()
	var initial := ConfigFile.new()
	initial.set_value("drive","Reduced effects",99)
	initial.save(path)
	await _load_drive()
	var ok := await _exercise()
	if not ok:
		push_error("Comfort failure at "+stage)
	paused = false
	await _cleanup()
	DirAccess.remove_absolute(path)
	if ok:
		print("COMFORT_OK ", "touch" if touch else "desktop")
	quit(0 if ok else 1)

func _exercise() -> bool:
	stage = "invalid preference and pause menu"
	if car.reduced_effects or not await _toggle(prefs.REDUCED) or not car.reduced_effects:
		return false
	stage = "reload"
	await _cleanup()
	await _load_drive()
	if not car.reduced_effects or not "paused" in prefs.caption(3):
		return false
	await _enter()
	var police = job.police
	police._dispatch("Speeding",police.life.lanes[0],Vector2(330,200))
	for reduced in [true,false]:
		stage = "patrol signals and map"
		var sides := {}
		var colors := {}
		for i in 60:
			await physics_frame
			if police.patrols.is_empty() or not police.banner.visible:
				return false
			var unit = police.patrols[0]
			sides[unit.flash_side] = true
			colors[police.blue] = true
			if reduced:
				if unit.flash_side!=0 or police.lamps[0].visible or police.lamps[1].visible:
					return false
				for lens in unit.lenses:
					if lens.emission_energy_multiplier!=1.0:
						return false
		if colors.size()!=(1 if reduced else 2) or sides.size()!=(1 if reduced else 3):
			return false
		stage = "combined boost and helicopter view"
		var rig = transfer.rig
		var effects = car.get_node("DriveEffects")
		car.boosting = true
		rig.air_view = true
		rig.manual_orbit = 0
		rig._physics_process(2.0)
		effects._physics_process(0.01)
		print("Reduced ",reduced," signals ",sides.keys()," FOV ",rig.camera.fov)
		if not is_equal_approx(rig.camera.fov,rig.base_fov+(0 if reduced else 18)):
			return false
		if effects.flame.visible==reduced or is_zero_approx(rig.camera.rotation.x)!=reduced:
			return false
		if reduced and (not await _toggle(prefs.REDUCED) or car.reduced_effects):
			return false
	return true
