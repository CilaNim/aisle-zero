class_name ScanningDesk
extends InteractableBase

const SCAN_DURATION: float = 2.0

var _placed_crate: CargoCrate = null
var _scan_progress: float = 0.0
var _green_flash_timer: float = 0.0

var _slot_marker: Marker3D
var _indicator_mesh: MeshInstance3D
var _indicator_light: OmniLight3D
var _scan_beam: MeshInstance3D
var _scan_spot: SpotLight3D
var _is_scanning_now: bool = false
var _beam_phase: float = 0.0


func _ready() -> void:
	_build_visuals()


func _build_visuals() -> void:
	var visual: Node3D = MeshFactory.create_scanning_desk()
	add_child(visual)
	_indicator_mesh = visual.find_child("IndicatorMesh", true, false) as MeshInstance3D
	_indicator_light = visual.find_child("IndicatorLight", true, false) as OmniLight3D
	_scan_beam = visual.find_child("ScanBeam", true, false) as MeshInstance3D
	_scan_spot = visual.find_child("ScanSpotLight", true, false) as SpotLight3D

	var table_body: StaticBody3D = StaticBody3D.new()
	table_body.name = "DeskBody"
	table_body.collision_layer = 1
	table_body.collision_mask = 0
	var tcol: CollisionShape3D = CollisionShape3D.new()
	var tshape: BoxShape3D = BoxShape3D.new()
	tshape.size = Vector3(2.2, 0.9, 1.1)
	tcol.shape = tshape
	tcol.position = Vector3(0.0, 0.45, 0.0)
	table_body.add_child(tcol)
	add_child(table_body)

	_slot_marker = Marker3D.new()
	_slot_marker.name = "CrateSlot"
	_slot_marker.position = Vector3(0.0, 1.13, 0.0)
	add_child(_slot_marker)

	# Generous Layer 4 interaction collider
	var area: Area3D = Area3D.new()
	area.name = "InteractArea"
	area.collision_layer = 8
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	area.set_meta("interactable", self)
	var acol: CollisionShape3D = CollisionShape3D.new()
	var ashape: BoxShape3D = BoxShape3D.new()
	ashape.size = Vector3(2.5, 2.0, 1.4)
	acol.shape = ashape
	acol.position = Vector3(0.0, 1.0, 0.0)
	area.add_child(acol)
	add_child(area)


func _process(delta: float) -> void:
	if _green_flash_timer > 0.0:
		_green_flash_timer -= delta
		if _green_flash_timer <= 0.0 and _placed_crate == null:
			_set_indicator(Color("#ff3b2f"), "emissive_red", 0.9)
	if _scan_beam != null:
		_scan_beam.visible = _is_scanning_now and _placed_crate != null
		if _scan_beam.visible:
			_beam_phase += delta * 6.0
			_scan_beam.position.z = sin(_beam_phase) * 0.24
	if _scan_spot != null:
		_scan_spot.light_energy = 1.65 if (_is_scanning_now and _placed_crate != null) else 0.0
	_is_scanning_now = false


func _set_indicator(col: Color, mat_name: String, energy: float) -> void:
	if _indicator_mesh != null:
		_indicator_mesh.material_override = ProceduralMaterials.get_material(mat_name)
	if _indicator_light != null:
		_indicator_light.light_color = col
		_indicator_light.light_energy = energy


func has_unscanned_crate() -> bool:
	return _placed_crate != null


func get_prompt_text(player: Node) -> String:
	if _placed_crate != null:
		return LocalizationManager.t("prompt_desk_scan", [_placed_crate.crate_code])
	if player.has_method("is_carrying_bio_canister") and bool(player.call("is_carrying_bio_canister")):
		return LocalizationManager.t("prompt_bio_canister_deliver")
	if player.has_method("get_carried_crate"):
		var carried: CargoCrate = player.call("get_carried_crate") as CargoCrate
		if carried != null:
			if carried.task_id != "":
				return LocalizationManager.t("prompt_desk_place", [carried.crate_code])
			return LocalizationManager.t("prompt_desk_need_target")
	return LocalizationManager.t("prompt_desk_empty")


func can_interact(player: Node) -> bool:
	if _placed_crate != null:
		return true
	if player.has_method("is_carrying_bio_canister") and bool(player.call("is_carrying_bio_canister")):
		return true
	if player.has_method("get_carried_crate"):
		var carried: CargoCrate = player.call("get_carried_crate") as CargoCrate
		return carried != null and carried.task_id != ""
	return false


func interact(player: Node) -> void:
	if _placed_crate != null:
		return
	if player.has_method("get_carried_bio_canister"):
		var cn: Node3D = player.call("get_carried_bio_canister") as Node3D
		if cn != null:
			if player.has_method("clear_carried_bio_canister"):
				player.call("clear_carried_bio_canister")
			if cn.has_method("mark_delivered"):
				cn.call("mark_delivered")
			_green_flash_timer = 1.6
			_set_indicator(Color("#26e06a"), "emissive_green", 1.45)
			return
	if not player.has_method("get_carried_crate"):
		return
	var carried: CargoCrate = player.call("get_carried_crate") as CargoCrate
	if carried == null or carried.task_id == "":
		return
	if player.has_method("release_carried_crate_for_desk"):
		player.call("release_carried_crate_for_desk")
	if carried.get_parent() != self:
		if carried.get_parent() != null:
			carried.get_parent().remove_child(carried)
		add_child(carried)
	carried.place_on_desk(_slot_marker.global_transform)
	_placed_crate = carried
	_scan_progress = 0.0
	_set_indicator(Color("#e0b000"), "target_stripe_a", 1.35)


func interact_hold(_player: Node, delta: float) -> float:
	if _placed_crate == null:
		return -1.0
	_is_scanning_now = true
	var mods: Dictionary = GameManager.get_effective_modifiers()
	var effective_duration: float = maxf(0.5, SCAN_DURATION * float(mods["task_time_mult"]))
	_scan_progress = minf(1.0, _scan_progress + delta / effective_duration)
	if _scan_progress >= 1.0:
		_complete_scan()
		return 1.0
	return _scan_progress


func interact_release(_player: Node) -> void:
	if _placed_crate != null and _scan_progress < 1.0:
		_scan_progress = maxf(0.0, _scan_progress - 0.15)


func _complete_scan() -> void:
	if _placed_crate == null:
		return
	var crate: CargoCrate = _placed_crate
	_placed_crate = null
	_scan_progress = 0.0
	crate.is_scanned = true
	var mods: Dictionary = GameManager.get_effective_modifiers()
	var n_rad: float = 18.0 * float(mods.get("task_noise_mult", 1.0))
	AudioManager.play_sfx_3d("scanner_beep", global_position + Vector3(0.0, 1.5, 0.0), 26.0, 1.5, 1.0)
	NoiseBus.emit_noise(global_position, n_rad, 80.0, "scanner")
	_set_indicator(Color("#26e06a"), "emissive_green", 2.1)
	_green_flash_timer = 4.0
	TaskManager.complete_task(crate.task_id)
	# Keep scanned crate neatly moved off the scanner slot side
	crate.position = Vector3(0.85, 1.13, 0.0)
	crate.visible = false
