class_name SpectatorUI
extends Control

@onready var rec_label: Label = $SafeMargin/TopLeft/VBox/RecRow/RecLabel
@onready var cam_label: Label = $SafeMargin/TopLeft/VBox/CamLabel
@onready var clock_label: Label = $SafeMargin/TopLeft/VBox/RecRow/ClockLabel
@onready var deadstock_label: Label = $SafeMargin/TopLeft/VBox/DeadstockLabel
@onready var squad_label: Label = $SafeMargin/TopRight/VBox/SquadLabel
@onready var tasks_label: Label = $SafeMargin/TopRight/VBox/TasksLabel
@onready var controls_label: Label = $SafeMargin/BottomCenter/Panel/Margin/ControlsLabel

var _blink_t: float = 0.0
var _last_info: Dictionary = {}


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	LocalizationManager.language_changed.connect(func(_loc: String) -> void: _refresh())


func update_state(info: Dictionary) -> void:
	_last_info = info.duplicate()
	visible = bool(info.get("active", false))
	if visible:
		_refresh()


func _process(delta: float) -> void:
	if not visible:
		return
	_blink_t += delta
	if rec_label != null:
		rec_label.modulate.a = 1.0 if fmod(_blink_t, 1.1) < 0.65 else 0.2
	if clock_label != null:
		clock_label.text = Time.get_time_string_from_system()


func _refresh() -> void:
	if _last_info.is_empty():
		return
	cam_label.text = str(_last_info.get("title", "CAM-02 // AISLE 00"))
	deadstock_label.text = LocalizationManager.t("spec_deadstock_tag")
	squad_label.text = LocalizationManager.t("spec_alive_fmt", [
		int(_last_info.get("alive_count", 0)),
		int(_last_info.get("total_count", 1)),
	])
	tasks_label.text = LocalizationManager.t("spec_tasks_fmt", [
		TaskManager.get_completed_count(),
		TaskManager.get_total_count(),
	])
	var ping_cd: float = float(_last_info.get("ping_cd", 0.0))
	var ic_cd: float = float(_last_info.get("intercom_cd", 0.0))
	var has_ic: bool = bool(_last_info.get("has_intercom", false))
	var ping_txt: String = LocalizationManager.t("spec_ready") if ping_cd <= 0.05 else ("%ds" % int(ceil(ping_cd)))
	var ic_txt: String = LocalizationManager.t("spec_no_ic") if not has_ic else (LocalizationManager.t("spec_ready") if ic_cd <= 0.05 else ("%ds" % int(ceil(ic_cd))))
	controls_label.text = LocalizationManager.t("spec_controls_fmt", [ping_txt, ic_txt])
