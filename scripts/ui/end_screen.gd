class_name EndScreen
extends Control

signal gear_requested()

@onready var panel: PanelContainer = $Center/CenterPanel
@onready var title_label: Label = $Center/CenterPanel/Margin/VBox/TitleLabel
@onready var ending_badge_label: Label = $Center/CenterPanel/Margin/VBox/EndingBadgeLabel
@onready var story_subtitle_label: Label = $Center/CenterPanel/Margin/VBox/StorySubtitleLabel
@onready var story_report_label: Label = $Center/CenterPanel/Margin/VBox/StoryReportLabel
@onready var stats_label: Label = $Center/CenterPanel/Margin/VBox/StatsLabel
@onready var rank_label: Label = $Center/CenterPanel/Margin/VBox/RankLabel
@onready var economy_label: Label = $Center/CenterPanel/Margin/VBox/EconomyLabel
@onready var diff_caption: Label = $Center/CenterPanel/Margin/VBox/DiffCaption
@onready var diff_easy_btn: Button = $Center/CenterPanel/Margin/VBox/DiffRow/EasyBtn
@onready var diff_std_btn: Button = $Center/CenterPanel/Margin/VBox/DiffRow/StdBtn
@onready var diff_hard_btn: Button = $Center/CenterPanel/Margin/VBox/DiffRow/HardBtn
@onready var diff_night_btn: Button = $Center/CenterPanel/Margin/VBox/DiffRow/NightBtn
@onready var primary_btn: Button = $Center/CenterPanel/Margin/VBox/PrimaryButton
@onready var gear_btn: Button = $Center/CenterPanel/Margin/VBox/GearButton
@onready var menu_btn: Button = $Center/CenterPanel/Margin/VBox/MenuButton

var _last_victory: bool = false
var _last_stats: Dictionary = {}
var _dispatch_panel: PanelContainer = null
var _dispatch_header_label: Label = null
var _dispatch_body_label: Label = null
var _dispatch_sub_key: String = ""
var _dispatch_sub_timer: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	SafeAreaMargin.wrap_control(self, $Center)
	_apply_styles()
	_build_dispatch_subtitle_panel()
	GameManager.apply_mobile_touch_sizing(self)
	LocalizationManager.language_changed.connect(func(_loc: String) -> void: refresh_texts())
	refresh_texts()
	GameManager.shift_ended.connect(_on_shift_ended)
	diff_easy_btn.pressed.connect(_on_diff_selected.bind(GameManager.DifficultyPreset.EASY))
	diff_std_btn.pressed.connect(_on_diff_selected.bind(GameManager.DifficultyPreset.STANDARD))
	diff_hard_btn.pressed.connect(_on_diff_selected.bind(GameManager.DifficultyPreset.HARD))
	diff_night_btn.pressed.connect(_on_diff_selected.bind(GameManager.DifficultyPreset.NIGHTMARE))
	primary_btn.pressed.connect(_on_primary_pressed)
	if gear_btn != null:
		gear_btn.pressed.connect(func() -> void: gear_requested.emit())
	menu_btn.pressed.connect(_on_menu_pressed)
	GameManager.credits_changed.connect(func(_amt: int) -> void:
		if visible and not _last_stats.is_empty():
			_render_economy_summary()
	)


func _process(delta: float) -> void:
	if _dispatch_sub_timer > 0.0:
		_dispatch_sub_timer -= delta
		if _dispatch_sub_timer <= 0.0:
			hide_dispatch_subtitle()


func _build_dispatch_subtitle_panel() -> void:
	var c_node: Node = get_node_or_null("Center")
	var safe_host: Control = c_node.get_parent() as Control if (c_node != null and c_node.get_parent() is Control) else self
	if safe_host == null:
		safe_host = self
	var overlay: Control = Control.new()
	overlay.name = "DispatchSubtitleOverlay"
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	safe_host.add_child(overlay)

	_dispatch_panel = PanelContainer.new()
	_dispatch_panel.name = "DispatchSubtitlePanel"
	_dispatch_panel.visible = false
	_dispatch_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dispatch_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_dispatch_panel.offset_left = 120.0
	_dispatch_panel.offset_right = -120.0
	_dispatch_panel.offset_top = -118.0
	_dispatch_panel.offset_bottom = -20.0
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.025, 0.036, 0.055, 0.92)
	sb.border_color = Color("#d99b26")
	sb.border_width_left = 3
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.set_corner_radius_all(2)
	_dispatch_panel.add_theme_stylebox_override("panel", sb)

	var m: MarginContainer = MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 20)
	m.add_theme_constant_override("margin_top", 10)
	m.add_theme_constant_override("margin_right", 20)
	m.add_theme_constant_override("margin_bottom", 10)
	_dispatch_panel.add_child(m)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 4)
	m.add_child(vb)

	_dispatch_header_label = Label.new()
	_dispatch_header_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dispatch_header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dispatch_header_label.add_theme_font_size_override("font_size", 14)
	_dispatch_header_label.modulate = Color("#f5c256")
	vb.add_child(_dispatch_header_label)

	_dispatch_body_label = Label.new()
	_dispatch_body_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dispatch_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dispatch_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dispatch_body_label.add_theme_font_size_override("font_size", 17)
	_dispatch_body_label.modulate = Color("#eceef2")
	vb.add_child(_dispatch_body_label)

	overlay.add_child(_dispatch_panel)


