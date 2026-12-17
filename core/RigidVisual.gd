extends RefCounted

# Combine fixed local parts once, retaining separate transforms for moving joints.
static func combine(parent: Node3D, max_distance := 0.0) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for piece in parent.get_children():
		if not piece is MeshInstance3D:
			continue
		var mesh := piece as MeshInstance3D
		var arrays := mesh.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var tint: Color = mesh.material_override.albedo_color
		var normal_basis := mesh.transform.basis.inverse().transposed()
		for index in indices:
			surface.set_color(tint)
			surface.set_normal((normal_basis*normals[index]).normalized())
			surface.add_vertex(mesh.transform*points[index])
		mesh.free()
	surface.index()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.6
	surface.set_material(material)
	var combined := MeshInstance3D.new()
	combined.mesh = surface.commit()
	combined.visibility_range_end = max_distance
	parent.add_child(combined)
