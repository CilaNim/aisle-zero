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
var _all_done_emitted: bool = false


func _ready() -> void:
	LocalizationManager.language_changed.connect(_on_language_changed)
	configure_for_shift(1)


func _on_language_changed(_locale: String) -> void:
	for task_id: String in active_task_ids:
		if tasks.has(task_id):
			var entry: Dictionary = tasks[task_id] as Dictionary
			entry["label"] = LocalizationManager.t("task_" + task_id)
			tasks[task_id] = entry
			task_updated.emit(task_id, bool(entry.get("completed", false)))


func configure_for_shift(shift_level: int) -> void:
	var ids: Array[String] = ShiftCampaignData.get_task_ids_for_shift(shift_level)
	if ids.is_empty():
		ids = TASK_IDS.duplicate()
	active_task_ids = ids
	tasks.clear()
	_all_done_emitted = false
	for task_id: String in active_task_ids:
		tasks[task_id] = {
			"id": task_id,
			"label": LocalizationManager.t("task_" + task_id),
			"completed": false,
		}
	tasks_reconfigured.emit()
	for task_id: String in active_task_ids:
		task_updated.emit(task_id, false)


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
