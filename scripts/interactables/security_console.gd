class_name SecurityConsole
extends InteractableBase

signal console_requested(console: SecurityConsole)

const INTERCOM_COOLDOWN_SEC: float = 45.0
const RADAR_INTERVAL: float = 0.125 # 8 FPS max on PC when player is near monitor
const MOBILE_RADAR_INTERVAL: float = 0.167 # 6 FPS max on mobile
const RADAR_MAX_DIST_SQ: float = 81.0 # 9.0 m squared

const INTERCOM_TARGETS: Dictionary = {
	"sector_a": Vector3(18.0, 5.2, 9.0),
	"packing_bay": Vector3(42.0, 5.2, 12.0),
	"cold_storage": Vector3(32.0, 5.2, 42.0),
}

var intercom_cooldown: float = 0.0
var radar_viewport: SubViewport
var _radar_drawer: Control
var _screen_mesh: MeshInstance3D
var _radar_timer: float = 0.0
var _sample_delay_timer: float = 0.0
var _delayed_entity_pos: Vector3 = Vector3(42.0, 0.0, 42.0)
var _delayed_entity_stalk: bool = false
var _cached_player: Node3D = null
var _cached_entity: Node3D = null
var _resolve_timer: float = 0.0
var last_radar_updated: bool = false


func is_player_in_security_post(pos: Vector3) -> bool:
	return pos.x < 11.5 and pos.z < 11.5


class _RadarDraw2D extends Control:
	var player_pos: Vector3 = Vector3(4.0, 0.0, 4.0)
	var entity_pos: Vector3 = Vector3(42.0, 0.0, 42.0)
	var entity_stalk: bool = false
	var blink_phase: float = 0.0
	var objective_points: Array[Vector3] = []

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		draw_rect(Rect2(0.0, 0.0, w, h), Color(0.015, 0.032, 0.025, 1.0))
		# Grid lines
		var grid_col: Color = Color(0.10, 0.34, 0.22, 0.38)
		for gx: int in range(1, 6):
			var px: float = w * float(gx) / 6.0
			draw_line(Vector2(px, 0.0), Vector2(px, h), grid_col, 1.0)
		for gy: int in range(1, 4):
			var py: float = h * float(gy) / 4.0
			draw_line(Vector2(0.0, py), Vector2(w, py), grid_col, 1.0)

		# Zone boxes mapped from 48x48 m world
		var sx: float = w / 48.0
		var sy: float = h / 48.0
		var zones: Array[Rect2] = [
			Rect2(0.0, 0.0, 10.0 * sx, 10.0 * sy),     # SECURITY
			Rect2(14.0 * sx, 4.0 * sy, 8.0 * sx, 28.0 * sy), # SEC-A
			Rect2(24.0 * sx, 4.0 * sy, 8.0 * sx, 28.0 * sy), # SEC-B
			Rect2(36.0 * sx, 4.0 * sy, 12.0 * sx, 22.0 * sy),# PACKING
			Rect2(0.0, 34.0 * sy, 14.0 * sx, 14.0 * sy),     # BREAKER
			Rect2(16.0 * sx, 34.0 * sy, 32.0 * sx, 14.0 * sy),# COLD
		]
		var z_col: Color = Color(0.28, 0.72, 0.45, 0.65)
		var ent_pt: Vector2 = Vector2(entity_pos.x * sx, entity_pos.z * sy)
		for zr: Rect2 in zones:
			if zr.has_point(ent_pt):
				var alpha: float = (0.14 if entity_stalk else 0.34) * (0.65 + 0.35 * sin(blink_phase * 5.0))
				draw_rect(zr, Color(0.95, 0.18, 0.16, alpha), true)
			draw_rect(zr, z_col, false, 1.2)

		# Entity blip (weak/flickering in STALK)
		var show_ent: bool = (not entity_stalk) or (fmod(blink_phase, 1.4) < 0.45)
		if show_ent:
			var r_ent: float = 4.2 + 1.5 * absf(sin(blink_phase * 4.5))
			draw_circle(ent_pt, r_ent, Color(1.0, 0.22, 0.18, 0.85 if not entity_stalk else 0.42))

		# Active randomized incomplete objectives (cyan diamonds)
		for op: Vector3 in objective_points:
			var opt: Vector2 = Vector2(op.x * sx, op.z * sy)
			draw_circle(opt, 2.8, Color(0.28, 0.88, 1.0, 0.85))

		# Player blip (amber)
		var pl_pt: Vector2 = Vector2(player_pos.x * sx, player_pos.z * sy)
		var pl_a: float = 0.95 if fmod(blink_phase, 1.0) < 0.65 else 0.35
		draw_circle(pl_pt, 4.0, Color(0.96, 0.76, 0.22, pl_a))
		draw_rect(Rect2(1.0, 1.0, w - 2.0, h - 2.0), Color(0.32, 0.85, 0.50, 0.75), false, 2.0)


func _ready() -> void:
	_build_radar_viewport()
	_build_visuals()


func _build_radar_viewport() -> void:
	radar_viewport = SubViewport.new()
	radar_viewport.name = "CctvRadarViewport"
	radar_viewport.size = Vector2i(256, 192)
	radar_viewport.disable_3d = true
	radar_viewport.transparent_bg = false
	radar_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(radar_viewport)

	_radar_drawer = _RadarDraw2D.new()
	_radar_drawer.size = Vector2(256.0, 192.0)
	_radar_drawer.position = Vector2.ZERO
	radar_viewport.add_child(_radar_drawer)


