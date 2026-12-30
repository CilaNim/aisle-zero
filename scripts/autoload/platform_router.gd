extends Node

signal platform_changed(is_mobile: bool)

enum TargetPlatform { AUTO = -1, PC = 0, MOBILE = 1 }

const MOBILE_UI_PATHS: Dictionary = {
	"main_menu": "res://scenes/ui/mobile/mobile_main_menu.tscn",
	"coop_lobby": "res://scenes/ui/mobile/mobile_coop_lobby.tscn",
	"hud": "res://scenes/ui/mobile/mobile_hud.tscn",
	"mobile_controls": "res://scenes/ui/mobile/mobile_controls.tscn",
	"fuse_minigame": "res://scenes/ui/mobile/mobile_fuse_ui.tscn",
	"scan_math_minigame": "res://scenes/ui/mobile/mobile_scan_math_ui.tscn",
	"beacon_wire_cut": "res://scenes/ui/mobile/mobile_wire_cut_ui.tscn",
	"pause_menu": "res://scenes/ui/mobile/mobile_pause_menu.tscn",
	"end_screen": "res://scenes/ui/mobile/mobile_end_screen.tscn",
	"manual_book": "res://scenes/ui/mobile/mobile_book_ui.tscn",
	"tutorial_banner": "res://scenes/ui/mobile/mobile_tutorial_banner.tscn",
	"touch_size_customizer": "res://scenes/ui/touch_size_customizer_ui.tscn",
}

const PC_UI_PATHS: Dictionary = {
	"main_menu": "res://scenes/ui/pc/pc_main_menu.tscn",
	"coop_lobby": "res://scenes/ui/pc/pc_coop_lobby.tscn",
	"hud": "res://scenes/ui/pc/pc_hud.tscn",
	"fuse_minigame": "res://scenes/ui/pc/pc_fuse_ui.tscn",
	"scan_math_minigame": "res://scenes/ui/pc/pc_scan_math_ui.tscn",
	"beacon_wire_cut": "res://scenes/ui/pc/pc_wire_cut_ui.tscn",
	"pause_menu": "res://scenes/ui/pc/pc_pause_menu.tscn",
	"end_screen": "res://scenes/ui/pc/pc_end_screen.tscn",
	"manual_book": "res://scenes/ui/pc/pc_book_ui.tscn",
	"tutorial_banner": "res://scenes/ui/pc/pc_tutorial_banner.tscn",
}

const FALLBACK_UI_PATHS: Dictionary = {
	"main_menu": "res://scenes/main_menu.tscn",
	"coop_lobby": "res://scenes/ui/coop_lobby_ui.tscn",
	"hud": "res://scenes/ui/hud.tscn",
	"mobile_controls": "res://scenes/ui/mobile_controls_ui.tscn",
	"fuse_minigame": "res://scenes/ui/fuse_minigame_ui.tscn",
	"scan_math_minigame": "res://scenes/ui/scan_math_minigame_ui.tscn",
	"beacon_wire_cut": "res://scenes/ui/beacon_wire_cut_ui.tscn",
	"pause_menu": "res://scenes/ui/pause_menu.tscn",
	"end_screen": "res://scenes/ui/end_screen.tscn",
	"manual_book": "res://scenes/ui/manual_book_ui.tscn",
	"touch_size_customizer": "res://scenes/ui/touch_size_customizer_ui.tscn",
}

const _PC_HINTS_EN: Dictionary = {
	"act": "[E]",
	"drop": "[Q]",
	"throw": "[G]",
	"flash": "[F]",
	"uv": "[T]",
	"pulse": "[V]",
	"crank": "[R]",
	"crouch": "[C]",
	"sprint": "[SHIFT]",
	"breath": "[SPACE]",
	"peek": "[Z/X]",
	"peek_l": "[Z]",
	"peek_r": "[X]",
	"ptt": "[B]",
	"move": "[WASD]",
	"look": "Mouse",
	"tasks": "[TAB]",
	"book": "[TAB / Book]",
	"pause": "[ESC]",
	"turn_page": "[A/D]",
	"jump_page": "[1..8]",
}

const _PC_HINTS_RU: Dictionary = {
	"act": "[E]",
	"drop": "[Q]",
	"throw": "[G]",
	"flash": "[F]",
	"uv": "[T]",
	"pulse": "[V]",
	"crank": "[R]",
	"crouch": "[C]",
	"sprint": "[SHIFT]",
	"breath": "[SPACE]",
	"peek": "[Z/X]",
	"peek_l": "[Z]",
	"peek_r": "[X]",
	"ptt": "[B]",
	"move": "[WASD]",
	"look": "Мышь",
	"tasks": "[TAB]",
	"book": "[TAB / Книга]",
	"pause": "[ESC]",
	"turn_page": "[A/D]",
	"jump_page": "[1..8]",
}

