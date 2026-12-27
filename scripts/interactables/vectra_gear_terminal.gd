class_name VectraGearTerminal
extends InteractableBase

signal terminal_requested()


func _ready() -> void:
	_build_visuals()


func _build_visuals() -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = MeshFactory.create_vectra_gear_terminal_mesh()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

	var lbl: Label3D = Label3D.new()
	lbl.text = "VECTRA GEAR"
	lbl.font_size = 24
	lbl.pixel_size = 0.004
	lbl.modulate = Color(0.42, 0.86, 1.0)
	lbl.position = Vector3(0.20, 0.74, 0.0)
	lbl.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	add_child(lbl)

	var area: Area3D = Area3D.new()
	area.name = "InteractArea"
	area.collision_layer = 8
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	area.set_meta("interactable", self)
	var acol: CollisionShape3D = CollisionShape3D.new()
	var ashape: BoxShape3D = BoxShape3D.new()
	ashape.size = Vector3(0.75, 1.35, 1.05)
	acol.shape = ashape
	acol.position = Vector3(0.18, 0.0, 0.0)
	area.add_child(acol)
	add_child(area)


func get_prompt_text(_player: Node) -> String:
	return LocalizationManager.t("prompt_gear_open")


func can_interact(_player: Node) -> bool:
	return true


func interact(_player: Node) -> void:
	terminal_requested.emit()