func show_dispatch_subtitle(sub_key: String, duration_sec: float) -> void:
	if _dispatch_panel == null or _dispatch_header_label == null or _dispatch_body_label == null:
		return
	_dispatch_sub_key = sub_key
	_dispatch_sub_timer = maxf(0.8, duration_sec)
	_dispatch_header_label.text = LocalizationManager.t("dispatch_pa_header")
	_dispatch_body_label.text = LocalizationManager.t(sub_key)
	_dispatch_panel.visible = true


func hide_dispatch_subtitle() -> void:
	_dispatch_sub_key = ""
	_dispatch_sub_timer = 0.0
	if _dispatch_panel != null:
		_dispatch_panel.visible = false


func _make_btn_style(bg: Color, border: Color, pad: int = 12) -> StyleBoxFlat:
	var n: StyleBoxFlat = StyleBoxFlat.new()
	n.bg_color = bg
	n.border_color = border
	n.set_border_width_all(1)
	n.set_content_margin_all(pad)
	n.set_corner_radius_all(2)
	return n


func _apply_styles() -> void:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.027, 0.039, 0.059, 0.92)
	sb.border_color = Color("#242d3a")
	sb.set_border_width_all(1)
	sb.border_width_left = 3
	sb.set_corner_radius_all(2)
	panel.add_theme_stylebox_override("panel", sb)

	if primary_btn is HorrorMenuButton:
		(primary_btn as HorrorMenuButton).configure_horror("01", "", "", true, false, 1.3)
	if gear_btn is HorrorMenuButton:
		(gear_btn as HorrorMenuButton).configure_horror("02", LocalizationManager.t("end_gear_btn"), "CR", false, false, 2.4)
	if menu_btn is HorrorMenuButton:
		(menu_btn as HorrorMenuButton).configure_horror("03", LocalizationManager.t("btn_main_menu"), "", false, true, 3.5)


func _sync_difficulty_ui() -> void:
	var buttons: Array[Dictionary] = [
		{"btn": diff_easy_btn, "preset": GameManager.DifficultyPreset.EASY},
		{"btn": diff_std_btn, "preset": GameManager.DifficultyPreset.STANDARD},
		{"btn": diff_hard_btn, "preset": GameManager.DifficultyPreset.HARD},
		{"btn": diff_night_btn, "preset": GameManager.DifficultyPreset.NIGHTMARE},
	]
	for item: Dictionary in buttons:
		var b: Button = item["btn"] as Button
		var active: bool = (item["preset"] as GameManager.DifficultyPreset) == GameManager.current_difficulty
		if active:
			b.add_theme_stylebox_override("normal", _make_btn_style(Color(0.22, 0.16, 0.06, 0.96), Color("#d99b26"), 8))
			b.add_theme_color_override("font_color", Color("#f5c256"))
		else:
			b.add_theme_stylebox_override("normal", _make_btn_style(Color(0.07, 0.09, 0.12, 0.90), Color("#424a56"), 8))
			b.add_theme_color_override("font_color", Color("#bfc5ce"))
		b.add_theme_stylebox_override("hover", _make_btn_style(Color(0.16, 0.13, 0.08, 0.95), Color("#d99b26"), 8))


func _on_diff_selected(preset: GameManager.DifficultyPreset) -> void:
	GameManager.set_difficulty(preset)
	_sync_difficulty_ui()


func refresh_texts() -> void:
	diff_easy_btn.text = LocalizationManager.t("diff_easy")
	diff_std_btn.text = LocalizationManager.t("diff_standard")
	diff_hard_btn.text = LocalizationManager.t("diff_hard")
	diff_night_btn.text = LocalizationManager.t("diff_nightmare")
	if diff_caption != null:
		diff_caption.text = LocalizationManager.t("end_diff_caption")
	if gear_btn != null:
		if gear_btn is HorrorMenuButton:
			(gear_btn as HorrorMenuButton).set_horror_texts(LocalizationManager.t("end_gear_btn"), "CR")
		else:
			gear_btn.text = LocalizationManager.t("end_gear_btn")
	if menu_btn is HorrorMenuButton:
		(menu_btn as HorrorMenuButton).set_horror_texts(LocalizationManager.t("btn_main_menu"), "")
	else:
		menu_btn.text = LocalizationManager.t("btn_main_menu")
	_sync_difficulty_ui()
	if not _last_stats.is_empty():
		_render_report(_last_victory, _last_stats)
	if _dispatch_panel != null and _dispatch_panel.visible and _dispatch_sub_key != "":
		_dispatch_header_label.text = LocalizationManager.t("dispatch_pa_header")
		_dispatch_body_label.text = LocalizationManager.t(_dispatch_sub_key)


