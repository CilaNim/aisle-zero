class_name MobileCoopLobby
extends PanelContainer

signal closed()

var _nick_edit: LineEdit
var _join_code_edit: LineEdit
var _room_code_lbl: Label
var _code_banner: HBoxContainer
var _status_lbl: Label
var _slot_list: VBoxContainer
var _active_box: VBoxContainer
var _tabs: TabContainer
var _ready_btn: Button
var _start_btn: Button
var _join_ip_edit: LineEdit
var _join_port_edit: LineEdit
var _host_port_edit: LineEdit
var _local_ready: bool = false


func _ready() -> void:
	add_to_group("coop_lobby_ui")
	_build_ui()
	NetworkManager.lobby_updated.connect(func(_p: Dictionary) -> void: _refresh_view())
	NetworkManager.room_code_ready.connect(func(code: String) -> void:
		_room_code_lbl.text = code
		_code_banner.visible = code != ""
		_set_status(LocalizationManager.t("coop_status_code_ready", [code]), Color("#5fd987"))
	)
	NetworkManager.relay_status_changed.connect(func(st: String) -> void:
		if st == "WAKING_SERVER":
			_set_status(LocalizationManager.t("relay_status_waking"), Color("#f5c256"))
		elif st == "CONNECTING":
			_set_status(LocalizationManager.t("relay_status_connecting"), Color("#f5c256"))
	)
	NetworkManager.connection_succeeded.connect(func() -> void:
		_set_status(LocalizationManager.t("coop_status_connected"), Color("#5fd987"))
		_refresh_view()
	)
	NetworkManager.connection_failed.connect(func(key: String) -> void:
		_local_ready = false
		_set_status(LocalizationManager.t(key), Color("#ff6e66"))
		_refresh_view()
	)
	NetworkManager.server_disconnected.connect(func() -> void:
		_local_ready = false
		_set_status(LocalizationManager.t("net_err_disconnected"), Color("#ff6e66"))
		_refresh_view()
	)
	LocalizationManager.language_changed.connect(func(_l: String) -> void: refresh_texts())
	refresh_texts()
	_refresh_view()


func _style(bg: Color, br: Color, lw: int = 2) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = br
	sb.set_border_width_all(1)
	sb.border_width_left = lw
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(10)
	return sb


func _mk_btn(txt: String, accent: bool = false, h: float = 80.0) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0.0, h)
	b.add_theme_font_size_override("font_size", 21)
	b.add_theme_stylebox_override("normal", _style(Color(0.09, 0.22, 0.28, 0.96) if accent else Color(0.06, 0.09, 0.13, 0.94), Color("#24b8d6") if accent else Color("#3f5569"), 4 if accent else 2))
	return b


