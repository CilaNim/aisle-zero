class_name GuidanceSystem
extends Node3D

signal hint_updated(text: String, is_warning: bool)
signal assist_visibility_changed(active: bool)

const UPDATE_INTERVAL: float = 0.35
const REBUILD_DIST_SQ: float = 0.1225 # 0.35 m squared
const LINE_Y: float = 0.04
const RIBBON_HALF_WIDTH: float = 0.035 # 0.07 m total width
const TRIM_START_DIST: float = 1.8
const TRIM_END_DIST: float = 0.7
const AUTO_HIDE_RADIUS: float = 2.2
const MARKER_VISIBLE_DIST: float = 14.0
const SURVIVAL_DANGER_DIST: float = 11.0
const SURVIVAL_DURATION: float = 4.0
const SURVIVAL_COOLDOWN: float = 15.0

const COLOR_AMBER: Color = Color(0.85, 0.56, 0.16, 0.36)
const COLOR_EMERALD: Color = Color(0.22, 0.78, 0.45, 0.40)

const TASK_TARGET_NODES: Dictionary = {
	"box_a14": "Crate_box_a14",
	"box_b07": "Crate_box_b07",
	"box_c03": "Crate_box_c03",
	"box_d11": "Crate_box_d11",
	"fuse_1": "FuseBox_fuse_1",
	"fuse_2": "FuseBox_fuse_2",
	"fuse_3": "FuseBox_fuse_3",
	"relay_1": "OpticalRelay_relay_1",
	"relay_2": "OpticalRelay_relay_2",
	"relay_3": "OpticalRelay_relay_3",
	"vent_1": "CoolingValve_vent_1",
	"vent_2": "CoolingValve_vent_2",
	"vent_3": "CoolingValve_vent_3",
	"upload_sec": "UploadTerminal_upload_sec",
	"upload_pack": "UploadTerminal_upload_pack",
	"upload_cold": "UploadTerminal_upload_cold",
	"gen_breaker": "BackupGen_gen_breaker",
	"gen_packing": "BackupGen_gen_packing",
	"beacon_a": "BeaconSocket_beacon_a",
	"beacon_b": "BeaconSocket_beacon_b",
	"beacon_c": "BeaconSocket_beacon_c",
	"clamp_1": "CryoClamp_clamp_1",
	"clamp_2": "CryoClamp_clamp_2",
	"signal_tap_1": "SignalTap_signal_tap_1",
	"signal_tap_2": "SignalTap_signal_tap_2",
	"mag_safe_1": "MagSafe_mag_safe_1",
	"mag_safe_2": "MagSafe_mag_safe_2",
	"bio_canister_1": "BioCanister_bio_canister_1",
	"bio_canister_2": "BioCanister_bio_canister_2",
	"black_box_1": "BlackBox_black_box_1",
	"black_box_2": "BlackBox_black_box_2",
}

var _player: Node3D
var _entity: Node3D
var _warehouse: Node3D

var _line_mesh_inst: MeshInstance3D
var _imm_mesh: ImmediateMesh
var _line_mat: ShaderMaterial
var _marker_inst: MeshInstance3D
var _marker_mat: StandardMaterial3D

var _update_timer: float = 0.0
var _pulse_time: float = 0.0
var _current_target_pos: Vector3 = Vector3.ZERO
var _last_built_player_pos: Vector3 = Vector3(9999.0, 0.0, 9999.0)
var _last_built_target_pos: Vector3 = Vector3(9999.0, 0.0, 9999.0)
var _has_target: bool = false
var _last_hint: String = ""
var _last_warning: bool = false
var _survival_timer: float = 0.0
var _survival_cooldown: float = 0.0
var _survival_text: String = ""
var _danger_dim_active: bool = false
var _vis_alpha: float = 1.0
var _intro_finished: bool = false


func _ready() -> void:
	_build_visuals()
	GameManager.assist_setting_changed.connect(_on_assist_setting_changed)
	LocalizationManager.language_changed.connect(_on_language_changed)
	_apply_active_state(GameManager.is_assist_active())


func _exit_tree() -> void:
	if GameManager != null and GameManager.assist_setting_changed.is_connected(_on_assist_setting_changed):
		GameManager.assist_setting_changed.disconnect(_on_assist_setting_changed)
	if LocalizationManager != null and LocalizationManager.language_changed.is_connected(_on_language_changed):
		LocalizationManager.language_changed.disconnect(_on_language_changed)


