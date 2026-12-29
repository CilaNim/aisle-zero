extends Node

signal task_updated(task_id: String, completed: bool)
signal tasks_reconfigured()
signal all_tasks_completed()

const ALL_TASK_IDS: Array[String] = [
	"box_a14",
	"box_b07",
	"box_c03",
	"box_d11",
	"fuse_1",
	"fuse_2",
	"fuse_3",
	"relay_1",
	"relay_2",
	"relay_3",
	"vent_1",
	"vent_2",
	"vent_3",
	"upload_sec",
	"upload_pack",
	"upload_cold",
	"gen_breaker",
	"gen_packing",
	"beacon_a",
	"beacon_b",
	"beacon_c",
	"clamp_1",
	"clamp_2",
	"signal_tap_1",
	"signal_tap_2",
	"mag_safe_1",
	"mag_safe_2",
	"bio_canister_1",
	"bio_canister_2",
	"black_box_1",
	"black_box_2",
]

const TASK_IDS: Array[String] = [
	"box_a14",
	"box_b07",
	"fuse_1",
	"fuse_2",
	"vent_1",
	"vent_2",
]

var active_task_ids: Array[String] = []
var tasks: Dictionary = {}
var task_metadata: Dictionary = {}
var _all_done_emitted: bool = false


func _ready() -> void:
	LocalizationManager.language_changed.connect(_on_language_changed)
	configure_for_shift(1)


func _label_for_task(task_id: String) -> String:
	if task_metadata.has(task_id):
		var cid: String = str((task_metadata[task_id] as Dictionary).get("contract_id", ""))
		if cid != "":
			var clbl: String = ShiftTaskCatalog.get_contract_label(cid, LocalizationManager.current_locale)
			if clbl != "":
				return clbl
	return LocalizationManager.t("task_" + task_id)


func _on_language_changed(_locale: String) -> void:
	for task_id: String in active_task_ids:
		if tasks.has(task_id):
			var entry: Dictionary = tasks[task_id] as Dictionary
			entry["label"] = _label_for_task(task_id)
			tasks[task_id] = entry
			task_updated.emit(task_id, bool(entry.get("completed", false)))


func configure_from_layout(layout: Dictionary) -> void:
	var task_defs: Array = layout.get("tasks", []) as Array
	active_task_ids.clear()
	tasks.clear()
	task_metadata.clear()
	_all_done_emitted = false
	for td_v: Variant in task_defs:
		var td: Dictionary = td_v as Dictionary
		var tid: String = str(td.get("id", ""))
		if tid == "":
			continue
		active_task_ids.append(tid)
		task_metadata[tid] = td.duplicate()
		tasks[tid] = {
			"id": tid,
			"label": _label_for_task(tid),
			"completed": false,
		}
	tasks_reconfigured.emit()
	for tid: String in active_task_ids:
		task_updated.emit(tid, false)


func configure_for_shift(shift_level: int, custom_seed: int = 0) -> void:
	var s_val: int = custom_seed if custom_seed != 0 else (int(GameManager.current_shift_seed) if GameManager != null else 1)
	var muts: Array = GameManager.active_mutators if GameManager != null else []
	var layout: Dictionary = ShiftRandomizer.generate_shift_layout(shift_level, s_val, muts)
	if GameManager != null:
		GameManager.current_shift_layout = layout
	configure_from_layout(layout)


func get_task_metadata(task_id: String) -> Dictionary:
	if task_metadata.has(task_id):
		return (task_metadata[task_id] as Dictionary).duplicate()
	return {}


func get_incomplete_task_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for tid: String in active_task_ids:
		if is_task_completed(tid):
			continue
		if task_metadata.has(tid):
			var meta: Dictionary = task_metadata[tid] as Dictionary
			if meta.has("pos"):
				out.append(meta["pos"] as Vector3)
	return out


func reset_tasks() -> void:
	configure_for_shift(GameManager.shift_level if GameManager != null else 1)


func get_active_task_ids() -> Array[String]:
	return active_task_ids.duplicate()


func is_task_active(task_id: String) -> bool:
	return task_id in active_task_ids


func complete_task(task_id: String) -> void:
	if not tasks.has(task_id):
		return
	var entry: Dictionary = tasks[task_id] as Dictionary
	if bool(entry.get("completed", false)):
		return
	if NetworkManager.is_online():
		if NetworkManager.is_authority():
			_rpc_sync_task_completed.rpc(task_id)
		else:
			_rpc_request_complete_task.rpc_id(1, task_id)
		return
	_apply_task_completed(task_id)


func _apply_task_completed(task_id: String) -> void:
	if not tasks.has(task_id):
		return
	var entry: Dictionary = tasks[task_id] as Dictionary
	if bool(entry.get("completed", false)):
		return
	entry["completed"] = true
	tasks[task_id] = entry
	task_updated.emit(task_id, true)
	if are_all_tasks_done() and not _all_done_emitted:
		_all_done_emitted = true
		AudioManager.play_sfx_2d("airlock_unlock", 0.0, 1.0)
		all_tasks_completed.emit()


@rpc("any_peer", "reliable")
func _rpc_request_complete_task(task_id: String) -> void:
	if not multiplayer.is_server():
		return
	if not tasks.has(task_id):
		return
	var entry: Dictionary = tasks[task_id] as Dictionary
	if bool(entry.get("completed", false)):
		return
	_rpc_sync_task_completed.rpc(task_id)


@rpc("authority", "call_local", "reliable")
func _rpc_sync_task_completed(task_id: String) -> void:
	_apply_task_completed(task_id)


func is_task_completed(task_id: String) -> bool:
	if not tasks.has(task_id):
		return false
	var entry: Dictionary = tasks[task_id] as Dictionary
	return bool(entry.get("completed", false))


func get_completed_count() -> int:
	var count: int = 0
	for task_id: Variant in tasks.keys():
		var entry: Dictionary = tasks[task_id] as Dictionary
		if bool(entry.get("completed", false)):
			count += 1
	return count


func get_total_count() -> int:
	return tasks.size()


func are_all_tasks_done() -> bool:
	return get_total_count() > 0 and get_completed_count() >= get_total_count()
