class_name AchievementToast
extends Control

@onready var panel: PanelContainer = $Anchor/ToastPanel
@onready var header_label: Label = $Anchor/ToastPanel/Margin/VBox/HeaderLabel
@onready var title_label: Label = $Anchor/ToastPanel/Margin/VBox/TitleLabel

var _queue: Array[String] = []
var _showing: bool = false
var _timer: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.visible = false
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.045, 0.068, 0.94)
	sb.border_color = Color("#e6b83a")
	sb.set_border_width_all(1)
	sb.border_width_left = 4
	sb.set_content_margin_all(12)
	sb.set_corner_radius_all(3)
	panel.add_theme_stylebox_override("panel", sb)
	GameManager.achievement_unlocked.connect(_on_achievement_unlocked)


func _on_achievement_unlocked(ach_id: String) -> void:
	_queue.append(ach_id)
	if not _showing:
		_show_next()


func _show_next() -> void:
	if _queue.is_empty():
		_showing = false
		panel.visible = false
		return
	var aid: String = _queue.pop_front()
	var spec: Dictionary = MutatorAchievementData.get_achievement(aid)
	if spec.is_empty():
		_show_next()
		return
	_showing = true
	_timer = 3.5
	header_label.text = LocalizationManager.t("ach_toast_header")
	title_label.text = LocalizationManager.t(str(spec["title_key"]))
	panel.modulate.a = 1.0
	panel.visible = true
	AudioManager.play_sfx_2d("beacon_lock", -4.0, 1.08)


func _process(delta: float) -> void:
	if not _showing:
		return
	_timer -= delta
	if _timer < 0.45:
		panel.modulate.a = clampf(_timer / 0.45, 0.0, 1.0)
	if _timer <= 0.0:
		_show_next()