func _on_language_changed(_loc: String) -> void:
	_last_hint = ""
	_refresh_guidance()


func _build_visuals() -> void:
	_imm_mesh = ImmediateMesh.new()
	_line_mesh_inst = MeshInstance3D.new()
	_line_mesh_inst.name = "GuideLineMesh"
	_line_mesh_inst.mesh = _imm_mesh
	_line_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var sh: Shader = load("res://shaders/guide_line.gdshader") as Shader
	_line_mat = ShaderMaterial.new()
	_line_mat.shader = sh
	_line_mat.set_shader_parameter("line_color", COLOR_AMBER)
	_line_mat.set_shader_parameter("scroll_speed", 1.25)
	_line_mat.set_shader_parameter("dash_frequency", 2.0)
	_line_mat.set_shader_parameter("intensity_scale", 1.0)
	_line_mat.set_shader_parameter("visibility_alpha", 1.0)
	_line_mat.set_shader_parameter("total_length", 1.0)
	_line_mesh_inst.material_override = _line_mat
	add_child(_line_mesh_inst)

	# Delicate flat floor halo ring around target base (never floats near eyes)
	_marker_inst = MeshInstance3D.new()
	_marker_inst.name = "TargetMarker"
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = 0.36
	ring.outer_radius = 0.42
	ring.rings = 20
	ring.ring_segments = 8
	_marker_inst.mesh = ring
	_marker_inst.scale = Vector3(1.0, 0.08, 1.0)
	_marker_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_marker_mat = StandardMaterial3D.new()
	_marker_mat.albedo_color = Color(0.85, 0.56, 0.16, 0.30)
	_marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_marker_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_marker_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_marker_mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	_marker_mat.distance_fade_min_distance = 1.6
	_marker_mat.distance_fade_max_distance = 2.6
	_marker_inst.material_override = _marker_mat
	_marker_inst.visible = false
	add_child(_marker_inst)


func setup(player_node: Node3D, entity_node: Node3D, warehouse_node: Node3D) -> void:
	_player = player_node
	_entity = entity_node
	_warehouse = warehouse_node
	_update_timer = 0.0
	_apply_active_state(GameManager.is_assist_active())


func set_intro_finished(done: bool) -> void:
	_intro_finished = done
	_update_timer = 0.0


func _on_assist_setting_changed(active: bool) -> void:
	_apply_active_state(active)


func _apply_active_state(active: bool) -> void:
	if _line_mesh_inst != null:
		_line_mesh_inst.visible = active
	if _marker_inst != null and not active:
		_marker_inst.visible = false
	if not active and _imm_mesh != null:
		_imm_mesh.clear_surfaces()
		_emit_hint("", false)
	assist_visibility_changed.emit(active)


func _should_auto_hide() -> bool:
	if GameManager.current_state != GameManager.GameState.PLAYING:
		return true
	if _player == null:
		return true
	if _player.has_method("is_in_locker") and bool(_player.call("is_in_locker")):
		return true
	if _player.has_method("is_holding_interaction") and bool(_player.call("is_holding_interaction")):
		return true
	if _has_target:
		var flat_p: Vector2 = Vector2(_player.global_position.x, _player.global_position.z)
		var flat_t: Vector2 = Vector2(_current_target_pos.x, _current_target_pos.z)
		if flat_p.distance_to(flat_t) < AUTO_HIDE_RADIUS:
			return true
	return false