const _MOB_HINTS_EN: Dictionary = {
	"act": "USE button",
	"drop": "DROP button",
	"throw": "THROW button",
	"flash": "LIGHT button",
	"uv": "UV button",
	"pulse": "PULSE button",
	"crank": "CRANK button",
	"crouch": "CROUCH button",
	"sprint": "RUN toggle",
	"breath": "HOLD BREATH",
	"peek": "PEEK buttons",
	"peek_l": "PEEK L",
	"peek_r": "PEEK R",
	"ptt": "MIC button",
	"move": "Joystick",
	"look": "Right-side drag",
	"tasks": "TASKS button",
	"book": "BOOK button",
	"pause": "PAUSE icon",
	"turn_page": "Swipe or < / >",
	"jump_page": "Section tabs",
}

const _MOB_HINTS_RU: Dictionary = {
	"act": "кнопка ДЕЙСТ.",
	"drop": "кнопка СБРОС",
	"throw": "кнопка БРОСОК",
	"flash": "кнопка СВЕТ",
	"uv": "кнопка УФ",
	"pulse": "кнопка ИМП.",
	"crank": "кнопка ЗАРЯД",
	"crouch": "кнопка ПРИСЕД",
	"sprint": "кнопка БЕГ",
	"breath": "кнопка ДЫХ.",
	"peek": "кнопки ВЫГЛЯД.",
	"peek_l": "ВЛЕВО",
	"peek_r": "ВПРАВО",
	"ptt": "кнопка МИКРО",
	"move": "Джойстик",
	"look": "Свайп справа",
	"tasks": "кнопка ЗАДАЧИ",
	"book": "кнопка КНИГА",
	"pause": "иконка ПАУЗА",
	"turn_page": "Свайп или < / >",
	"jump_page": "Вкладки разделов",
}

const _SAN_EN: Array[Array] = [
	["[Z/X]", "PEEK"],
	["[A/D]", "Swipe"],
	["[1..8]", "Tabs"],
	["[WASD]", "Joystick"],
	["[SHIFT]", "RUN"],
	["[CTRL]", "CROUCH"],
	["[SPACE]", "HOLD BREATH"],
	["[TAB]", "TASKS"],
	["[ESC]", "PAUSE"],
	["[LMB]", "TAP"],
	["[RMB]", "HOLD"],
	["[E]", "USE"],
	["[F]", "LIGHT"],
	["[T]", "UV"],
	["[V]", "PULSE"],
	["[R]", "CRANK"],
	["[Q]", "DROP"],
	["[G]", "THROW"],
	["[C]", "CROUCH"],
	["[Z]", "PEEK L"],
	["[X]", "PEEK R"],
	["[B]", "MIC"],
	["WASD", "Joystick"],
	["ПКМ", "HOLD"],
	["ЛКМ", "TAP"],
	["ESC", "PAUSE"],
	["TAB", "TASKS"],
]

const _SAN_RU: Array[Array] = [
	["[Z/X]", "ВЫГЛЯД."],
	["[A/D]", "Свайп"],
	["[1..8]", "Вкладки"],
	["[WASD]", "Джойстик"],
	["[SHIFT]", "БЕГ"],
	["[CTRL]", "ПРИСЕД"],
	["[SPACE]", "ДЫХ."],
	["[TAB]", "ЗАДАЧИ"],
	["[ESC]", "ПАУЗА"],
	["[LMB]", "ТАП"],
	["[RMB]", "УДЕРЖ."],
	["[ЛКМ]", "ТАП"],
	["[ПКМ]", "УДЕРЖ."],
	["[E]", "ДЕЙСТ."],
	["[F]", "СВЕТ"],
	["[T]", "УФ"],
	["[V]", "ИМП."],
	["[R]", "ЗАРЯД"],
	["[Q]", "СБРОС"],
	["[G]", "БРОСОК"],
	["[C]", "ПРИСЕД"],
	["[Z]", "ВЛЕВО"],
	["[X]", "ВПРАВО"],
	["[B]", "МИКРО"],
	["WASD", "Джойстик"],
	["ESC", "ПАУЗА"],
	["TAB", "ЗАДАЧИ"],
]

var platform_override: TargetPlatform = TargetPlatform.AUTO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if ("--platform=mobile" in OS.get_cmdline_args()) or ("--platform=mobile" in OS.get_cmdline_user_args()):
		platform_override = TargetPlatform.MOBILE
	elif ("--platform=pc" in OS.get_cmdline_args()) or ("--platform=pc" in OS.get_cmdline_user_args()):
		platform_override = TargetPlatform.PC


func is_mobile_os() -> bool:
	return OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")


func is_mobile() -> bool:
	if platform_override == TargetPlatform.MOBILE:
		return true
	if platform_override == TargetPlatform.PC:
		return false
	var gm: Node = get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method("is_mobile_ui"):
		return bool(gm.call("is_mobile_ui"))
	return is_mobile_os()


func is_pc() -> bool:
	return not is_mobile()


func get_platform_tag() -> String:
	return "MOBILE" if is_mobile() else "PC"