func _build_visuals() -> void:
	# Screen mapped directly onto the left CRT monitor on the SECURITY POST desk
	_screen_mesh = MeshInstance3D.new()
	_screen_mesh.name = "CctvMonitorScreen"
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.40, 0.28)
	_screen_mesh.mesh = quad
	_screen_mesh.position = Vector3(-1.30, 0.08, -0.10)
	_screen_mesh.rotation_degrees = Vector3(0.0, 14.0, 0.0)
	var smat: StandardMaterial3D = StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_texture = radar_viewport.get_texture()
	_screen_mesh.material_override = smat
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
	ashape.size = Vector3(1.15, 0.90, 0.95)
	acol.shape = ashape
	acol.position = Vector3(-1.05, 0.05, 0.05)
	area.add_child(acol)
	add_child(area)


func _process(delta: float) -> void:
	if intercom_cooldown > 0.0:
		intercom_cooldown = maxf(0.0, intercom_cooldown - delta)

	_resolve_timer -= delta
	if _resolve_timer <= 0.0:
		_resolve_timer = 1.0
		if _cached_player == null or not is_instance_valid(_cached_player):
			var pls: Array[Node] = get_tree().get_nodes_in_group("player")
			if not pls.is_empty() and pls[0] is Node3D:
				_cached_player = pls[0] as Node3D
		if _cached_entity == null or not is_instance_valid(_cached_entity):
			var ents: Array[Node] = get_tree().get_nodes_in_group("entity")
			if not ents.is_empty() and ents[0] is Node3D:
				_cached_entity = ents[0] as Node3D

	_sample_delay_timer += delta
	if _sample_delay_timer >= 0.40:
		_sample_delay_timer = 0.0
		if _cached_entity != null and is_instance_valid(_cached_entity):
			_delayed_entity_pos = _cached_entity.global_position
			_delayed_entity_stalk = (_cached_entity.has_method("_get_state_name") and str(_cached_entity.call("_get_state_name")) == "STALK")

	if _cached_player != null and is_instance_valid(_cached_player):
		var cur_p: Vector3 = _cached_player.global_position
		if not is_player_in_security_post(cur_p) or global_position.distance_squared_to(cur_p) > RADAR_MAX_DIST_SQ:
			last_radar_updated = false
			if radar_viewport != null and radar_viewport.render_target_update_mode != SubViewport.UPDATE_DISABLED:
				radar_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
			return

	var cur_interval: float = MOBILE_RADAR_INTERVAL if (GameManager != null and GameManager.is_mobile_ui()) else RADAR_INTERVAL
	_radar_timer += delta
	if _radar_timer >= cur_interval:
		_radar_timer -= cur_interval
		# Only update SubViewport when player is inside SECURITY POST and within 9.0 m
		var p_pos: Vector3 = _cached_player.global_position if (_cached_player != null and is_instance_valid(_cached_player)) else Vector3(42.0, 0.0, 42.0)
		if not is_player_in_security_post(p_pos) or global_position.distance_squared_to(p_pos) > RADAR_MAX_DIST_SQ:
			last_radar_updated = false
			if radar_viewport != null and radar_viewport.render_target_update_mode != SubViewport.UPDATE_DISABLED:
				radar_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
			return
		last_radar_updated = true
		if _radar_drawer != null:
			_radar_drawer.set("player_pos", p_pos)
			_radar_drawer.set("entity_pos", _delayed_entity_pos)
			_radar_drawer.set("entity_stalk", _delayed_entity_stalk)
			if TaskManager != null and TaskManager.has_method("get_incomplete_task_positions"):
				_radar_drawer.set("objective_points", TaskManager.call("get_incomplete_task_positions"))
			_radar_drawer.set("blink_phase", float(_radar_drawer.get("blink_phase")) + RADAR_INTERVAL)
			_radar_drawer.queue_redraw()
		if radar_viewport != null:
			radar_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func get_radar_texture() -> Texture2D:
	return radar_viewport.get_texture() if radar_viewport != null else null


func trigger_intercom(sector_id: String) -> bool:
	if intercom_cooldown > 0.0:
		return false
	if not INTERCOM_TARGETS.has(sector_id):
		return false
	if NetworkManager.is_online():
		if NetworkManager.is_authority():
			_rpc_apply_intercom.rpc(sector_id)
		else:
			_rpc_req_intercom.rpc_id(1, sector_id)
		return true
	_do_intercom(sector_id)
	return true


func _do_intercom(sector_id: String) -> void:
	if not INTERCOM_TARGETS.has(sector_id):
		return
	var target_pos: Vector3 = INTERCOM_TARGETS[sector_id] as Vector3
	intercom_cooldown = INTERCOM_COOLDOWN_SEC
	AudioManager.play_sfx_3d("intercom_horn", target_pos, 38.0, 2.5, 1.0)
	AudioManager.play_sfx_2d("intercom_horn", -14.0, 0.94)
	NoiseBus.emit_noise(target_pos, 32.0, 95.0, "intercom")


@rpc("any_peer", "reliable")
func _rpc_req_intercom(sector_id: String) -> void:
	if not multiplayer.is_server() or intercom_cooldown > 0.0 or not INTERCOM_TARGETS.has(sector_id):
		return
	_rpc_apply_intercom.rpc(sector_id)


@rpc("authority", "call_local", "reliable")
func _rpc_apply_intercom(sector_id: String) -> void:
	_do_intercom(sector_id)


func get_prompt_text(_player: Node) -> String:
	return LocalizationManager.t("prompt_cctv_open")


func can_interact(_player: Node) -> bool:
	return true


func interact(_player: Node) -> void:
	console_requested.emit(self)
