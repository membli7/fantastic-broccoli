extends SceneTree

const Router = preload("res://core/ControlRouter.gd")
const PLAYER = Router.Actor.PLAYER
const VEHICLE = Router.Actor.VEHICLE
const NONE = Router.Actor.NONE
var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _initialize() -> void:
	var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	var main := scene.instantiate()
	root.add_child(main)
	check(main.has_node("World"), "Missing world")
	check(main.find_children("*", "Camera3D").size() == 1, "Expected one camera")
	check(main.get_node("CameraRig/Camera3D").current, "Camera inactive")
	var router := main.get_node("Session/ControlRouter") as Router
	check(router.active_actor() == PLAYER, "Initial control")
	check(router.begin_transfer(PLAYER) == 0, "Invalid exit")
	var cancelled := router.begin_transfer(VEHICLE)
	check(router.finish_transfer(cancelled, false), "Cancel entry")
	check(router.active_actor() == PLAYER, "Entry rollback")
	for cycle in range(20):
		var entry := router.begin_transfer(VEHICLE)
		check(entry > 0 and router.active_actor() == NONE, "Entering")
		check(router.begin_transfer(VEHICLE) == 0, "Repeated entry")
		check(not router.finish_transfer(cancelled, true), "Stale callback")
		check(router.finish_transfer(entry, true), "Commit entry")
		check(not router.finish_transfer(entry, true), "Duplicate commit")
		check(router.active_actor() == VEHICLE, "Driving")
		var blocked := router.begin_transfer(PLAYER)
		check(router.active_actor() == NONE, "Exiting")
		check(router.finish_transfer(blocked, false), "Cancel exit")
		check(router.active_actor() == VEHICLE, "Exit rollback")
		var leaving := router.begin_transfer(PLAYER)
		check(router.finish_transfer(leaving, true), "Commit exit")
		check(router.active_actor() == PLAYER, "On foot")
	var pending := router.begin_transfer(VEHICLE)
	router.recover_on_foot()
	check(not router.finish_transfer(pending, true), "Invalidated ticket")
	check(router.active_actor() == PLAYER, "Recovery")
	if failures == 0:
		print("FRAMEWORK_CHECK_OK")
	quit(1 if failures else 0)
