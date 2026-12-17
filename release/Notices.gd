extends SceneTree

func _initialize() -> void:
	var file := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	if file == null:
		quit(1)
		return
	file.store_line("Godot " + Engine.get_version_info().string)
	file.store_line(Engine.get_license_text())
	var licenses := Engine.get_license_info()
	for component in Engine.get_copyright_info():
		file.store_line("\n"+component.name)
		for part in component.parts:
			file.store_line("Files: "+", ".join(part.files))
			for credit in part.copyright:
				file.store_line("Copyright "+credit)
			file.store_line("License: "+part.license)
	for id in licenses:
		file.store_line("\n"+id+"\n"+licenses[id])
	file.close()
	print("NOTICES_OK ",licenses.size()," licenses")
	quit()