func _process(delta: float) -> void:
	if not GameManager.is_assist_active():
		if _line_mesh_inst.visible:
			_apply_active_state(false)
		return

	if _player == null or _warehouse == null:
		return

	_pulse_time += delta
	if _survival_cooldown > 0.0:
		_survival_cooldown -= delta
	if _survival_timer > 0.0:
		_survival_timer -= delta

	var hide_visuals: bool = _should_auto_hide()
	var target_alpha: float = 0.0 if hide_visuals else 1.0
	_vis_alpha = lerpf(_vis_alpha, target_alpha, minf(1.0, delta * 8.0))
	_line_mat.set_shader_parameter("visibility_alpha", _vis_alpha)
	_line_mesh_inst.visible = _vis_alpha > 0.02

	# Subtle floor ring pulse around target base
	if _has_target and _marker_inst != null and not hide_visuals:
		var dist: float = _player.global_position.distance_to(_current_target_pos)
		_marker_inst.visible = dist <= MARKER_VISIBLE_DIST and _vis_alpha > 0.05
		if _marker_inst.visible:
			_marker_inst.global_position = Vector3(_current_target_pos.x, 0.03, _current_target_pos.z)
			var sc: float = 0.96 + 0.08 * sin(_pulse_time * 3.0)
			_marker_inst.scale = Vector3(sc, 0.08, sc)
			var mc: Color = _marker_mat.albedo_color
			mc.a = 0.30 * _vis_alpha
			_marker_mat.albedo_color = mc
	elif _marker_inst != null:
		_marker_inst.visible = false

	# Dim softly when UNIT-00 is nearby
	if _danger_dim_active:
		var dim: float = 0.20 + 0.10 * sin(_pulse_time * 12.0)
		_line_mat.set_shader_parameter("intensity_scale", dim)
	else:
		_line_mat.set_shader_parameter("intensity_scale", 1.0)

	_update_timer -= delta
	if _update_timer <= 0.0:
		_update_timer = UPDATE_INTERVAL
		_refresh_guidance()


func compute_path_to(target_pos: Vector3) -> PackedVector3Array:
	if _player == null:
		return PackedVector3Array()
	var nav_map: RID = get_world_3d().navigation_map
	if not nav_map.is_valid():
		return PackedVector3Array()
	if NavigationServer3D.map_get_iteration_id(nav_map) == 0:
		return PackedVector3Array()
	var start: Vector3 = Vector3(_player.global_position.x, 0.0, _player.global_position.z)
	var goal: Vector3 = Vector3(target_pos.x, 0.0, target_pos.z)
	return NavigationServer3D.map_get_path(nav_map, start, goal, true)


func trim_polyline(path: PackedVector3Array, start_trim: float, end_trim: float) -> PackedVector3Array:
	var result: PackedVector3Array = PackedVector3Array()
	if path.size() < 2:
		return result
	var total_len: float = 0.0
	var seg_lens: PackedFloat32Array = PackedFloat32Array()
	for i: int in range(path.size() - 1):
		var l: float = path[i].distance_to(path[i + 1])
		seg_lens.append(l)
		total_len += l
	if total_len <= start_trim + end_trim + 0.25:
		return result

	var end_dist: float = total_len - end_trim
	var accum: float = 0.0
	var started: bool = false
	for i: int in range(seg_lens.size()):
		var seg_l: float = seg_lens[i]
		if seg_l < 0.0001:
			continue
		var p0: Vector3 = path[i]
		var p1: Vector3 = path[i + 1]
		var next_accum: float = accum + seg_l
		if not started and next_accum >= start_trim:
			var t0: float = clampf((start_trim - accum) / seg_l, 0.0, 1.0)
			result.append(p0.lerp(p1, t0))
			started = true
		if started:
			if next_accum >= end_dist:
				var t1: float = clampf((end_dist - accum) / seg_l, 0.0, 1.0)
				result.append(p0.lerp(p1, t1))
				break
			else:
				result.append(p1)
		accum = next_accum
	return result


func _refresh_guidance() -> void:
	_check_survival_hints()

	var target_info: Dictionary = _resolve_priority_target()
	if target_info.is_empty():
		_has_target = false
		_imm_mesh.clear_surfaces()
		_marker_inst.visible = false
		return

	_has_target = true
	_current_target_pos = target_info["pos"] as Vector3
	var line_col: Color = target_info["color"] as Color
	var base_hint: String = str(target_info["hint"])

	_line_mat.set_shader_parameter("line_color", line_col)
	_marker_mat.albedo_color = Color(line_col.r, line_col.g, line_col.b, 0.30 * _vis_alpha)

	var moved_sq: float = _player.global_position.distance_squared_to(_last_built_player_pos)
	var target_changed: bool = _current_target_pos.distance_squared_to(_last_built_target_pos) > 0.04
	if moved_sq > REBUILD_DIST_SQ or target_changed or _imm_mesh.get_surface_count() == 0:
		var raw_path: PackedVector3Array = compute_path_to(_current_target_pos)
		var trimmed: PackedVector3Array = trim_polyline(raw_path, TRIM_START_DIST, TRIM_END_DIST)
		_rebuild_ribbon(trimmed)
		_last_built_player_pos = _player.global_position
		_last_built_target_pos = _current_target_pos

	if _survival_timer > 0.0 and _survival_text != "":
		_emit_hint(_survival_text, true)
	elif GameManager.shift_level == 1 and _intro_finished and _player.global_position.x < 10.0 and _player.global_position.z < 10.0:
		var mb: Node = _warehouse.get_node_or_null("ManualBook")
		if mb != null and not bool(mb.get("has_been_read")):
			_emit_hint(LocalizationManager.t("guide_manual_book"), false)
		else:
			_emit_hint(base_hint, false)
	else:
		_emit_hint(base_hint, false)


