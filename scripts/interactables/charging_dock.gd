class_name ChargingDock
extends InteractableBase

const CHARGE_RATE: float = 35.0


func _ready() -> void:
	_build_visuals()


func _build_visuals() -> void:
	var visual: Node3D = MeshFactory.create_charging_dock()
	add_child(visual)

	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var bcol: CollisionShape3D = CollisionShape3D.new()
	var bshape: BoxShape3D = BoxShape3D.new()
	bshape.size = Vector3(0.6, 1.15, 0.45)
	bcol.shape = bshape
	bcol.position = Vector3(0.0, 0.575, 0.0)
	body.add_child(bcol)
	add_child(body)

	var area: Area3D = Area3D.new()
	area.name = "InteractArea"
	area.collision_layer = 8
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	area.set_meta("interactable", self)
	var acol: CollisionShape3D = CollisionShape3D.new()
	var ashape: BoxShape3D = BoxShape3D.new()
	ashape.size = Vector3(0.95, 1.45, 0.80)
	acol.shape = ashape
	acol.position = Vector3(0.0, 0.72, 0.0)
	area.add_child(acol)
	add_child(area)


func get_prompt_text(_player: Node) -> String:
	return LocalizationManager.t("prompt_dock_charge")


func can_interact(_player: Node) -> bool:
	return true


func interact(_player: Node) -> void:
	return


func interact_hold(player: Node, delta: float) -> float:
	if player.has_method("charge_flashlight_silent"):
		var pct: float = float(player.call("charge_flashlight_silent", CHARGE_RATE * delta))
		return clampf(pct / 100.0, 0.0, 1.0)
	return -1.0


func interact_release(_player: Node) -> void:
	return
