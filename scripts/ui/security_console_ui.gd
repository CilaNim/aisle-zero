class_name SecurityConsoleUI
extends Control

@onready var panel: PanelContainer = $Center/Panel
@onready var title_label: Label = $Center/Panel/Margin/VBox/TitleLabel
@onready var radar_caption: Label = $Center/Panel/Margin/VBox/RadarCaption
@onready var radar_rect: TextureRect = $Center/Panel/Margin/VBox/RadarFrame/RadarRect
@onready var intercom_caption: Label = $Center/Panel/Margin/VBox/IntercomCaption
@onready var cd_label: Label = $Center/Panel/Margin/VBox/CooldownLabel
@onready var btn_sector_a: Button = $Center/Panel/Margin/VBox/SectorRow/SectorABtn
@onready var btn_packing: Button = $Center/Panel/Margin/VBox/SectorRow/PackingBtn
@onready var btn_cold: Button = $Center/Panel/Margin/VBox/SectorRow/ColdBtn
@onready var close_btn: Button = $Center/Panel/Margin/VBox/CloseButton

var _console: SecurityConsole = null
var _is_open: bool = false


func _ready() -> void:
	add_to_group("security_console_ui")
	visible = false
	SafeAreaMargin.wrap_control(self, $Center)
	_apply_styles()
	GameManager.apply_mobile_touch_sizing(self)
	LocalizationManager.language_changed.connect(func(_loc: String) -> void: refresh_texts())
	btn_sector_a.pressed.connect(_on_intercom_pressed.bind("sector_a"))
	btn_packing.pressed.connect(_on_intercom_pressed.bind("packing_bay"))
	btn_cold.pressed.connect(_on_intercom_pressed.bind("cold_storage"))
	close_btn.pressed.connect(close_console)
	refresh_texts()


func _make_btn_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_content_margin_all(10)
	sb.set_corner_radius_all(2)
	return sb


func _apply_styles() -> void:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.036, 0.045, 0.95)
	sb.border_color = Color("#45b874")
	sb.border_width_left = 3
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.set_corner_radius_all(2)
	panel.add_theme_stylebox_override("panel", sb)

	var bn: StyleBoxFlat = _make_btn_style(Color(0.06, 0.11, 0.09, 0.95), Color("#3f7856"))
	var bh: StyleBoxFlat = _make_btn_style(Color(0.10, 0.22, 0.16, 0.98), Color("#5fd987"))
	var bd: StyleBoxFlat = _make_btn_style(Color(0.05, 0.06, 0.07, 0.7), Color("#2c343d"))
	for b: Button in [btn_sector_a, btn_packing, btn_cold, close_btn]:
		b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, 56.0)
		b.add_theme_stylebox_override("normal", bn)
		b.add_theme_stylebox_override("hover", bh)
		b.add_theme_stylebox_override("disabled", bd)


func refresh_texts() -> void:
	title_label.text = LocalizationManager.t("cctv_ui_title")
	radar_caption.text = LocalizationManager.t("cctv_radar_caption")
	intercom_caption.text = LocalizationManager.t("cctv_intercom_caption")
	btn_sector_a.text = LocalizationManager.t("cctv_sector_a")
	btn_packing.text = LocalizationManager.t("cctv_packing_bay")
	btn_cold.text = LocalizationManager.t("cctv_cold_storage")
	close_btn.text = LocalizationManager.t("cctv_close_btn")
	_update_cooldown_ui()


func open_for_console(console: SecurityConsole) -> void:
	if console == null:
		return
	_console = console
	if radar_rect != null:
		radar_rect.texture = console.get_radar_texture()
	_is_open = true
	visible = true
	refresh_texts()
	AudioManager.play_sfx_2d("ui_click", -6.0, 1.05)
	GameManager.set_state(GameManager.GameState.MINIGAME)


func close_console() -> void:
	if not _is_open:
		return
	_is_open = false
	visible = false
	AudioManager.play_sfx_2d("ui_click", -6.0, 0.92)
	if GameManager.current_state == GameManager.GameState.MINIGAME:
		GameManager.set_state(GameManager.GameState.PLAYING)


func _process(_delta: float) -> void:
	if not _is_open:
		return
	_update_cooldown_ui()


func _update_cooldown_ui() -> void:
	var cd: float = _console.intercom_cooldown if _console != null else 0.0
	var ready: bool = cd <= 0.01
	btn_sector_a.disabled = not ready
	btn_packing.disabled = not ready
	btn_cold.disabled = not ready
	if ready:
		cd_label.text = LocalizationManager.t("cctv_intercom_ready")
		cd_label.modulate = Color("#5fd987")
	else:
		cd_label.text = LocalizationManager.t("cctv_intercom_cd", [int(ceil(cd))])
		cd_label.modulate = Color("#d99b26")


func _on_intercom_pressed(sector_id: String) -> void:
	if _console == null:
		return
	if _console.trigger_intercom(sector_id):
		_update_cooldown_ui()


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open or event.is_echo():
		return
	if (
		event.is_action_pressed("pause_game")
		or event.is_action_pressed("interact")
		or event.is_action_pressed("toggle_clipboard")
	):
		get_viewport().set_input_as_handled()
		close_console()
