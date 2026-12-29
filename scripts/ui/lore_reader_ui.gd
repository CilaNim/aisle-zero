class_name LoreReaderUI
extends Control

@onready var panel: PanelContainer = $Center/Panel
@onready var code_label: Label = $Center/Panel/Margin/VBox/MetaRow/CodeLabel
@onready var zone_label: Label = $Center/Panel/Margin/VBox/MetaRow/ZoneLabel
@onready var title_label: Label = $Center/Panel/Margin/VBox/TitleLabel
@onready var author_label: Label = $Center/Panel/Margin/VBox/AuthorLabel
@onready var body_label: Label = $Center/Panel/Margin/VBox/BodyLabel
@onready var close_btn: Button = $Center/Panel/Margin/VBox/CloseButton

var _is_open: bool = false
var _current_log_id: String = ""


func _ready() -> void:
	add_to_group("lore_reader_ui")
	visible = false
	SafeAreaMargin.wrap_control(self, $Center)
	_apply_styles()
	GameManager.apply_mobile_touch_sizing(self)
	LocalizationManager.language_changed.connect(func(_loc: String) -> void: refresh_texts())
	refresh_texts()
	close_btn.pressed.connect(close_reader)


func refresh_texts() -> void:
	close_btn.text = LocalizationManager.t("lore_close_btn")
	if _current_log_id != "":
		var entry: Dictionary = LoreDatabase.get_entry(_current_log_id)
		if not entry.is_empty():
			code_label.text = str(entry["code"])
			zone_label.text = str(entry["zone"])
			title_label.text = str(entry["title"])
			author_label.text = LocalizationManager.t("dossier_source", [str(entry["author"])])
			body_label.text = str(entry["body"])


func _apply_styles() -> void:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.027, 0.039, 0.059, 0.94)
	sb.border_color = Color("#d99b26")
	sb.border_width_left = 3
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.set_corner_radius_all(2)
	panel.add_theme_stylebox_override("panel", sb)

	var bn: StyleBoxFlat = StyleBoxFlat.new()
	bn.bg_color = Color(0.08, 0.10, 0.13, 0.95)
	bn.border_color = Color("#4a525e")
	bn.set_border_width_all(1)
	bn.set_content_margin_all(10)
	close_btn.custom_minimum_size.y = maxf(close_btn.custom_minimum_size.y, 56.0)
	close_btn.add_theme_stylebox_override("normal", bn)
	var bh: StyleBoxFlat = bn.duplicate() as StyleBoxFlat
	bh.border_color = Color("#d99b26")
	close_btn.add_theme_stylebox_override("hover", bh)


func open_log(log_id: String) -> void:
	var entry: Dictionary = LoreDatabase.get_entry(log_id)
	if entry.is_empty():
		return
	_current_log_id = log_id
	refresh_texts()
	_is_open = true
	visible = true
	GameManager.set_state(GameManager.GameState.MINIGAME)


func close_reader() -> void:
	if not _is_open:
		return
	_is_open = false
	visible = false
	AudioManager.play_sfx_2d("ui_click", -6.0, 0.95)
	if GameManager.current_state == GameManager.GameState.MINIGAME:
		GameManager.set_state(GameManager.GameState.PLAYING)


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event.is_echo():
		return
	if (
		event.is_action_pressed("pause_game")
		or event.is_action_pressed("interact")
		or event.is_action_pressed("toggle_clipboard")
	):
		get_viewport().set_input_as_handled()
		close_reader()