func _on_shift_ended(victory: bool, stats: Dictionary) -> void:
	_last_victory = victory
	_last_stats = stats.duplicate()
	visible = true
	refresh_texts()


func _render_report(victory: bool, stats: Dictionary) -> void:
	var level: int = int(stats.get("shift_level", GameManager.shift_level))
	var lore_count: int = GameManager.get_collected_lore_count()
	var defeat_reason: String = str(stats.get("game_over_reason", "captured"))
	var report: Dictionary = LoreDatabase.get_ending_report(victory, level, lore_count, defeat_reason)
	var is_true: bool = bool(report.get("is_true_ending", false))
	var kind: String = str(report.get("ending_kind", "progress"))

	if ending_badge_label != null:
		if victory and level == 10:
			ending_badge_label.visible = true
			ending_badge_label.text = LocalizationManager.t("end_badge_true" if is_true else "end_badge_normal")
			ending_badge_label.modulate = Color("#5fd987") if is_true else Color("#f5c256")
		else:
			ending_badge_label.visible = false

	title_label.text = str(report["title"])
	if is_true:
		title_label.modulate = Color("#5fd987")
		story_subtitle_label.modulate = Color("#f5c256")
	elif kind == "normal" or victory:
		title_label.modulate = Color("#d99b26")
		story_subtitle_label.modulate = Color("#e6c07b")
	else:
		title_label.modulate = Color("#d92626")
		story_subtitle_label.modulate = Color("#ff6b60")

	story_subtitle_label.text = str(report["subtitle"])
	story_report_label.text = str(report["body"])

	if NetworkManager.is_online() and not NetworkManager.is_authority():
		primary_btn.disabled = true
		var w_txt: String = LocalizationManager.t("end_wait_host")
		if primary_btn is HorrorMenuButton:
			(primary_btn as HorrorMenuButton).set_horror_texts(w_txt, "WAIT")
		else:
			primary_btn.text = w_txt
	else:
		primary_btn.disabled = false
		var p_txt: String = LocalizationManager.t("end_next_shift", [level + 1]) if victory else LocalizationManager.t("end_retry")
		if primary_btn is HorrorMenuButton:
			(primary_btn as HorrorMenuButton).set_horror_texts(p_txt, "OK" if victory else "RETRY")
		else:
			primary_btn.text = p_txt

	var elapsed: float = float(stats.get("elapsed_time", 0.0))
	var mins: int = int(elapsed) / 60
	var secs: int = int(elapsed) % 60
	var diff_name: String = GameManager.get_difficulty_name()
	var noise_alerts: int = int(stats.get("noise_alerts", 0))
	var detections: int = int(stats.get("detections", 0))
	var base_stats: String = LocalizationManager.t("end_stats", [
		level, diff_name, GameManager.best_shift_completed, lore_count, mins, secs, noise_alerts, detections
	])
	if NetworkManager.is_online():
		var surv: int = int(stats.get("survived_count", NetworkManager.get_alive_peer_ids().size()))
		var tot: int = int(stats.get("total_players", maxi(1, NetworkManager.players.size())))
		base_stats += "\n" + LocalizationManager.t("end_coop_survived", [surv, tot])
	stats_label.text = base_stats
	_render_economy_summary()


func _render_economy_summary() -> void:
	var sum: Dictionary = GameManager.last_shift_summary
	var rank: String = str(sum.get("rank", "—"))
	var proto_ok: bool = bool(sum.get("protocol_completed", false))
	var earned: int = int(sum.get("credits_earned", 0))
	if rank_label != null:
		rank_label.text = LocalizationManager.t("end_rank_fmt", [rank])
		match rank:
			"S": rank_label.modulate = Color("#5fd987")
			"A": rank_label.modulate = Color("#6be0ff")
			"B": rank_label.modulate = Color("#f5c256")
			"C": rank_label.modulate = Color("#e0985c")
			_: rank_label.modulate = Color("#9aa4b2")
	if economy_label != null:
		var p_txt: String = LocalizationManager.t("end_proto_ok" if proto_ok else "end_proto_fail")
		economy_label.text = LocalizationManager.t("end_economy_fmt", [p_txt, earned, GameManager.credits])


func _on_primary_pressed() -> void:
	visible = false
	if NetworkManager.is_online():
		if NetworkManager.is_authority():
			var next_s: int = GameManager.shift_level + (1 if _last_victory else 0)
			NetworkManager.start_coop_shift(next_s, int(GameManager.current_difficulty))
		return
	GameManager.start_new_shift(_last_victory)


func _on_menu_pressed() -> void:
	visible = false
	get_tree().paused = false
	NetworkManager.disconnect_session()
	GameManager.set_state(GameManager.GameState.MENU)
	SceneTransitionManager.transition_to("main_menu")
