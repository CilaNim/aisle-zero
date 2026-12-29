class_name CoopLobbyUI
extends PanelContainer

signal closed()

@onready var title_label: Label = $Margin/VBox/TitleRow/TitleLabel
@onready var close_btn: Button = $Margin/VBox/TitleRow/CloseBtn
@onready var nick_label: Label = $Margin/VBox/NickRow/NickLabel
@onready var nick_edit: LineEdit = $Margin/VBox/NickRow/NickEdit
@onready var connect_tabs: TabContainer = $Margin/VBox/ConnectTabs

# Tab 0: Online Crossplay by Room Code
@onready var online_hint_label: Label = $Margin/VBox/ConnectTabs/OnlineTab/OnlineHintLabel
@onready var create_relay_btn: Button = $Margin/VBox/ConnectTabs/OnlineTab/CreateRelayBtn
@onready var join_code_edit: LineEdit = $Margin/VBox/ConnectTabs/OnlineTab/JoinCodeRow/JoinCodeEdit
@onready var join_relay_btn: Button = $Margin/VBox/ConnectTabs/OnlineTab/JoinCodeRow/JoinRelayBtn
@onready var relay_toggle_btn: Button = $Margin/VBox/ConnectTabs/OnlineTab/RelayToggleBtn
@onready var relay_url_row: HBoxContainer = $Margin/VBox/ConnectTabs/OnlineTab/RelayUrlRow
@onready var relay_url_edit: LineEdit = $Margin/VBox/ConnectTabs/OnlineTab/RelayUrlRow/RelayUrlEdit
@onready var relay_save_btn: Button = $Margin/VBox/ConnectTabs/OnlineTab/RelayUrlRow/RelaySaveBtn

# Tab 1: Local Wi-Fi / LAN (ENet)
@onready var host_shift_label: Label = $Margin/VBox/ConnectTabs/LanTab/ShiftRow/ShiftLabel
@onready var host_shift_opt: OptionButton = $Margin/VBox/ConnectTabs/LanTab/ShiftRow/ShiftOpt
@onready var host_diff_label: Label = $Margin/VBox/ConnectTabs/LanTab/DiffRow/DiffLabel
@onready var host_diff_opt: OptionButton = $Margin/VBox/ConnectTabs/LanTab/DiffRow/DiffOpt
@onready var host_port_label: Label = $Margin/VBox/ConnectTabs/LanTab/PortRow/PortLabel
@onready var host_port_edit: LineEdit = $Margin/VBox/ConnectTabs/LanTab/PortRow/PortEdit
@onready var host_hint_label: Label = $Margin/VBox/ConnectTabs/LanTab/HintLabel
@onready var host_open_btn: Button = $Margin/VBox/ConnectTabs/LanTab/OpenLobbyBtn
@onready var join_ip_label: Label = $Margin/VBox/ConnectTabs/LanTab/JoinIpRow/IpLabel
@onready var join_ip_edit: LineEdit = $Margin/VBox/ConnectTabs/LanTab/JoinIpRow/IpEdit
@onready var join_port_edit: LineEdit = $Margin/VBox/ConnectTabs/LanTab/JoinIpRow/JoinPortEdit
@onready var join_btn: Button = $Margin/VBox/ConnectTabs/LanTab/JoinLobbyBtn

@onready var active_box: VBoxContainer = $Margin/VBox/ActiveLobbyBox
@onready var code_banner: HBoxContainer = $Margin/VBox/ActiveLobbyBox/CodeBanner
@onready var code_caption: Label = $Margin/VBox/ActiveLobbyBox/CodeBanner/CodeCaption
@onready var room_code_label: Label = $Margin/VBox/ActiveLobbyBox/CodeBanner/RoomCodeLabel
@onready var copy_code_btn: Button = $Margin/VBox/ActiveLobbyBox/CodeBanner/CopyCodeBtn
@onready var status_label: Label = $Margin/VBox/StatusLabel
@onready var slot_list: VBoxContainer = $Margin/VBox/ActiveLobbyBox/SlotList
@onready var ready_btn: Button = $Margin/VBox/ActiveLobbyBox/ActionRow/ReadyBtn
@onready var start_coop_btn: Button = $Margin/VBox/ActiveLobbyBox/ActionRow/StartCoopBtn
@onready var leave_btn: Button = $Margin/VBox/ActiveLobbyBox/ActionRow/LeaveBtn