func _build_ui() -> void:
	add_theme_stylebox_override("panel", _style(Color(0.025, 0.038, 0.056, 0.96), Color("#24b8d6"), 4))
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	add_child(vb)

	var top: HBoxContainer = HBoxContainer.new()
	vb.add_child(top)
	var title: Label = Label.new()
	title.text = LocalizationManager.t("coop_title")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 24)
	title.modulate = Color("#24b8d6")
	top.add_child(title)
	var close_b: Button = _mk_btn(LocalizationManager.t("btn_close"), false, 64.0)
	close_b.custom_minimum_size = Vector2(108.0, 64.0)
	close_b.pressed.connect(_on_close_pressed)
	top.add_child(close_b)

	var nick_row: HBoxContainer = HBoxContainer.new()
	nick_row.add_theme_constant_override("separation", 8)
	vb.add_child(nick_row)
	var nl: Label = Label.new()
	nl.text = LocalizationManager.t("coop_nick_label")
	nl.add_theme_font_size_override("font_size", 18)
	nick_row.add_child(nl)
	_nick_edit = LineEdit.new()
	_nick_edit.text = GameManager.player_nickname
	_nick_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nick_edit.custom_minimum_size.y = 64.0
	_nick_edit.add_theme_font_size_override("font_size", 20)
	_nick_edit.text_submitted.connect(func(t: String) -> void: GameManager.set_player_nickname(t))
	nick_row.add_child(_nick_edit)

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_tabs)

	# Online Code Tab
	var on_tab: VBoxContainer = VBoxContainer.new()
	on_tab.name = "OnlineTab"
	on_tab.add_theme_constant_override("separation", 10)
	_tabs.add_child(on_tab)

	var create_b: Button = _mk_btn(LocalizationManager.t("coop_create_code_btn"), true, 84.0)
	create_b.pressed.connect(func() -> void:
		GameManager.set_player_nickname(_nick_edit.text)
		var err: Error = NetworkManager.host_relay_lobby(GameManager.player_nickname, GameManager.relay_server_url)
		if err == OK:
			NetworkManager.set_lobby_config(GameManager.shift_level, int(GameManager.current_difficulty))
	)
	on_tab.add_child(create_b)

	var code_row: HBoxContainer = HBoxContainer.new()
	code_row.add_theme_constant_override("separation", 8)
	on_tab.add_child(code_row)
	_join_code_edit = LineEdit.new()
	_join_code_edit.placeholder_text = "A7K9"
	_join_code_edit.max_length = 6
	_join_code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_join_code_edit.custom_minimum_size.y = 78.0
	_join_code_edit.add_theme_font_size_override("font_size", 32)
	_join_code_edit.text_changed.connect(func(nt: String) -> void:
		var up: String = nt.to_upper()
		if up != nt:
			_join_code_edit.text = up
	)
	code_row.add_child(_join_code_edit)

	var paste_b: Button = _mk_btn(LocalizationManager.t("mob_paste_code"), false, 78.0)
	paste_b.custom_minimum_size = Vector2(138.0, 78.0)
	paste_b.pressed.connect(func() -> void:
		var clip: String = DisplayServer.clipboard_get().strip_edges().to_upper().left(6)
		if clip != "":
			_join_code_edit.text = clip
	)
	code_row.add_child(paste_b)

	var join_b: Button = _mk_btn(LocalizationManager.t("coop_join_code_btn"), true, 84.0)
	join_b.pressed.connect(func() -> void:
		GameManager.set_player_nickname(_nick_edit.text)
		var c: String = _join_code_edit.text.strip_edges().to_upper()
		if c != "":
			NetworkManager.join_relay_lobby(c, GameManager.player_nickname, GameManager.relay_server_url)
	)
	on_tab.add_child(join_b)

	# LAN Tab
	var lan_tab: VBoxContainer = VBoxContainer.new()
	lan_tab.name = "LanTab"
	lan_tab.add_theme_constant_override("separation", 10)
	_tabs.add_child(lan_tab)
	_host_port_edit = LineEdit.new()
	_host_port_edit.text = str(NetworkManager.DEFAULT_PORT)
	_host_port_edit.custom_minimum_size.y = 64.0
	lan_tab.add_child(_host_port_edit)
	var host_lan_b: Button = _mk_btn(LocalizationManager.t("coop_open_btn"), true, 78.0)
	host_lan_b.pressed.connect(func() -> void:
		GameManager.set_player_nickname(_nick_edit.text)
		var port: int = clampi(int(_host_port_edit.text), 1024, 65535)
		var err: Error = NetworkManager.host_game(port, GameManager.player_nickname)
		if err == OK:
			NetworkManager.set_lobby_config(GameManager.shift_level, int(GameManager.current_difficulty))
	)
	lan_tab.add_child(host_lan_b)
	var ip_row: HBoxContainer = HBoxContainer.new()
	lan_tab.add_child(ip_row)
	_join_ip_edit = LineEdit.new()
	_join_ip_edit.text = "192.168.1.10"
	_join_ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_join_ip_edit.custom_minimum_size.y = 64.0
	ip_row.add_child(_join_ip_edit)
	_join_port_edit = LineEdit.new()
	_join_port_edit.text = str(NetworkManager.DEFAULT_PORT)
	_join_port_edit.custom_minimum_size = Vector2(120.0, 64.0)
	ip_row.add_child(_join_port_edit)
	var join_lan_b: Button = _mk_btn(LocalizationManager.t("coop_join_btn"), false, 78.0)
	join_lan_b.pressed.connect(func() -> void:
		GameManager.set_player_nickname(_nick_edit.text)
		var addr: String = _join_ip_edit.text.strip_edges()
		var port: int = clampi(int(_join_port_edit.text), 1024, 65535)
		NetworkManager.join_game(addr, port, GameManager.player_nickname)
	)
	lan_tab.add_child(join_lan_b)

	# Active Lobby section
	_active_box = VBoxContainer.new()
	_active_box.visible = false
	_active_box.add_theme_constant_override("separation", 8)
	vb.add_child(_active_box)

	_code_banner = HBoxContainer.new()
	_code_banner.visible = false
	_code_banner.add_theme_constant_override("separation", 10)
	_active_box.add_child(_code_banner)
	_room_code_lbl = Label.new()
	_room_code_lbl.add_theme_font_size_override("font_size", 42)
	_room_code_lbl.modulate = Color("#5fd987")
	_room_code_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code_banner.add_child(_room_code_lbl)
	var copy_b: Button = _mk_btn(LocalizationManager.t("coop_copy_btn"), false, 68.0)
	copy_b.custom_minimum_size = Vector2(140.0, 68.0)
	copy_b.pressed.connect(func() -> void:
		if NetworkManager.room_code != "":
			DisplayServer.clipboard_set(NetworkManager.room_code)
			_set_status(LocalizationManager.t("coop_code_copied", [NetworkManager.room_code]), Color("#5fd987"))
	)
	_code_banner.add_child(copy_b)

	_slot_list = VBoxContainer.new()
	_slot_list.add_theme_constant_override("separation", 6)
	_active_box.add_child(_slot_list)

	var act_row: HBoxContainer = HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 8)
	_active_box.add_child(act_row)
	_ready_btn = _mk_btn(LocalizationManager.t("coop_ready_on"), false, 78.0)
	_ready_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ready_btn.pressed.connect(func() -> void:
		_local_ready = not _local_ready
		NetworkManager.set_local_ready(_local_ready)
		_ready_btn.text = LocalizationManager.t("coop_ready_off" if _local_ready else "coop_ready_on")
	)
	act_row.add_child(_ready_btn)
	_start_btn = _mk_btn(LocalizationManager.t("coop_start_btn"), true, 78.0)
	_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_btn.pressed.connect(func() -> void:
		if NetworkManager.is_authority():
			NetworkManager.start_coop_shift(GameManager.shift_level, int(GameManager.current_difficulty))
	)
	act_row.add_child(_start_btn)
	var leave_b: Button = _mk_btn(LocalizationManager.t("coop_leave_btn"), false, 78.0)
	leave_b.pressed.connect(func() -> void:
		NetworkManager.disconnect_session()
		_refresh_view()
	)
	act_row.add_child(leave_b)

	_status_lbl = Label.new()
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_font_size_override("font_size", 18)
	vb.add_child(_status_lbl)


