class_name DispatchVoiceSystem
extends Node

signal dispatch_subtitle_requested(sub_key: String, duration_sec: float)
signal dispatch_subtitle_cleared()

const PRIORITY_LOW: int = 1
const PRIORITY_MEDIUM: int = 2
const PRIORITY_HIGH: int = 3

const TAUNT_COOLDOWN_SEC: float = 55.0
const TAUNT_SUPPRESS_CHASE_DIST: float = 9.0
const AMBIENT_DUCK_DB: float = -5.0

const TASK_DONE_IDS: Array[String] = [
	"vo_task_done_01",
	"vo_task_done_02",
	"vo_task_done_03",
	"vo_task_done_04",
	"vo_task_done_05",
	"vo_task_done_06",
]

const AIRLOCK_OPEN_IDS: Array[String] = [
	"vo_airlock_open_01",
	"vo_airlock_open_02",
	"vo_airlock_open_03",
]

const TAUNT_IDS: Array[String] = [
	"vo_taunt_01",
	"vo_taunt_02",
	"vo_taunt_03",
	"vo_taunt_04",
	"vo_taunt_05",
	"vo_taunt_06",
	"vo_taunt_07",
	"vo_taunt_08",
]

var _vo_player: AudioStreamPlayer = null
var _current_line_id: String = ""
var _current_priority: int = 0
var _pending_line_id: String = ""
var _pending_priority: int = 0
var _ducking_active: bool = false
var _paused_by_focus_loss: bool = false
var _taunt_timer: float = 38.0
var _last_task_done_id: String = ""
var _last_airlock_id: String = ""
var _last_taunt_id: String = ""
var _shift_end_fired: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("dispatch_voice_system")
	_vo_player = AudioStreamPlayer.new()
	_vo_player.name = "DispatchVOPlayer"
	_vo_player.bus = &"VoiceClean"
	_vo_player.pitch_scale = 1.0
	_vo_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_vo_player)
	_vo_player.finished.connect(_on_vo_finished)

	if TaskManager != null:
		if not TaskManager.task_updated.is_connected(_on_task_updated):
			TaskManager.task_updated.connect(_on_task_updated)
		if not TaskManager.all_tasks_completed.is_connected(_on_all_tasks_completed):
			TaskManager.all_tasks_completed.connect(_on_all_tasks_completed)
	if GameManager != null:
		if not GameManager.shift_ended.is_connected(_on_shift_ended):
			GameManager.shift_ended.connect(_on_shift_ended)
		if not GameManager.app_focus_lost.is_connected(_on_app_focus_lost):
			GameManager.app_focus_lost.connect(_on_app_focus_lost)


func reset_for_new_shift() -> void:
	if _vo_player != null and is_instance_valid(_vo_player):
		_vo_player.stop()
		_vo_player.stream_paused = false
	_current_line_id = ""
	_current_priority = 0
	_pending_line_id = ""
	_pending_priority = 0
	_paused_by_focus_loss = false
	_shift_end_fired = false
	_taunt_timer = 38.0
	_set_ambient_duck(false)
	dispatch_subtitle_cleared.emit()


func _exit_tree() -> void:
	_set_ambient_duck(false)
	if TaskManager != null:
		if TaskManager.task_updated.is_connected(_on_task_updated):
			TaskManager.task_updated.disconnect(_on_task_updated)
		if TaskManager.all_tasks_completed.is_connected(_on_all_tasks_completed):
			TaskManager.all_tasks_completed.disconnect(_on_all_tasks_completed)
	if GameManager != null:
		if GameManager.shift_ended.is_connected(_on_shift_ended):
			GameManager.shift_ended.disconnect(_on_shift_ended)
		if GameManager.app_focus_lost.is_connected(_on_app_focus_lost):
			GameManager.app_focus_lost.disconnect(_on_app_focus_lost)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		if _paused_by_focus_loss and _vo_player != null:
			_vo_player.stream_paused = false
			_paused_by_focus_loss = false


func _process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)
	if GameManager == null or GameManager.current_state != GameManager.GameState.PLAYING:
		return
	if get_tree() != null and get_tree().paused:
		return
	if NetworkManager != null and NetworkManager.is_online() and not NetworkManager.is_authority():
		return
	if _shift_end_fired:
		return
	_taunt_timer -= dt
	if _taunt_timer > 0.0:
		return
	if is_playing_vo() or _is_entity_chasing_close(TAUNT_SUPPRESS_CHASE_DIST):
		_taunt_timer = 4.0
		return
	_taunt_timer = TAUNT_COOLDOWN_SEC + randf_range(0.0, 14.0)
	var line_id: String = pick_next_taunt_id()
	request_line(line_id, PRIORITY_LOW)


func _on_app_focus_lost() -> void:
	if _vo_player != null and (_vo_player.playing or _current_line_id != ""):
		_vo_player.stream_paused = true
		_paused_by_focus_loss = true


func _on_task_updated(_task_id: String, completed: bool) -> void:
	if not completed or _shift_end_fired:
		return
	if NetworkManager != null and NetworkManager.is_online() and not NetworkManager.is_authority():
		return
	if TaskManager != null and TaskManager.are_all_tasks_done():
		return
	request_line(pick_next_task_done_id(), PRIORITY_MEDIUM)


func _on_all_tasks_completed() -> void:
	if _shift_end_fired:
		return
	if NetworkManager != null and NetworkManager.is_online() and not NetworkManager.is_authority():
		return
	request_line(pick_next_airlock_id(), PRIORITY_MEDIUM)