var _local_ready: bool = false
var _mutators_panel: MutatorsPanel = null


func _ready() -> void:
	add_to_group("coop_lobby_ui")
	visible = false
	_apply_styles()
	if GameManager.is_mobile_ui():
		create_relay_btn.custom_minimum_size.y = 84.0
		join_relay_btn.custom_minimum_size.y = 84.0
	GameManager.apply_mobile_touch_sizing(self)
	var mp_scene: PackedScene = load("res://scenes/ui/mutators_panel.tscn") as PackedScene
	if mp_scene != null and active_box != null:
		_mutators_panel = mp_scene.instantiate() as MutatorsPanel
		active_box.add_child(_mutators_panel)
		active_box.move_child(_mutators_panel, mini(2, active_box.get_child_count() - 1))
		_mutators_panel.set_embedded(true)

	nick_edit.text = GameManager.player_nickname
	nick_edit.text_submitted.connect(func(txt: String) -> void: GameManager.set_player_nickname(txt))
	relay_url_edit.text = GameManager.relay_server_url
	join_code_edit.text_changed.connect(_on_join_code_changed)
	relay_toggle_btn.pressed.connect(func() -> void: relay_url_row.visible = not relay_url_row.visible)
	relay_save_btn.pressed.connect(func() -> void:
		GameManager.set_relay_server_url(relay_url_edit.text)
		relay_url_edit.text = GameManager.relay_server_url
		_set_status(LocalizationManager.t("coop_relay_saved"), Color("#5fd987"))
	)
	copy_code_btn.pressed.connect(_on_copy_code_pressed)
	create_relay_btn.pressed.connect(_on_create_relay_pressed)
	join_relay_btn.pressed.connect(_on_join_relay_pressed)
	close_btn.pressed.connect(_on_close_pressed)
	host_open_btn.pressed.connect(_on_host_pressed)
	join_btn.pressed.connect(_on_join_pressed)
	ready_btn.pressed.connect(_on_ready_toggled)
	start_coop_btn.pressed.connect(_on_start_coop_pressed)
	leave_btn.pressed.connect(_on_leave_pressed)
	host_shift_opt.item_selected.connect(_on_host_config_changed)
	host_diff_opt.item_selected.connect(_on_host_config_changed)

	NetworkManager.lobby_updated.connect(_on_lobby_updated)
	NetworkManager.room_code_ready.connect(_on_room_code_ready)
	NetworkManager.relay_status_changed.connect(_on_relay_status_changed)
	NetworkManager.connection_succeeded.connect(func() -> void: _set_status(LocalizationManager.t("coop_status_connected"), Color("#5fd987")))
	NetworkManager.connection_failed.connect(func(key: String) -> void:
		_local_ready = false
		_sync_ready_button_text()
		_set_status(LocalizationManager.t(key), Color("#ff6e66"))
		_refresh_view()
	)
	NetworkManager.server_disconnected.connect(func() -> void:
		_local_ready = false
		_sync_ready_button_text()
		_set_status(LocalizationManager.t("net_err_disconnected"), Color("#ff6e66"))
		_refresh_view()
	)
	LocalizationManager.language_changed.connect(func(_loc: String) -> void: refresh_texts())
	refresh_texts()


func _on_join_code_changed(new_text: String) -> void:
	var up: String = new_text.to_upper()
	if up != new_text:
		var caret: int = join_code_edit.caret_column
		join_code_edit.text = up
		join_code_edit.caret_column = mini(caret, up.length())


func _on_copy_code_pressed() -> void:
	if NetworkManager.room_code != "":
		DisplayServer.clipboard_set(NetworkManager.room_code)
		_set_status(LocalizationManager.t("coop_code_copied", [NetworkManager.room_code]), Color("#5fd987"))


func _on_room_code_ready(code: String) -> void:
	room_code_label.text = code
	code_banner.visible = (code != "")
	_set_status(LocalizationManager.t("coop_status_code_ready", [code]), Color("#5fd987"))


func _on_relay_status_changed(status_code: String) -> void:
	if status_code == "WAKING_SERVER":
		_set_status(LocalizationManager.t("relay_status_waking"), Color("#f5c256"))
	elif status_code == "CONNECTING":
		_set_status(LocalizationManager.t("relay_status_connecting"), Color("#f5c256"))


func _make_btn_style(bg: Color, border: Color, pad: int = 8) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_content_margin_all(pad)
	sb.set_corner_radius_all(2)
	return sb


