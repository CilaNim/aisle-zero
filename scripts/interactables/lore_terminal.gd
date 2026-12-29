class_name LoreTerminal
extends InteractableBase

signal lore_requested(log_id: String)
signal led_state_changed(batched_index: int, collected: bool)

@export var log_id: String = "log_01"
@export var needs_stand: bool = false
@export var use_batched_visual: bool = false
@export var batched_index: int = -1

var _screen_mesh: MeshInstance3D = null


func _ready() -> void:
	add_to_group("lore_terminal")
	_build_visuals()
	_refresh_led()
	GameManager.lore_collected.connect(_on_lore_collected)


func _build_visuals() -> void:
	if not use_batched_visual:
		var body_parts: Array[Dictionary] = [
			{"pos": Vector3(0.0, 0.03, 0.0), "size": Vector3(0.38, 0.05, 0.28)},
			{"pos": Vector3(0.0, 0.07, -0.02), "size": Vector3(0.30, 0.03, 0.20), "rot_deg": Vector3(-22.0, 0.0, 0.0)},
		]
		if needs_stand:
			body_parts.append({"pos": Vector3(0.0, -0.46, 0.0), "size": Vector3(0.08, 0.92, 0.08)})
			body_parts.append({"pos": Vector3(0.0, -0.90, 0.0), "size": Vector3(0.28, 0.04, 0.24)})

		var body_mi: MeshInstance3D = MeshInstance3D.new()
		body_mi.mesh = MeshFactory.merge_box_primitives_to_mesh(body_parts, ProceduralMaterials.get_material("dark_steel_trim"))
		body_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(body_mi)

		_screen_mesh = MeshInstance3D.new()
		_screen_mesh.name = "ScreenLed"
		var sbox: BoxMesh = BoxMesh.new()
		sbox.size = Vector3(0.24, 0.015, 0.14)
		_screen_mesh.mesh = sbox
		_screen_mesh.position = Vector3(0.0, 0.088, -0.016)
		_screen_mesh.rotation_degrees = Vector3(-22.0, 0.0, 0.0)
		_screen_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_screen_mesh)

	var area: Area3D = Area3D.new()
	area.name = "InteractArea"
	area.collision_layer = 8
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	area.set_meta("interactable", self)
	var acol: CollisionShape3D = CollisionShape3D.new()
	var ashape: BoxShape3D = BoxShape3D.new()
	ashape.size = Vector3(0.65, 0.65, 0.65)
	acol.shape = ashape
	acol.position = Vector3(0.0, 0.12, 0.0)
	area.add_child(acol)
	add_child(area)


func _refresh_led() -> void:
	var collected: bool = GameManager.is_lore_collected(log_id)
	if use_batched_visual:
		led_state_changed.emit(batched_index, collected)
		return
	if _screen_mesh == null:
		return
	_screen_mesh.material_override = ProceduralMaterials.get_material("emissive_green" if collected else "emissive_amber")


func _on_lore_collected(collected_id: String, _total: int) -> void:
	if collected_id == log_id:
		_refresh_led()


func get_prompt_text(_player: Node) -> String:
	var entry: Dictionary = LoreDatabase.get_entry(log_id)
	var code: String = str(entry.get("code", log_id.to_upper()))
	if GameManager.is_lore_collected(log_id):
		return LocalizationManager.t("prompt_lore_reread", [code])
	return LocalizationManager.t("prompt_lore_read", [code])


func can_interact(_player: Node) -> bool:
	return true


func interact(_player: Node) -> void:
	AudioManager.play_sfx_2d("ui_click", -5.0, 1.05)
	NoiseBus.emit_noise(global_position, 2.0, 10.0, "terminal")
	GameManager.collect_lore(log_id)
	_refresh_led()
	lore_requested.emit(log_id)


func interact_hold(_player: Node, _delta: float) -> float:
	return -1.0


func interact_release(_player: Node) -> void:
	return