func _check_survival_hints() -> void:
	_danger_dim_active = false
	var entity_near: bool = false
	if _entity != null and _player != null:
		var in_locker: bool = _player.has_method("is_in_locker") and bool(_player.call("is_in_locker"))
		var dist: float = _player.global_position.distance_to(_entity.global_position)
		if dist < SURVIVAL_DANGER_DIST and not in_locker:
			entity_near = true
			_danger_dim_active = true
			if _survival_cooldown <= 0.0:
				_survival_text = LocalizationManager.t("guide_danger")
				_survival_timer = SURVIVAL_DURATION
				_survival_cooldown = SURVIVAL_COOLDOWN
				return

	if not entity_near and _player != null and _survival_cooldown <= 0.0:
		var bat: float = float(_player.get("battery"))
		if bat < 20.0:
			_survival_text = LocalizationManager.t("guide_low_bat")
			_survival_timer = SURVIVAL_DURATION
			_survival_cooldown = SURVIVAL_COOLDOWN


func _resolve_task_node(tid: String) -> Node3D:
	if _warehouse == null:
		return null
	var node_name: String = str(TASK_TARGET_NODES.get(tid, ""))
	if node_name != "":
		var n: Node3D = _warehouse.get_node_or_null(node_name) as Node3D
		if n != null:
			return n
	for ch: Node in _warehouse.get_children():
		if ch is Node3D and ch.has_meta("task_id") and str(ch.get_meta("task_id")) == tid:
			return ch as Node3D
	return null