func _apply_styles() -> void:
	var psb: StyleBoxFlat = _make_btn_style(Color(0.025, 0.038, 0.056, 0.96), Color("#24b8d6"), 16)
	psb.border_width_left = 3
	add_theme_stylebox_override("panel", psb)

	var bn: StyleBoxFlat = _make_btn_style(Color(0.07, 0.10, 0.14, 0.95), Color("#3f5569"), 10)
	var bh: StyleBoxFlat = _make_btn_style(Color(0.11, 0.18, 0.24, 0.98), Color("#24b8d6"), 10)
	for b: Button in [close_btn, relay_toggle_btn, relay_save_btn, copy_code_btn]:
		b.add_theme_stylebox_override("normal", bn)
		b.add_theme_stylebox_override("hover", bh)
	close_btn.custom_minimum_size.y = maxf(close_btn.custom_minimum_size.y, 44.0)
	if create_relay_btn is HorrorMenuButton:
		(create_relay_btn as HorrorMenuButton).configure_horror("01", LocalizationManager.t("coop_create_code_btn"), "HOST", true, false, 1.0)
	if join_relay_btn is HorrorMenuButton:
		(join_relay_btn as HorrorMenuButton).configure_horror("02", LocalizationManager.t("coop_join_code_btn"), "CODE", true, false, 2.0)
	if host_open_btn is HorrorMenuButton:
		(host_open_btn as HorrorMenuButton).configure_horror("LN", LocalizationManager.t("coop_open_btn"), "LAN", true, false, 1.5)
	if join_btn is HorrorMenuButton:
		(join_btn as HorrorMenuButton).configure_horror("IP", LocalizationManager.t("coop_join_btn"), "LAN", true, false, 2.5)
	if ready_btn is HorrorMenuButton:
		(ready_btn as HorrorMenuButton).configure_horror("RD", LocalizationManager.t("coop_ready_on"), "", false, false, 3.5)
	if start_coop_btn is HorrorMenuButton:
		(start_coop_btn as HorrorMenuButton).configure_horror("GO", LocalizationManager.t("coop_start_btn"), "HOST", true, false, 4.5)
	if leave_btn is HorrorMenuButton:
		(leave_btn as HorrorMenuButton).configure_horror("EX", LocalizationManager.t("coop_leave_btn"), "", false, true, 5.5)


func open_lobby() -> void:
	nick_edit.text = GameManager.player_nickname
	relay_url_edit.text = GameManager.relay_server_url
	refresh_texts()
	visible = true
	_refresh_view()


