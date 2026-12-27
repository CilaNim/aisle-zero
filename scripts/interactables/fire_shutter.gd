class_name FireShutter
extends Node3D

const OPEN_Y: float = 3.15
const CLOSED_Y: float = 0.0
const HOLD_CLOSED_SEC: float = 12.0
const RECHARGE_CD_SEC: float = 25.0

@export var door_width: float = 4.2
@export var button_north_pos: Vector3 = Vector3(-2.0, 1.3, -1.2)
@export var button_south_pos: Vector3 = Vector3(-2.0, 1.3, 1.2)

var _door_body: AnimatableBody3D
var _closed: bool = false
var _hold_timer: float = 0.0
var _recharge_timer: float = 0.0
var _btn_leds: Array[MeshInstance3D] = []


class _ShutterButton extends InteractableBase:
	var owner_shutter: FireShutter

	func get_prompt_text(_player: Node) -> String:
		if owner_shutter == null:
			return ""
		if owner_shutter.is_closed():
			return LocalizationManager.t("prompt_shutter_closed", [int(ceil(owner_shutter.get_remaining_closed_time()))])
		if owner_shutter.get_cooldown() > 0.01:
			return LocalizationManager.t("prompt_shutter_cd", [int(ceil(owner_shutter.get_cooldown()))])
		return LocalizationManager.t("prompt_shutter_trigger")

	func can_interact(_player: Node) -> bool:
		return owner_shutter != null and not owner_shutter.is_closed() and owner_shutter.get_cooldown() <= 0.01

	func interact(_player: Node) -> void:
		if owner_shutter != null:
			owner_shutter.activate_shutter()


func _ready() -> void:
	add_to_group("fire_shutter")
	_build_visuals()


func _build_visuals() -> void:
	_door_body = AnimatableBody3D.new()
	_door_body.name = "ShutterSlab"
	_door_body.position = Vector3(0.0, OPEN_Y, 0.0)
	_door_body.collision_layer = 1
	_door_body.collision_mask = 0
	_door_body.sync_to_physics = true

	var col: CollisionShape3D = CollisionShape3D.new()
	var sh: BoxShape3D = BoxShape3D.new()
	sh.size = Vector3(door_width, 2.9, 0.24)
	col.shape = sh
	col.position = Vector3(0.0, 1.45, 0.0)
	_door_body.add_child(col)

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = MeshFactory.create_fire_shutter_door_mesh(door_width)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_door_body.add_child(mi)
	add_child(_door_body)

	var btn_mesh: ArrayMesh = MeshFactory.create_shutter_button_mesh()
	for info: Dictionary in [
		{"name": "BtnNorth", "pos": button_north_pos, "rot_y": PI},
		{"name": "BtnSouth", "pos": button_south_pos, "rot_y": 0.0},
	]:
		var btn: _ShutterButton = _ShutterButton.new()
		btn.name = str(info["name"])
		btn.owner_shutter = self
		btn.position = info["pos"] as Vector3
		btn.rotation = Vector3(0.0, float(info["rot_y"]), 0.0)

		var bmi: MeshInstance3D = MeshInstance3D.new()
		bmi.mesh = btn_mesh
		bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		btn.add_child(bmi)

		var area: Area3D = Area3D.new()
		area.collision_layer = 8
		area.collision_mask = 0
		area.monitoring = false
		area.monitorable = true
		area.set_meta("interactable", btn)
		var acol: CollisionShape3D = CollisionShape3D.new()
		var ashape: BoxShape3D = BoxShape3D.new()
		ashape.size = Vector3(0.55, 0.65, 0.45)
		acol.shape = ashape
		area.add_child(acol)
		btn.add_child(area)
		add_child(btn)
		_btn_leds.append(bmi)


func _process(delta: float) -> void:
	if _closed:
		_hold_timer -= delta
		if _hold_timer <= 0.0:
			_open_shutter()
	elif _recharge_timer > 0.0:
		_recharge_timer = maxf(0.0, _recharge_timer - delta)


func activate_shutter() -> bool:
	if _closed or _recharge_timer > 0.0:
		return false
	if NetworkManager.is_online():
		if NetworkManager.is_authority():
			_rpc_apply_shutter_close.rpc()
		else:
			_rpc_req_shutter_close.rpc_id(1)
		return true
	_do_close_shutter()
	return true


func _do_close_shutter() -> void:
	_closed = true
	_hold_timer = HOLD_CLOSED_SEC
	_push_clear_actors()
	AudioManager.play_sfx_3d("fire_shutter_slam", global_position + Vector3(0.0, 1.2, 0.0), 28.0, 1.5, 1.0)
	NoiseBus.emit_noise(global_position, 20.0, 85.0, "fire_shutter")
	var tw: Tween = create_tween()
	tw.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(_door_body, "position:y", CLOSED_Y, 0.35)


@rpc("any_peer", "reliable")
func _rpc_req_shutter_close() -> void:
	if not multiplayer.is_server() or _closed or _recharge_timer > 0.0:
		return
	_rpc_apply_shutter_close.rpc()


@rpc("authority", "call_local", "reliable")
func _rpc_apply_shutter_close() -> void:
	if _closed:
		return
	_do_close_shutter()


func _open_shutter() -> void:
	_closed = false
	_hold_timer = 0.0
	_recharge_timer = RECHARGE_CD_SEC
	AudioManager.play_sfx_3d("shutter_open", global_position + Vector3(0.0, 1.5, 0.0), 24.0, 0.5, 1.0)
	var tw: Tween = create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(_door_body, "position:y", OPEN_Y, 0.70)


func _push_clear_actors() -> void:
	for grp: String in ["player", "entity"]:
		for n: Node in get_tree().get_nodes_in_group(grp):
			if not (n is Node3D):
				continue
			var a: Node3D = n as Node3D
			var dx: float = a.global_position.x - global_position.x
			var dz: float = a.global_position.z - global_position.z
			if absf(dx) <= door_width * 0.55 and absf(dz) <= 0.75:
				var sign_z: float = 1.0 if dz >= 0.0 else -1.0
				a.global_position.z = global_position.z + sign_z * 0.90
				a.reset_physics_interpolation()


func is_closed() -> bool:
	return _closed


func get_remaining_closed_time() -> float:
	return maxf(0.0, _hold_timer)


func get_cooldown() -> float:
	return maxf(0.0, _recharge_timer)
