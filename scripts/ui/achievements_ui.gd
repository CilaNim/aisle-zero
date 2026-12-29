class_name AchievementsUI
extends PanelContainer

signal closed()

@onready var title_label: Label = $Margin/VBox/TitleRow/TitleLabel
@onready var close_btn: Button = $Margin/VBox/TitleRow/CloseBtn
@onready var grid: GridContainer = $Margin/VBox/Scroll/Grid


func _ready() -> void:
	add_to_group("achievements_ui")
	visible = false
	GameManager.apply_mobile_touch_sizing(self)
	var psb: StyleBoxFlat = StyleBoxFlat.new()
	psb.bg_color = Color(0.025, 0.038, 0.056, 0.96)
	psb.border_color = Color("#e6b83a")
	psb.set_border_width_all(1)
	psb.border_width_left = 3
	psb.set_content_margin_all(18)
	psb.set_corner_radius_all(3)
	add_theme_stylebox_override("panel", psb)

	close_btn.pressed.connect(func() -> void:
		visible = false
		closed.emit()
	)
	GameManager.achievement_unlocked.connect(func(_id: String) -> void:
		if visible:
			refresh_view()
	)
	LocalizationManager.language_changed.connect(func(_loc: String) -> void: refresh_view())
	refresh_view()


func close_achievements() -> void:
	visible = false
	closed.emit()


func open_achievements() -> void:
	refresh_view()
	visible = true


func refresh_view() -> void:
	var all_ach: Array[Dictionary] = MutatorAchievementData.get_all_achievements()
	var unlocked_cnt: int = GameManager.unlocked_achievements.size()
	title_label.text = LocalizationManager.t("ach_panel_title", [unlocked_cnt, all_ach.size()])
	close_btn.text = LocalizationManager.t("btn_close")
	for ch: Node in grid.get_children():
		grid.remove_child(ch)
		ch.queue_free()

	for spec: Dictionary in all_ach:
		var aid: String = str(spec["id"])
		var unlocked: bool = GameManager.is_achievement_unlocked(aid)
		var card: PanelContainer = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var csb: StyleBoxFlat = StyleBoxFlat.new()
		csb.bg_color = Color(0.055, 0.085, 0.068, 0.95) if unlocked else Color(0.045, 0.055, 0.072, 0.90)
		csb.border_color = Color("#5fd987") if unlocked else Color("#333f50")
		csb.set_border_width_all(1)
		csb.border_width_left = 3 if unlocked else 1
		csb.set_content_margin_all(10)
		csb.set_corner_radius_all(2)
		card.add_theme_stylebox_override("panel", csb)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 3)
		card.add_child(vb)

		var tl: Label = Label.new()
		tl.text = ("%s  %s" % ["[✓]" if unlocked else "[ ]", LocalizationManager.t(str(spec["title_key"]))])
		tl.add_theme_font_size_override("font_size", 15)
		tl.modulate = Color("#7cf09f") if unlocked else Color("#9aa6b8")
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(tl)

		var dl: Label = Label.new()
		dl.text = LocalizationManager.t(str(spec["desc_key"]))
		dl.add_theme_font_size_override("font_size", 13)
		dl.modulate = Color("#d8e0eb") if unlocked else Color("#6e7989")
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(dl)

		grid.add_child(card)