func set_platform_override(target: TargetPlatform, sync_game_manager: bool = true) -> void:
	var prev_mob: bool = is_mobile()
	platform_override = target
	if sync_game_manager:
		var gm: Node = get_node_or_null("/root/GameManager")
		if gm != null and not is_mobile_os():
			if target == TargetPlatform.MOBILE:
				gm.set("mobile_preview_mode", true)
			elif target == TargetPlatform.PC:
				gm.set("mobile_preview_mode", false)
	var now_mob: bool = is_mobile()
	if prev_mob != now_mob:
		platform_changed.emit(now_mob)


func get_ui_scene_path(key: String, force_mob: int = -1) -> String:
	var use_mob: bool = is_mobile() if force_mob < 0 else (force_mob == 1)
	var table: Dictionary = MOBILE_UI_PATHS if use_mob else PC_UI_PATHS
	if table.has(key):
		var primary: String = str(table[key])
		if ResourceLoader.exists(primary):
			return primary
	if FALLBACK_UI_PATHS.has(key):
		var fb: String = str(FALLBACK_UI_PATHS[key])
		if ResourceLoader.exists(fb):
			return fb
	return ""


func get_expected_ui_scene_path(key: String, force_mob: int = -1) -> String:
	var use_mob: bool = is_mobile() if force_mob < 0 else (force_mob == 1)
	var table: Dictionary = MOBILE_UI_PATHS if use_mob else PC_UI_PATHS
	return str(table.get(key, ""))


func get_preload_scene_paths() -> Array[String]:
	var paths: Array[String] = []
	var ui_keys: Array[String] = [
		"main_menu", "hud", "tutorial_banner", "fuse_minigame",
		"scan_math_minigame", "beacon_wire_cut", "manual_book",
		"pause_menu", "end_screen",
	]
	if is_mobile():
		ui_keys.append("mobile_controls")
		ui_keys.append("touch_size_customizer")
	for k: String in ui_keys:
		var p: String = get_ui_scene_path(k)
		if p != "" and not (p in paths):
			paths.append(p)
	paths.append("res://scenes/game.tscn")
	paths.append("res://scenes/cutscene/engine_intro_cutscene.tscn")
	return paths


func load_ui_scene(key: String, force_mob: int = -1) -> PackedScene:
	var path: String = get_ui_scene_path(key, force_mob)
	if path == "":
		return null
	var vault: Node = get_node_or_null("/root/GlobalAssetVault")
	if vault != null:
		var cached: Dictionary = vault.get("cached_scenes") as Dictionary
		if cached.has(path):
			return cached[path] as PackedScene
	var ps: PackedScene = load(path) as PackedScene
	if vault != null and ps != null:
		(vault.get("cached_scenes") as Dictionary)[path] = ps
	return ps


func instantiate_ui(key: String, parent: Node = null, node_name: String = "", force_mob: int = -1) -> Node:
	var ps: PackedScene = load_ui_scene(key, force_mob)
	if ps == null:
		return null
	var inst: Node = ps.instantiate()
	if node_name != "":
		inst.name = node_name
	if parent != null:
		parent.add_child(inst)
	return inst


func get_action_hint(action_id: String, force_mob: int = -1) -> String:
	var use_mob: bool = is_mobile() if force_mob < 0 else (force_mob == 1)
	var key_low: String = action_id.strip_edges().to_lower()
	var loc_key: String = ("hint_mob_" if use_mob else "hint_pc_") + key_low
	var lm: Node = get_node_or_null("/root/LocalizationManager")
	var is_en: bool = false
	if lm != null:
		is_en = (str(lm.get("current_locale")) == "en")
		if lm.has_method("t"):
			var tr_val: String = str(lm.call("t", loc_key))
			if tr_val != loc_key and tr_val != "":
				return tr_val
	if use_mob:
		var m_tbl: Dictionary = _MOB_HINTS_EN if is_en else _MOB_HINTS_RU
		return str(m_tbl.get(key_low, action_id))
	var p_tbl: Dictionary = _PC_HINTS_EN if is_en else _PC_HINTS_RU
	return str(p_tbl.get(key_low, action_id))


func sanitize_mobile_text(raw: String) -> String:
	if raw == "":
		return ""
	var lm: Node = get_node_or_null("/root/LocalizationManager")
	var is_en: bool = lm != null and (str(lm.get("current_locale")) == "en")
	var out: String = raw
	var rules: Array[Array] = _SAN_EN if is_en else _SAN_RU
	for pair: Array in rules:
		var tok: String = str(pair[0])
		var rep: String = str(pair[1])
		if out.find(tok) != -1:
			out = out.replace(tok, rep)
	# Also handle lowercase / mixed-case common bracket keys
	for low_tok: String in ["[e]", "[f]", "[t]", "[v]", "[r]", "[q]", "[g]", "[c]", "[z]", "[x]", "[b]", "[wasd]", "[shift]", "[ctrl]", "[space]", "[tab]", "[esc]"]:
		if out.find(low_tok) != -1:
			out = out.replace(low_tok, "")
	return out