func open_lobby() -> void:
	visible = true
	_refresh_view()


func _refresh_view() -> void:
	var online: bool = NetworkManager.is_online()
	_tabs.visible = not online
	_active_box.visible = online
	if not online:
		return
	_code_banner.visible = NetworkManager.room_code != ""
	_room_code_lbl.text = NetworkManager.room_code
	_start_btn.visible = NetworkManager.is_authority()
	for ch: Node in _slot_list.get_children():
		ch.queue_free()
	for pid_v: Variant in NetworkManager.players.keys():
		var e: Dictionary = NetworkManager.players[pid_v] as Dictionary
		var lbl: Label = Label.new()
		lbl.add_theme_font_size_override("font_size", 19)
		lbl.text = "[%s] %s — %s" % [str(e.get("platform", "PC")), str(e.get("name", "P")), "READY" if bool(e.get("ready", false)) else "..."]
		_slot_list.add_child(lbl)


func refresh_texts() -> void:
	if _tabs != null:
		_tabs.set_tab_title(0, LocalizationManager.t("coop_tab_code"))
		_tabs.set_tab_title(1, LocalizationManager.t("coop_tab_lan"))


func _set_status(msg: String, col: Color) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg
		_status_lbl.modulate = col


func _on_close_pressed() -> void:
	visible = false
	closed.emit()