func _resolve_priority_target() -> Dictionary:
	# 1. Carried target crate -> CargoReceiver if scanned, else ScanningDesk
	if _player.has_method("get_carried_crate"):
		var carried: Node = _player.call("get_carried_crate") as Node
		if carried != null and str(carried.get("task_id")) != "":
			if bool(carried.get("is_scanned")):
				var recv: Node3D = _warehouse.get_node_or_null("CargoReceiver_0") as Node3D
				if recv != null:
					return {
						"pos": recv.global_position,
						"color": COLOR_EMERALD,
						"hint": LocalizationManager.t("prompt_receiver_deposit", [str(carried.get("crate_code"))]),
					}
			var desk: Node3D = _warehouse.get_node_or_null("ScanningDesk") as Node3D
			if desk != null:
				return {
					"pos": desk.global_position,
					"color": COLOR_AMBER,
					"hint": LocalizationManager.t("guide_carry_to_desk"),
				}
	if _player.has_method("is_carrying_bio_canister") and bool(_player.call("is_carrying_bio_canister")):
		var desk_b: Node3D = _warehouse.get_node_or_null("ScanningDesk") as Node3D
		if desk_b != null:
			return {
				"pos": desk_b.global_position,
				"color": COLOR_AMBER,
				"hint": LocalizationManager.t("prompt_bio_canister_deliver"),
			}

	# 2. Unscanned crate sitting on ScanningDesk
	var scan_desk: Node3D = _warehouse.get_node_or_null("ScanningDesk") as Node3D
	if scan_desk != null and scan_desk.has_method("has_unscanned_crate") and bool(scan_desk.call("has_unscanned_crate")):
		return {
			"pos": scan_desk.global_position,
			"color": COLOR_AMBER,
			"hint": LocalizationManager.t("guide_scan_desk"),
		}

	var active_ids: Array[String] = TaskManager.get_active_task_ids()
	var carrying_beacon: bool = _player.has_method("is_carrying_beacon") and bool(_player.call("is_carrying_beacon"))

	# 3. Carried BeaconModule -> nearest incomplete active BeaconSocket
	if carrying_beacon:
		var best_sock: Node3D = null
		var best_s_dist: float = INF
		for tid: String in active_ids:
			if not tid.begins_with("beacon_") or TaskManager.is_task_completed(tid):
				continue
			var sock: Node3D = _resolve_task_node(tid)
			if sock == null:
				continue
			var sd: float = _player.global_position.distance_to(sock.global_position)
			if sd < best_s_dist:
				best_s_dist = sd
				best_sock = sock
		if best_sock != null:
			return {
				"pos": best_sock.global_position,
				"color": COLOR_AMBER,
				"hint": LocalizationManager.t("guide_beacon_mount"),
			}

	# 4. Any DataUploadTerminal / BlackBoxWipe READY_TO_COLLECT -> highest task priority (emerald)
	var ready_term: Node3D = null
	var ready_dist: float = INF
	var ready_hint_key: String = "guide_upload_collect"
	for tid: String in active_ids:
		if not (tid.begins_with("upload_") or tid.begins_with("black_box_")) or TaskManager.is_task_completed(tid):
			continue
		var term: Node3D = _resolve_task_node(tid)
		if term != null and term.has_method("is_ready_to_collect") and bool(term.call("is_ready_to_collect")):
			var td: float = _player.global_position.distance_to(term.global_position)
			if td < ready_dist:
				ready_dist = td
				ready_term = term
				ready_hint_key = "hud_blackbox_ready" if tid.begins_with("black_box_") else "guide_upload_collect"
	if ready_term != null:
		return {
			"pos": ready_term.global_position,
			"color": COLOR_EMERALD,
			"hint": LocalizationManager.t(ready_hint_key),
		}

	# 5. All tasks complete -> ExitAirlock
	if TaskManager.are_all_tasks_done():
		var airlock: Node3D = _warehouse.get_node_or_null("ExitAirlock") as Node3D
		if airlock != null:
			var hold_s: float = float(GameManager.get_effective_modifiers().get("airlock_hold", 0.0))
			return {
				"pos": airlock.global_position,
				"color": COLOR_EMERALD,
				"hint": LocalizationManager.t("guide_to_airlock_s10" if hold_s > 0.01 else "guide_to_airlock"),
			}

	# 6. Nearest incomplete active task (deprioritize currently-uploading terminals)
	var best_id: String = ""
	var best_node: Node3D = null
	var best_dist: float = INF
	var fallback_id: String = ""
	var fallback_node: Node3D = null
	var fallback_dist: float = INF
	for tid: String in active_ids:
		if TaskManager.is_task_completed(tid):
			continue
		var target_node: Node3D = _resolve_task_node(tid)
		if target_node == null:
			continue
		var d: float = _player.global_position.distance_to(target_node.global_position)
		var is_uploading_now: bool = target_node.has_method("is_uploading") and bool(target_node.call("is_uploading"))
		if is_uploading_now:
			if d < fallback_dist:
				fallback_dist = d
				fallback_id = tid
				fallback_node = target_node
		elif d < best_dist:
			best_dist = d
			best_id = tid
			best_node = target_node

	if best_node == null:
		best_id = fallback_id
		best_node = fallback_node
	if best_node == null:
		return {}

	# 7. For beacon socket when player has NO beacon, guide to nearest unmounted BeaconModule
	if best_id.begins_with("beacon_") and not carrying_beacon:
		var nearest_mod: Node3D = _find_nearest_unmounted_beacon()
		if nearest_mod != null:
			return {
				"pos": nearest_mod.global_position,
				"color": COLOR_AMBER,
				"hint": LocalizationManager.t("guide_beacon_pickup"),
			}

	# 8. For MagLockSafe when player/team lacks keycard, guide to paired KeycardPickup first
	if best_id.begins_with("mag_safe_"):
		var team_ok: bool = bool(best_node.get("team_has_keycard"))
		var player_ok: bool = _player.has_method("has_keycard") and bool(_player.call("has_keycard", best_id))
		if not team_ok and not player_ok:
			var card_node: Node3D = _warehouse.get_node_or_null("Keycard_" + best_id) as Node3D
			if card_node != null and card_node.visible:
				return {
					"pos": card_node.global_position,
					"color": Color(0.20, 0.85, 1.0, 0.44),
					"hint": LocalizationManager.t("prompt_keycard_take"),
				}

	var hint_text: String = _hint_for_task(best_id, best_node)
	return {
		"pos": best_node.global_position,
		"color": COLOR_AMBER,
		"hint": hint_text,
	}