func refresh_texts() -> void:
	title_label.text = LocalizationManager.t("coop_title")
	close_btn.text = LocalizationManager.t("btn_close")
	nick_label.text = LocalizationManager.t("coop_nick_label")
	connect_tabs.set_tab_title(0, LocalizationManager.t("coop_tab_code"))
	connect_tabs.set_tab_title(1, LocalizationManager.t("coop_tab_lan"))
	online_hint_label.text = LocalizationManager.t("coop_online_hint")
	relay_toggle_btn.text = LocalizationManager.t("coop_relay_server_btn")
	code_caption.text = LocalizationManager.t("coop_code_label")
	copy_code_btn.text = LocalizationManager.t("coop_copy_btn")

	var cr_txt: String = LocalizationManager.t("coop_create_code_btn")
	if create_relay_btn is HorrorMenuButton:
		(create_relay_btn as HorrorMenuButton).set_horror_texts(cr_txt, "HOST")
	else:
		create_relay_btn.text = cr_txt
	var jr_txt: String = LocalizationManager.t("coop_join_code_btn")
	if join_relay_btn is HorrorMenuButton:
		(join_relay_btn as HorrorMenuButton).set_horror_texts(jr_txt, "CODE")
	else:
		join_relay_btn.text = jr_txt

	host_shift_label.text = LocalizationManager.t("coop_shift_label")
	host_diff_label.text = LocalizationManager.t("coop_diff_label")
	host_port_label.text = LocalizationManager.t("coop_port_label")
	host_hint_label.text = LocalizationManager.t("coop_host_hint")
	var op_txt: String = LocalizationManager.t("coop_open_btn")
	if host_open_btn is HorrorMenuButton:
		(host_open_btn as HorrorMenuButton).set_horror_texts(op_txt, "LAN")
	else:
		host_open_btn.text = op_txt
	join_ip_label.text = LocalizationManager.t("coop_ip_label")
	var jn_txt: String = LocalizationManager.t("coop_join_btn")
	if join_btn is HorrorMenuButton:
		(join_btn as HorrorMenuButton).set_horror_texts(jn_txt, "LAN")
	else:
		join_btn.text = jn_txt
	var rd_txt: String = LocalizationManager.t("coop_ready_off" if _local_ready else "coop_ready_on")
	if ready_btn is HorrorMenuButton:
		(ready_btn as HorrorMenuButton).set_horror_texts(rd_txt, "OK" if _local_ready else "")
	else:
		ready_btn.text = rd_txt
	var sc_txt: String = LocalizationManager.t("coop_start_btn")
	if start_coop_btn is HorrorMenuButton:
		(start_coop_btn as HorrorMenuButton).set_horror_texts(sc_txt, "HOST")
	else:
		start_coop_btn.text = sc_txt
	var lv_txt: String = LocalizationManager.t("coop_leave_btn")
	if leave_btn is HorrorMenuButton:
		(leave_btn as HorrorMenuButton).set_horror_texts(lv_txt, "")
	else:
		leave_btn.text = lv_txt

	var prev_s: int = host_shift_opt.selected
	host_shift_opt.clear()
	var max_s: int = clampi(GameManager.max_unlocked_shift, 1, 11)
	for s: int in range(1, max_s + 1):
		var sname: String = LocalizationManager.t("shift_name_%d" % s) if s <= 10 else LocalizationManager.t("shift_name_endless")
		host_shift_opt.add_item("%02d — %s" % [s, sname], s)
	host_shift_opt.select(clampi(prev_s if prev_s >= 0 else 0, 0, max_s - 1))

	var prev_d: int = host_diff_opt.selected
	host_diff_opt.clear()
	host_diff_opt.add_item(LocalizationManager.t("diff_easy"), 0)
	host_diff_opt.add_item(LocalizationManager.t("diff_standard"), 1)
	host_diff_opt.add_item(LocalizationManager.t("diff_hard"), 2)
	host_diff_opt.add_item(LocalizationManager.t("diff_nightmare"), 3)
	host_diff_opt.select(clampi(prev_d if prev_d >= 0 else int(GameManager.current_difficulty), 0, 3))
	_refresh_view()


func _set_status(text: String, col: Color) -> void:
	if status_label != null:
		status_label.text = text
		status_label.modulate = col


func _on_create_relay_pressed() -> void:
	GameManager.set_player_nickname(nick_edit.text)
	if relay_url_edit.text.strip_edges() != "":
		GameManager.set_relay_server_url(relay_url_edit.text)
	_set_status(LocalizationManager.t("relay_status_connecting"), Color("#f5c256"))
	var err: Error = NetworkManager.host_relay_lobby(GameManager.player_nickname, GameManager.relay_server_url)
	if err == OK:
		var s_lvl: int = maxi(1, host_shift_opt.get_selected_id())
		var diff: int = clampi(host_diff_opt.get_selected_id(), 0, 3)
		NetworkManager.set_lobby_config(s_lvl, diff)
	_refresh_view()


func _on_join_relay_pressed() -> void:
	GameManager.set_player_nickname(nick_edit.text)
	if relay_url_edit.text.strip_edges() != "":
		GameManager.set_relay_server_url(relay_url_edit.text)
	var code: String = join_code_edit.text.strip_edges().to_upper()
	_set_status(LocalizationManager.t("relay_status_connecting"), Color("#f5c256"))
	NetworkManager.join_relay_lobby(code, GameManager.player_nickname, GameManager.relay_server_url)
	_refresh_view()


func _on_host_pressed() -> void:
	GameManager.set_player_nickname(nick_edit.text)
	var port: int = clampi(int(host_port_edit.text), 1024, 65535)
	if port <= 1024:
		port = NetworkManager.DEFAULT_PORT
	var err: Error = NetworkManager.host_game(port, GameManager.player_nickname)
	if err == OK:
		var s_lvl: int = maxi(1, host_shift_opt.get_selected_id())
		var diff: int = clampi(host_diff_opt.get_selected_id(), 0, 3)
		NetworkManager.set_lobby_config(s_lvl, diff)
		_set_status(LocalizationManager.t("coop_status_hosting", [port]), Color("#5fd987"))
	_refresh_view()


