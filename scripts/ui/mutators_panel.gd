class_name MutatorsPanel
extends PanelContainer

signal closed()

@onready var title_label: Label = $Margin/VBox/TitleRow/TitleLabel
@onready var close_btn: Button = $Margin/VBox/TitleRow/CloseBtn
@onready var bonus_label: Label = $Margin/VBox/BonusLabel
@onready var list_box: VBoxContainer = $Margin/VBox/Scroll/ListBox

var _checks: Dictionary = {}
var _embedded: bool = false


func _ready() -> void:
	var psb: StyleBoxFlat = StyleBoxFlat.new()
	GameManager.apply_mobile_touch_sizing(self)
	psb.bg_color = Color(0.028, 0.038, 0.056, 0.95)
	psb.border_color = Color("#d9655b")
	psb.set_border_width_all(1)
	psb.border_width_left = 3
	psb.set_content_margin_all(14)
	psb.set_corner_radius_all(3)
	add_theme_stylebox_override("panel", psb)

	close_btn.pressed.connect(func() -> void:
		visible = false
		closed.emit()
	)
	GameManager.mutators_changed.connect(refresh_view)
	NetworkManager.lobby_updated.connect(func(_p: Dictionary) -> void: refresh_view())
	LocalizationManager.language_changed.connect(func(_loc: String) -> void: refresh_view())
	_rebuild_rows()
	refresh_view()


func set_embedded(embedded: bool) -> void:
	_embedded = embedded
	if embedded:
		visible = true
	if close_btn != null:
		close_btn.visible = not embedded
	if embedded:
		custom_minimum_size = Vector2(0, 170)
		var sc: ScrollContainer = get_node_or_null("Margin/VBox/Scroll") as ScrollContainer
		if sc != null:
			sc.custom_minimum_size = Vector2(0, 120)


func open_panel() -> void:
	refresh_view()
	visible = true


func _rebuild_rows() -> void:
	_checks.clear()
	for ch: Node in list_box.get_children():
		list_box.remove_child(ch)
		ch.queue_free()

	for spec: Dictionary in MutatorAchievementData.get_all_mutators():
		var mid: String = str(spec["id"])
		var row: VBoxContainer = VBoxContainer.new()
		row.add_theme_constant_override("separation", 1)
		var cb: CheckButton = CheckButton.new()
		cb.add_theme_font_size_override("font_size", 15)
		cb.toggled.connect(func(on: bool) -> void:
			if NetworkManager.is_online() and not NetworkManager.is_authority():
				return
			GameManager.set_mutator_active(mid, on)
			if NetworkManager.is_online() and NetworkManager.is_authority():
				NetworkManager.set_lobby_mutators(GameManager.active_mutators)
		)
		row.add_child(cb)

		var dl: Label = Label.new()
		dl.add_theme_font_size_override("font_size", 12)
		dl.modulate = Color("#9fb0c4")
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(dl)

		list_box.add_child(row)
		_checks[mid] = {"cb": cb, "dl": dl, "spec": spec}


func refresh_view() -> void:
	title_label.text = LocalizationManager.t("mut_panel_title")
	close_btn.text = LocalizationManager.t("btn_close")
	var total_pct: int = GameManager.get_mutator_bonus_pct()
	bonus_label.text = LocalizationManager.t("mut_bonus_total", [total_pct])
	var can_edit: bool = (not NetworkManager.is_online()) or NetworkManager.is_authority()
	for mid_v: Variant in _checks.keys():
		var mid: String = str(mid_v)
		var item: Dictionary = _checks[mid_v] as Dictionary
		var cb: CheckButton = item["cb"] as CheckButton
		var dl: Label = item["dl"] as Label
		var spec: Dictionary = item["spec"] as Dictionary
		cb.set_pressed_no_signal(GameManager.has_mutator(mid))
		cb.disabled = not can_edit
		cb.text = "%s (+%d%%)" % [LocalizationManager.t(str(spec["name_key"])), int(spec["bonus_pct"])]
		dl.text = LocalizationManager.t(str(spec["desc_key"]))
