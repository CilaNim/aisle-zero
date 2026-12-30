class_name PCCoopLobby
extends PanelContainer

signal closed()

var _nick_edit: LineEdit
var _join_code_edit: LineEdit
var _room_code_lbl: Label
var _code_banner: HBoxContainer
var _relay_url_edit: LineEdit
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


func _sb(bg: Color, br: Color, lw: int = 2) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = br
	s.set_border_width_all(1)
	s.border_width_left = lw
	s.set_corner_radius_all(2)
	s.set_content_margin_all(10)
	return s


func _btn(txt: String, accent: bool = false, h: float = 44.0) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0.0, h)
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_stylebox_override("normal", _sb(Color(0.09, 0.20, 0.26, 0.96) if accent else Color(0.06, 0.085, 0.12, 0.94), Color("#24b8d6") if accent else Color("#3f5569"), 3 if accent else 1))
	return b


func _build_ui() -> void:
	add_theme_stylebox_override("panel", _sb(Color(0.025, 0.038, 0.056, 0.96), Color("#24b8d6"), 3))
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	add_child(vb)

	var top: HBoxContainer = HBoxContainer.new()
	vb.add_child(top)
	var title: Label = Label.new()
	title.text = LocalizationManager.t("coop_title")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 22)
	title.modulate = Color("#24b8d6")
	top.add_child(title)
	var close_b: Button = _btn(LocalizationManager.t("btn_close"), false, 38.0)
	close_b.custom_minimum_size = Vector2(92.0, 38.0)
	close_b.pressed.connect(_on_close_pressed)
	top.add_child(close_b)

	var nrow: HBoxContainer = HBoxContainer.new()
	vb.add_child(nrow)
	var nl: Label = Label.new()
	nl.text = LocalizationManager.t("coop_nick_label")
	nl.custom_minimum_size = Vector2(140.0, 0.0)
	nrow.add_child(nl)
	_nick_edit = LineEdit.new()
	_nick_edit.text = GameManager.player_nickname
	_nick_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nick_edit.text_submitted.connect(func(t: String) -> void: GameManager.set_player_nickname(t))
	nrow.add_child(_nick_edit)

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_tabs)

	var on_tab: VBoxContainer = VBoxContainer.new()
	on_tab.name = "OnlineTab"
	on_tab.add_theme_constant_override("separation", 8)
	_tabs.add_child(on_tab)
	var cb: Button = _btn(LocalizationManager.t("coop_create_code_btn"), true, 48.0)
	cb.pressed.connect(func() -> void:
		GameManager.set_player_nickname(_nick_edit.text)
		var err: Error = NetworkManager.host_relay_lobby(GameManager.player_nickname, GameManager.relay_server_url)
		if err == OK:
			NetworkManager.set_lobby_config(GameManager.shift_level, int(GameManager.current_difficulty))
	)
	on_tab.add_child(cb)
	var jrow: HBoxContainer = HBoxContainer.new()
	jrow.add_theme_constant_override("separation", 8)
	on_tab.add_child(jrow)
	_join_code_edit = LineEdit.new()
	_join_code_edit.placeholder_text = "A7K9"
	_join_code_edit.max_length = 6
	_join_code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_join_code_edit.text_changed.connect(func(nt: String) -> void:
		var up: String = nt.to_upper()
		if up != nt: _join_code_edit.text = up
	)
	jrow.add_child(_join_code_edit)
	var jb: Button = _btn(LocalizationManager.t("coop_join_code_btn"), true, 44.0)
	jb.custom_minimum_size = Vector2(180.0, 44.0)
	jb.pressed.connect(func() -> void:
		GameManager.set_player_nickname(_nick_edit.text)
		var c: String = _join_code_edit.text.strip_edges().to_upper()
		if c != "":
			NetworkManager.join_relay_lobby(c, GameManager.player_nickname, GameManager.relay_server_url)
	)
	jrow.add_child(jb)
	var rrow: HBoxContainer = HBoxContainer.new()
	on_tab.add_child(rrow)
	_relay_url_edit = LineEdit.new()
	_relay_url_edit.text = GameManager.relay_server_url
	_relay_url_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rrow.add_child(_relay_url_edit)
	var rs_b: Button = _btn("SAVE", false, 38.0)
	rs_b.pressed.connect(func() -> void: GameManager.set_relay_server_url(_relay_url_edit.text))
	rrow.add_child(rs_b)

	var lan_tab: VBoxContainer = VBoxContainer.new()
	lan_tab.name = "LanTab"
	lan_tab.add_theme_constant_override("separation", 8)
	_tabs.add_child(lan_tab)
	_host_port_edit = LineEdit.new()
	_host_port_edit.text = str(NetworkManager.DEFAULT_PORT)
	lan_tab.add_child(_host_port_edit)
	var hl: Button = _btn(LocalizationManager.t("coop_open_btn"), true, 44.0)
	hl.pressed.connect(func() -> void:
		GameManager.set_player_nickname(_nick_edit.text)
		var port: int = clampi(int(_host_port_edit.text), 1024, 65535)
		var err: Error = NetworkManager.host_game(port, GameManager.player_nickname)
		if err == OK:
			NetworkManager.set_lobby_config(GameManager.shift_level, int(GameManager.current_difficulty))
	)
	lan_tab.add_child(hl)
	var ipr: HBoxContainer = HBoxContainer.new()
	lan_tab.add_child(ipr)
	_join_ip_edit = LineEdit.new()
	_join_ip_edit.text = "127.0.0.1"
	_join_ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ipr.add_child(_join_ip_edit)
	_join_port_edit = LineEdit.new()
	_join_port_edit.text = str(NetworkManager.DEFAULT_PORT)
	_join_port_edit.custom_minimum_size = Vector2(96.0, 0.0)
	ipr.add_child(_join_port_edit)
	var jl: Button = _btn(LocalizationManager.t("coop_join_btn"), false, 44.0)
	jl.pressed.connect(func() -> void:
		GameManager.set_player_nickname(_nick_edit.text)
		var addr: String = _join_ip_edit.text.strip_edges()
		var port: int = clampi(int(_join_port_edit.text), 1024, 65535)
		NetworkManager.join_game(addr, port, GameManager.player_nickname)
	)
	lan_tab.add_child(jl)

	_active_box = VBoxContainer.new()
	_active_box.visible = false
	_active_box.add_theme_constant_override("separation", 8)
	vb.add_child(_active_box)
	_code_banner = HBoxContainer.new()
	_code_banner.visible = false
	_active_box.add_child(_code_banner)
	_room_code_lbl = Label.new()
	_room_code_lbl.add_theme_font_size_override("font_size", 28)
	_room_code_lbl.modulate = Color("#5fd987")
	_room_code_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code_banner.add_child(_room_code_lbl)
	var copy_b: Button = _btn(LocalizationManager.t("coop_copy_btn"), false, 40.0)
	copy_b.pressed.connect(func() -> void:
		if NetworkManager.room_code != "":
			DisplayServer.clipboard_set(NetworkManager.room_code)
	)
	_code_banner.add_child(copy_b)
	_slot_list = VBoxContainer.new()
	_active_box.add_child(_slot_list)
	var arow: HBoxContainer = HBoxContainer.new()
	arow.add_theme_constant_override("separation", 8)
	_active_box.add_child(arow)
	_ready_btn = _btn(LocalizationManager.t("coop_ready_on"), false, 44.0)
	_ready_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ready_btn.pressed.connect(func() -> void:
		_local_ready = not _local_ready
		NetworkManager.set_local_ready(_local_ready)
		_ready_btn.text = LocalizationManager.t("coop_ready_off" if _local_ready else "coop_ready_on")
	)
	arow.add_child(_ready_btn)
	_start_btn = _btn(LocalizationManager.t("coop_start_btn"), true, 44.0)
	_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_btn.pressed.connect(func() -> void:
		if NetworkManager.is_authority():
			NetworkManager.start_coop_shift(GameManager.shift_level, int(GameManager.current_difficulty))
	)
	arow.add_child(_start_btn)
	var lvb: Button = _btn(LocalizationManager.t("coop_leave_btn"), false, 44.0)
	lvb.pressed.connect(func() -> void:
		NetworkManager.disconnect_session()
		_refresh_view()
	)
	arow.add_child(lvb)

	_status_lbl = Label.new()
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
