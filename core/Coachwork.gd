extends RefCounted

# Project a subdivided box onto a smaller core with radiused edges.
# Retain indexed triangles so the rigid visual batch can merge parts.
static func rounded(size: Vector3, radius: float) -> ArrayMesh:
	var box := BoxMesh.new()
	box.size = size
	box.subdivide_width = 2
	box.subdivide_height = 2
	box.subdivide_depth = 2
	var data := box.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var r := minf(radius,size[size.min_axis_index()]*0.49)
	var core := size*0.5-Vector3.ONE*r
	for i in points.size():
		var p := points[i]
		for axis in 3:
			if absf(p[axis])<size[axis]*0.45:
				p[axis] = signf(p[axis])*core[axis]
		var center := p.clamp(-core,core)
		normals[i] = (p-center).normalized()
		points[i] = center+normals[i]*r
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_TANGENT] = null
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return result
