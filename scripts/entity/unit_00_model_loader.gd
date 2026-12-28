class_name Unit00ModelLoader
extends RefCounted

const GLB_PATH: String = "res://assets/models/unit_00.glb"
const TARGET_HEIGHT: float = 2.70


static func has_external_model() -> bool:
	return FileAccess.file_exists(GLB_PATH) and ResourceLoader.exists(GLB_PATH)


static func try_load_external_model() -> Node3D:
	if not has_external_model():
		return null
	var res: Resource = load(GLB_PATH)
	if not (res is PackedScene):
		return null
	var inst: Node = (res as PackedScene).instantiate()
	if not (inst is Node3D):
		if inst != null:
			inst.queue_free()
		return null

	var wrapper: Node3D = Node3D.new()
	wrapper.name = "Unit00Rig"
	var model: Node3D = inst as Node3D
	model.name = "ExternalUnit00Model"
	wrapper.add_child(model)

	_disable_embedded_shadows(model)
	var bounds: Dictionary = {"has": false, "aabb": AABB()}
	_accumulate_aabb(model, Transform3D.IDENTITY, bounds)
	if bool(bounds["has"]):
		var total: AABB = bounds["aabb"] as AABB
		var h: float = total.size.y
		if h > 0.05:
			var sc: float = TARGET_HEIGHT / h
			model.scale = Vector3.ONE * sc
			model.position.y = -total.position.y * sc
	return wrapper


static func _disable_embedded_shadows(node: Node) -> void:
	if node is Light3D:
		(node as Light3D).shadow_enabled = false
	for ch: Node in node.get_children():
		_disable_embedded_shadows(ch)


static func _accumulate_aabb(node: Node, parent_xform: Transform3D, bounds: Dictionary) -> void:
	var cur_xform: Transform3D = parent_xform
	if node is Node3D:
		cur_xform = parent_xform * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			var local_aabb: AABB = mi.mesh.get_aabb()
			var transformed: AABB = cur_xform * local_aabb
			if not bool(bounds["has"]):
				bounds["has"] = true
				bounds["aabb"] = transformed
			else:
				bounds["aabb"] = (bounds["aabb"] as AABB).merge(transformed)
	for ch: Node in node.get_children():
		_accumulate_aabb(ch, cur_xform, bounds)