func _on_join_pressed() -> void:
	GameManager.set_player_nickname(nick_edit.text)
	var addr: String = join_ip_edit.text.strip_edges()
	if addr == "":
		addr = "127.0.0.1"
	var port: int = clampi(int(join_port_edit.text), 1024, 65535)
	if port <= 1024:
		port = NetworkManager.DEFAULT_PORT
	_set_status(LocalizationManager.t("coop_status_connecting", [addr, port]), Color("#f5c256"))
	NetworkManager.join_game(addr, port, GameManager.player_nickname)
	_refresh_view()


func _on_host_config_changed(_idx: int) -> void:
	if NetworkManager.is_online() and NetworkManager.is_authority():
		var s_lvl: int = maxi(1, host_shift_opt.get_selected_id())
		var diff: int = clampi(host_diff_opt.get_selected_id(), 0, 3)
		NetworkManager.set_lobby_config(s_lvl, diff)


func _sync_ready_button_text() -> void:
	if ready_btn == null:
		return
	var rd_txt: String = LocalizationManager.t("coop_ready_off" if _local_ready else "coop_ready_on")
	if ready_btn is HorrorMenuButton:
		(ready_btn as HorrorMenuButton).set_horror_texts(rd_txt, "OK" if _local_ready else "")
	else:
		ready_btn.text = rd_txt


func _on_ready_toggled() -> void:
	_local_ready = not _local_ready
	NetworkManager.set_local_ready(_local_ready)
	_sync_ready_button_text()


func _on_start_coop_pressed() -> void:
	if NetworkManager.is_authority():
		var s_lvl: int = maxi(1, host_shift_opt.get_selected_id())
		var diff: int = clampi(host_diff_opt.get_selected_id(), 0, 3)
		NetworkManager.start_coop_shift(s_lvl, diff)


func _on_leave_pressed() -> void:
	_local_ready = false
	NetworkManager.disconnect_session()
	code_banner.visible = false
	_set_status("", Color("#d0d7e2"))
	_refresh_view()


func _on_close_pressed() -> void:
	visible = false
	closed.emit()


func _on_lobby_updated(_players: Dictionary) -> void:
	_refresh_view()


func _format_platform_badge(plat: String) -> String:
	match plat.to_lower():
		"android": return LocalizationManager.t("coop_plat_android")
		"ios": return LocalizationManager.t("coop_plat_ios")
		_: return LocalizationManager.t("coop_plat_pc")


func _refresh_view() -> void:
	var online: bool = NetworkManager.is_online()
	connect_tabs.visible = not online
	active_box.visible = online
	if not online:
		_local_ready = false
		_sync_ready_button_text()
		code_banner.visible = false
		return

	code_banner.visible = (NetworkManager.transport_mode == "relay")
	room_code_label.text = NetworkManager.room_code if NetworkManager.room_code != "" else "...."

	var is_host: bool = NetworkManager.is_authority()
	ready_btn.visible = not is_host
	start_coop_btn.visible = is_host

	for ch: Node in slot_list.get_children():
		ch.queue_free()

	for pid_v: Variant in NetworkManager.players.keys():
		var pid: int = int(pid_v)
		var entry: Dictionary = NetworkManager.players[pid_v] as Dictionary
		var slot_idx: int = int(entry.get("slot", 0))
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)

		var swatch: ColorRect = ColorRect.new()
		swatch.custom_minimum_size = Vector2(14, 22)
		swatch.color = NetworkManager.get_slot_color(slot_idx)
		row.add_child(swatch)

		var name_lbl: Label = Label.new()
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var host_tag: String = (" [%s]" % LocalizationManager.t("coop_tag_host")) if pid == 1 else ""
		var plat_tag: String = _format_platform_badge(str(entry.get("platform", "pc")))
		name_lbl.text = "%s [%s]%s" % [str(entry.get("name", "P%d" % pid)), plat_tag, host_tag]
		name_lbl.add_theme_font_size_override("font_size", 16)
		row.add_child(name_lbl)

		var st_lbl: Label = Label.new()
		var rdy: bool = bool(entry.get("ready", false))
		st_lbl.text = LocalizationManager.t("coop_slot_ready" if rdy else "coop_slot_wait")
		st_lbl.modulate = Color("#5fd987") if rdy else Color("#d99b26")
		st_lbl.add_theme_font_size_override("font_size", 15)
		row.add_child(st_lbl)
		slot_list.add_child(row)