func _find_nearest_unmounted_beacon() -> Node3D:
	var best: Node3D = null
	var best_d: float = INF
	for n: Node in get_tree().get_nodes_in_group("beacon_module"):
		if n is Node3D:
			var n3: Node3D = n as Node3D
			if bool(n3.get("is_mounted")) or bool(n3.get("is_carried")):
				continue
			var d: float = _player.global_position.distance_to(n3.global_position)
			if d < best_d:
				best_d = d
				best = n3
	return best


func _hint_for_task(tid: String, target_node: Node3D) -> String:
	match tid:
		"box_a14":
			return LocalizationManager.t("guide_box_a14")
		"box_b07":
			return LocalizationManager.t("guide_box_b07")
		"box_c03":
			return LocalizationManager.t("guide_box_c03")
		"box_d11":
			return LocalizationManager.t("guide_box_d11")
		"fuse_1", "fuse_2", "fuse_3":
			return LocalizationManager.t("guide_fuse")
		"relay_1", "relay_2", "relay_3":
			return LocalizationManager.t("guide_relay")
		"vent_1", "vent_2", "vent_3":
			return LocalizationManager.t("guide_valve")
		"upload_sec", "upload_pack", "upload_cold":
			if target_node != null and target_node.has_method("is_uploading") and bool(target_node.call("is_uploading")):
				return LocalizationManager.t("guide_upload_wait")
			return LocalizationManager.t("guide_upload_start")
		"gen_breaker", "gen_packing":
			return LocalizationManager.t("guide_gen")
		"beacon_a", "beacon_b", "beacon_c":
			return LocalizationManager.t("guide_beacon_mount")
		"clamp_1", "clamp_2":
			return LocalizationManager.t("guide_clamp")
		"signal_tap_1", "signal_tap_2":
			return LocalizationManager.t("prompt_signal_tap")
		"mag_safe_1", "mag_safe_2":
			return LocalizationManager.t("prompt_mag_safe_unlock")
		"bio_canister_1", "bio_canister_2":
			return LocalizationManager.t("prompt_bio_canister_take", [tid.to_upper()])
		"black_box_1", "black_box_2":
			return LocalizationManager.t("prompt_black_box_start")
	return ""


func _rebuild_ribbon(path: PackedVector3Array) -> void:
	_imm_mesh.clear_surfaces()
	if path.size() < 2:
		return

	var accum_dist: float = 0.0
	var total_len: float = 0.0
	for i: int in range(path.size() - 1):
		total_len += path[i].distance_to(path[i + 1])
	if total_len < 0.25:
		return

	_line_mat.set_shader_parameter("total_length", total_len)
	_imm_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in range(path.size()):
		var p: Vector3 = path[i]
		p.y = LINE_Y
		var dir: Vector3 = Vector3.FORWARD
		if i == 0:
			dir = path[1] - path[0]
		elif i == path.size() - 1:
			dir = path[i] - path[i - 1]
		else:
			dir = path[i + 1] - path[i - 1]
			accum_dist += path[i - 1].distance_to(path[i])
		if i == path.size() - 1:
			accum_dist += path[i - 1].distance_to(path[i])

		dir.y = 0.0
		if dir.length_squared() < 0.0001:
			dir = Vector3.FORWARD
		dir = dir.normalized()
		var side: Vector3 = Vector3(-dir.z, 0.0, dir.x) * RIBBON_HALF_WIDTH

		_imm_mesh.surface_set_uv(Vector2(accum_dist, 0.0))
		_imm_mesh.surface_add_vertex(p - side)
		_imm_mesh.surface_set_uv(Vector2(accum_dist, 1.0))
		_imm_mesh.surface_add_vertex(p + side)

	_imm_mesh.surface_end()


func _emit_hint(text: String, is_warning: bool) -> void:
	if text != _last_hint or is_warning != _last_warning:
		_last_hint = text
		_last_warning = is_warning
		hint_updated.emit(text, is_warning)
