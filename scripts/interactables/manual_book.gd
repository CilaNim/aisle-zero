class_name ManualBook
extends InteractableBase

signal manual_opened()

var has_been_read: bool = false


func _ready() -> void:
	add_to_group("manual_book")
	_build_visuals()


func _build_visuals() -> void:
	var visual: Node3D = MeshFactory.create_manual_book_shelf()
	add_child(visual)

	var area: Area3D = Area3D.new()
	area.name = "InteractArea"
	area.collision_layer = 8
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	area.set_meta("interactable", self)
	var acol: CollisionShape3D = CollisionShape3D.new()
	var ashape: BoxShape3D = BoxShape3D.new()
	ashape.size = Vector3(0.55, 0.40, 0.72)
	acol.shape = ashape
	acol.position = Vector3(0.10, 0.06, 0.0)
	area.add_child(acol)
	add_child(area)


func get_prompt_text(_player: Node) -> String:
	return LocalizationManager.t("prompt_manual_book")


func can_interact(_player: Node) -> bool:
	return true


func interact(_player: Node) -> void:
	has_been_read = true
	manual_opened.emit()