func _on_shift_ended(victory: bool, stats: Dictionary) -> void:
	if not victory:
		return
	if NetworkManager != null and NetworkManager.is_online() and not NetworkManager.is_authority():
		return
	_shift_end_fired = true
	var lvl: int = int(stats.get("shift_level", GameManager.shift_level if GameManager != null else 1))
	var lore_cnt: int = GameManager.get_collected_lore_count() if GameManager != null else 0
	var line_id: String = get_shift_end_line_id(lvl, lore_cnt)
	request_line(line_id, PRIORITY_HIGH)


func get_shift_end_line_id(shift_level: int, lore_count: int) -> String:
	var lvl: int = maxi(1, shift_level)
	if lvl >= 10:
		return "vo_shift_end_10_true" if lore_count >= 8 else "vo_shift_end_10_escape"
	return "vo_shift_end_%02d" % lvl


func _pick_no_repeat(pool: Array[String], last_id: String) -> String:
	if pool.is_empty():
		return ""
	if pool.size() == 1:
		return pool[0]
	var candidate: String = pool[randi() % pool.size()]
	if candidate == last_id:
		var idx: int = (pool.find(last_id) + 1 + (randi() % (pool.size() - 1))) % pool.size()
		candidate = pool[idx]
	return candidate


func pick_next_task_done_id() -> String:
	_last_task_done_id = _pick_no_repeat(TASK_DONE_IDS, _last_task_done_id)
	return _last_task_done_id


func pick_next_airlock_id() -> String:
	_last_airlock_id = _pick_no_repeat(AIRLOCK_OPEN_IDS, _last_airlock_id)
	return _last_airlock_id


func pick_next_taunt_id() -> String:
	_last_taunt_id = _pick_no_repeat(TAUNT_IDS, _last_taunt_id)
	return _last_taunt_id


func request_line(base_id: String, priority: int) -> bool:
	if base_id == "":
		return false
	if NetworkManager != null and NetworkManager.is_online():
		if not NetworkManager.is_authority():
			return false
		_rpc_play_dispatch_line.rpc(base_id, priority)
		return true
	return _enqueue_or_play_local(base_id, priority)


@rpc("authority", "call_local", "reliable")
func _rpc_play_dispatch_line(base_id: String, priority: int) -> void:
	_enqueue_or_play_local(base_id, priority)


func _enqueue_or_play_local(base_id: String, priority: int) -> bool:
	if _vo_player == null:
		return false
	var playing: bool = _vo_player.playing and not _vo_player.stream_paused
	if not playing and _current_line_id == "":
		return _play_local_now(base_id, priority)
	if priority > _current_priority:
		_pending_line_id = ""
		_pending_priority = 0
		return _play_local_now(base_id, priority)
	if priority >= PRIORITY_MEDIUM and priority >= _pending_priority:
		_pending_line_id = base_id
		_pending_priority = priority
		return true
	return false


func _play_local_now(base_id: String, priority: int) -> bool:
	if AudioManager == null or _vo_player == null:
		return false
	var stream: AudioStream = AudioManager.get_dispatch_vo_stream(base_id)
	if stream == null:
		return false
	if _vo_player.playing:
		_vo_player.stop()
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = false
	_vo_player.bus = &"VoiceClean"
	_vo_player.pitch_scale = 1.0
	_vo_player.stream_paused = false
	_paused_by_focus_loss = false
	_vo_player.stream = stream
	_current_line_id = base_id
	_current_priority = priority
	_set_ambient_duck(true)
	_vo_player.play()
	var dur: float = maxf(1.2, stream.get_length()) + 0.4
	dispatch_subtitle_requested.emit("vo_sub_" + base_id, dur)
	return true


func _on_vo_finished() -> void:
	_current_line_id = ""
	_current_priority = 0
	if _pending_line_id != "":
		var next_id: String = _pending_line_id
		var next_pr: int = _pending_priority
		_pending_line_id = ""
		_pending_priority = 0
		_play_local_now(next_id, next_pr)
		return
	_set_ambient_duck(false)
	dispatch_subtitle_cleared.emit()


func _set_ambient_duck(active: bool) -> void:
	_ducking_active = active
	if AudioManager != null and AudioManager.has_method("set_ambient_duck_db"):
		AudioManager.set_ambient_duck_db(AMBIENT_DUCK_DB if active else 0.0)


func _is_entity_chasing_close(max_dist: float) -> bool:
	if get_tree() == null:
		return false
	var ents: Array[Node] = get_tree().get_nodes_in_group("entity")
	if ents.is_empty():
		return false
	var ent: Node3D = ents[0] as Node3D
	if ent == null:
		return false
	var st: int = int(ent.get("current_state"))
	# EntityAI.State: CHASE = 6, LETHAL_PUNISH = 10
	if st != 6 and st != 10:
		return false
	var pls: Array[Node] = get_tree().get_nodes_in_group("player")
	for p_n: Node in pls:
		var p3: Node3D = p_n as Node3D
		if p3 != null and ent.global_position.distance_to(p3.global_position) < max_dist:
			return true
	return false


func get_vo_player() -> AudioStreamPlayer:
	return _vo_player


func get_current_line_id() -> String:
	return _current_line_id


func get_current_priority() -> int:
	return _current_priority


func is_playing_vo() -> bool:
	return _vo_player != null and _vo_player.playing


func is_ducking_active() -> bool:
	return _ducking_active
