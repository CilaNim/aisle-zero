class_name VectraUpgradeUI
extends Control

signal closed()

@onready var panel: PanelContainer = $Center/Panel
@onready var title_label: Label = $Center/Panel/Margin/VBox/TitleLabel
@onready var credits_label: Label = $Center/Panel/Margin/VBox/CreditsLabel
@onready var list_vbox: VBoxContainer = $Center/Panel/Margin/VBox/UpgradeList
@onready var close_btn: Button = $Center/Panel/Margin/VBox/CloseButton

var _is_open: bool = false
var _opened_from_end_screen: bool = false
var _buy_buttons: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("vectra_upgrade_ui")
	visible = false
	SafeAreaMargin.wrap_control(self, $Center)
	_apply_styles()
	GameManager.apply_mobile_touch_sizing(self)
	GameManager.credits_changed.connect(func(_amt: int) -> void:
		if _is_open:
			refresh_ui()
	)
	GameManager.upgrades_changed.connect(func() -> void:
		if _is_open:
			refresh_ui()
	)
	LocalizationManager.language_changed.connect(func(_loc: String) -> void:
		if _is_open:
			refresh_ui()
	)
	close_btn.pressed.connect(close_terminal)
	refresh_ui()


func _make_btn_style(bg: Color, border: Color, pad: int = 8) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_content_margin_all(pad)
	sb.set_corner_radius_all(2)
	return sb


func _apply_styles() -> void:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.022, 0.036, 0.056, 0.96)
	sb.border_color = Color("#4bb8e8")
	sb.border_width_left = 3
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.set_corner_radius_all(2)
	panel.add_theme_stylebox_override("panel", sb)

	close_btn.custom_minimum_size.y = maxf(close_btn.custom_minimum_size.y, 56.0)
	close_btn.add_theme_stylebox_override("normal", _make_btn_style(Color(0.08, 0.10, 0.14, 0.95), Color("#4a525e"), 10))
	close_btn.add_theme_stylebox_override("hover", _make_btn_style(Color(0.14, 0.18, 0.24, 0.98), Color("#4bb8e8"), 10))


func open_terminal(from_end_screen: bool = false) -> void:
	_opened_from_end_screen = from_end_screen
	_is_open = true
	visible = true
	refresh_ui()
	AudioManager.play_sfx_2d("ui_click", -6.0, 1.04)
	if not from_end_screen:
		GameManager.set_state(GameManager.GameState.MINIGAME)
	else:
		GameManager.set_cursor_captured_safe(false)


func close_terminal() -> void:
	if not _is_open:
		return
	_is_open = false
	visible = false
	AudioManager.play_sfx_2d("ui_click", -6.0, 0.92)
	if not _opened_from_end_screen and GameManager.current_state == GameManager.GameState.MINIGAME:
		GameManager.set_state(GameManager.GameState.PLAYING)
	closed.emit()


func refresh_ui() -> void:
	title_label.text = LocalizationManager.t("gear_ui_title")
	credits_label.text = LocalizationManager.t("gear_ui_balance", [GameManager.credits])
	close_btn.text = LocalizationManager.t("gear_close_btn")

	for child: Node in list_vbox.get_children():
		child.queue_free()
	_buy_buttons.clear()

	for upg: Dictionary in UpgradeProtocolData.get_all_upgrades():
		var uid: String = str(upg["id"])
		var cost: int = int(upg["cost"])
		var owned: bool = GameManager.has_upgrade(uid)
		var can_afford: bool = GameManager.credits >= cost

		var row_panel: PanelContainer = PanelContainer.new()
		var rsb: StyleBoxFlat = StyleBoxFlat.new()
		rsb.bg_color = Color(0.04, 0.065, 0.095, 0.92)
		rsb.border_color = Color("#5fd987") if owned else Color("#2f4254")
		rsb.set_border_width_all(1)
		rsb.set_content_margin_all(12)
		rsb.set_corner_radius_all(2)
		row_panel.add_theme_stylebox_override("panel", rsb)

		var hbox: HBoxContainer = HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 16)
		row_panel.add_child(hbox)

		var info: VBoxContainer = VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 3)
		hbox.add_child(info)

		var name_lbl: Label = Label.new()
		name_lbl.text = LocalizationManager.t(str(upg["name_key"]))
		name_lbl.add_theme_font_size_override("font_size", 18)
		name_lbl.modulate = Color("#5fd987") if owned else Color("#e6edf5")
		info.add_child(name_lbl)

		var desc_lbl: Label = Label.new()
		desc_lbl.text = LocalizationManager.t(str(upg["desc_key"]))
		desc_lbl.add_theme_font_size_override("font_size", 14)
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.modulate = Color("#a8b4c4")
		info.add_child(desc_lbl)

		var buy_btn: Button = Button.new()
		buy_btn.custom_minimum_size = Vector2(170, 44)
		buy_btn.add_theme_font_size_override("font_size", 15)
		if owned:
			buy_btn.text = LocalizationManager.t("gear_btn_installed")
			buy_btn.disabled = true
			buy_btn.add_theme_stylebox_override("disabled", _make_btn_style(Color(0.08, 0.16, 0.11, 0.9), Color("#5fd987")))
			buy_btn.add_theme_color_override("font_disabled_color", Color("#5fd987"))
		else:
			buy_btn.text = LocalizationManager.t("gear_btn_buy", [cost])
			buy_btn.disabled = not can_afford
			buy_btn.add_theme_stylebox_override("normal", _make_btn_style(Color(0.14, 0.12, 0.05, 0.95), Color("#d99b26")))
			buy_btn.add_theme_stylebox_override("hover", _make_btn_style(Color(0.24, 0.19, 0.07, 0.98), Color("#f5c256")))
			buy_btn.add_theme_stylebox_override("disabled", _make_btn_style(Color(0.05, 0.06, 0.08, 0.75), Color("#303842")))
			buy_btn.pressed.connect(_on_buy_pressed.bind(uid))

		hbox.add_child(buy_btn)
		list_vbox.add_child(row_panel)
		_buy_buttons[uid] = buy_btn


func _on_buy_pressed(upgrade_id: String) -> void:
	if GameManager.buy_upgrade(upgrade_id):
		AudioManager.play_sfx_2d("ui_click", -4.0, 1.18)
		refresh_ui()


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open or event.is_echo():
		return
	if (
		event.is_action_pressed("pause_game")
		or event.is_action_pressed("interact")
		or event.is_action_pressed("toggle_clipboard")
	):
		get_viewport().set_input_as_handled()
		close_terminal()
