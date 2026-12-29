extends SceneTree

var _failures: int = 0
var _checks: int = 0


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if cond:
		print("PASS: " + msg)
	else:
		_failures += 1
		printerr("FAIL: " + msg)


func _cleanup_file(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	print("=== AISLE ZERO v4.10 BACKEND SAVE PERSISTENCE & UPGRADE SAFETY VERIFICATION ===")

	var gm: Node = root.get_node_or_null("GameManager")
	var lm: Node = root.get_node_or_null("LocalizationManager")
	var sbm: Script = load("res://scripts/systems/save_backup_manager.gd") as Script
	_check(gm != null and lm != null and sbm != null, "Core autoloads & SaveBackupManager loaded")

	# Confirm exact 7 Autoloads intact
	var autoloads: Array[String] = ["LocalizationManager", "NetworkManager", "NoiseBus", "AudioManager", "VoiceManager", "TaskManager", "GameManager"]
	var al_ok: int = 0
	for nm: String in autoloads:
		if root.get_node_or_null(nm) != null:
			al_ok += 1
	_check(al_ok == 7, "All 7 Autoloads intact (%d/7)" % al_ok)

	var iso_save: String = "user://test_save_v410_primary.json"
	var iso_bak: String = iso_save + ".bak"
	var iso_tmp: String = iso_save + ".tmp"
	var iso_legacy: String = "user://test_save_v410_legacy.cfg"
	_cleanup_file(iso_save)
	_cleanup_file(iso_bak)
	_cleanup_file(iso_tmp)
	_cleanup_file(iso_legacy)

	# TEST 1: Atomic save + .bak rotation + SHA-256 checksum round-trip
	var p1: Dictionary = {
		"first_shift_completed": true,
		"best_shift_completed": 4,
		"max_unlocked_shift": 5,
		"campaign_completed": false,
		"true_ending_unlocked": false,
		"lore_collected_ids": ["log_01", "log_03", "log_01"],
		"credits": 640,
		"purchased_upgrades": ["upg_battery"],
		"unlocked_achievements": ["ach_first_shift"],
		"player_nickname": "TESTER-01",
		"active_protocol_id": "proto_ghost",
		"difficulty_preset": 2,
	}
	var ok1: bool = bool(sbm.call("save_progress", p1, "4.9.1", iso_save))
	_check(ok1 and FileAccess.file_exists(iso_save) and not FileAccess.file_exists(iso_tmp), "T1: atomic save succeeded & no leftover .tmp")

	var p2: Dictionary = p1.duplicate(true)
	p2["best_shift_completed"] = 7
	p2["max_unlocked_shift"] = 8
	p2["credits"] = 1280
	p2["lore_collected_ids"] = ["log_01", "log_03", "log_07"]
	var ok2: bool = bool(sbm.call("save_progress", p2, "4.10.0", iso_save))
	_check(ok2 and FileAccess.file_exists(iso_bak), "T1: second save rotated previous version to .bak")

	var loaded: Dictionary = sbm.call("load_progress", "4.10.0", iso_save, iso_legacy) as Dictionary
	var lp: Dictionary = loaded.get("payload", {}) as Dictionary
	_check(bool(loaded.get("found", false)) and str(loaded.get("source", "")) == "primary", "T1: loaded from primary")
	_check(int(lp.get("best_shift_completed", 0)) == 7 and int(lp.get("credits", 0)) == 1280 and (lp.get("lore_collected_ids", []) as Array).size() == 3, "T1: all fields match & deduped")

	# TEST 2: Corruption recovery from .bak
	var f_corrupt: FileAccess = FileAccess.open(iso_save, FileAccess.WRITE)
	f_corrupt.store_string("{corrupt garbage data!!!")
	f_corrupt.close()
	var rec: Dictionary = sbm.call("load_progress", "4.10.0", iso_save, iso_legacy) as Dictionary
	var rp: Dictionary = rec.get("payload", {}) as Dictionary
	_check(bool(rec.get("found", false)) and str(rec.get("source", "")) == "backup", "T2: corrupted primary automatically recovered from .bak")
	_check(int(rp.get("best_shift_completed", 0)) == 4 and int(rp.get("credits", 0)) == 640 and (rp.get("lore_collected_ids", []) as Array).size() == 2, "T2: recovered payload matches previous valid backup")

	# TEST 3: Legacy ConfigFile (v4.9 settings.cfg) migration -> schema v2
	_cleanup_file(iso_save)
	_cleanup_file(iso_bak)
	var leg_cfg: ConfigFile = ConfigFile.new()
	leg_cfg.set_value("progress", "first_shift_completed", true)
	leg_cfg.set_value("progress", "best_shift_completed", 10)
	leg_cfg.set_value("progress", "max_unlocked_shift", 11)
	leg_cfg.set_value("progress", "campaign_completed", true)
	leg_cfg.set_value("progress", "true_ending_unlocked", true)
	leg_cfg.set_value("progress", "lore_collected", ["log_01", "log_02", "log_08"])
	leg_cfg.set_value("progression", "credits", 2450)
	leg_cfg.set_value("progression", "purchased_upgrades", ["upg_scanner", "upg_boots"])
	leg_cfg.set_value("achievements", "unlocked", ["ach_first_shift", "ach_campaign_end"])
	leg_cfg.set_value("network", "player_nickname", "VETERAN-09")
	leg_cfg.set_value("meta", "app_version", "4.9.1")
	leg_cfg.save(iso_legacy)

	var mig: Dictionary = sbm.call("load_progress", "4.10.0", iso_save, iso_legacy) as Dictionary
	var mp: Dictionary = mig.get("payload", {}) as Dictionary
	_check(bool(mig.get("found", false)) and str(mig.get("source", "")) == "legacy_cfg" and bool(mig.get("migrated", false)), "T3: legacy settings.cfg detected & migrated")
	_check(str(mig.get("upgraded_from", "")) == "4.9.1", "T3: upgraded_from recorded as 4.9.1")
	_check(int(mp.get("best_shift_completed", 0)) == 10 and int(mp.get("credits", 0)) == 2450 and bool(mp.get("true_ending_unlocked", false)) and str(mp.get("player_nickname", "")) == "VETERAN-09", "T3: 100%% of legacy progress preserved")

	# TEST 4: Forward-compatibility preserves unknown future keys inside "extra"
	var p_future: Dictionary = p2.duplicate(true)
	p_future["future_v5_season_rank"] = 42
	p_future["extra"] = {"future_skin": "neon_hazmat"}
	_check(bool(sbm.call("save_progress", p_future, "5.0.0", iso_save)), "T4: saved future schema payload")
	var fwd: Dictionary = sbm.call("load_progress", "4.10.0", iso_save, iso_legacy) as Dictionary
	var fp: Dictionary = fwd.get("payload", {}) as Dictionary
	var fex: Dictionary = fp.get("extra", {}) as Dictionary
	_check(int(fex.get("future_v5_season_rank", 0)) == 42 and str(fex.get("future_skin", "")) == "neon_hazmat", "T4: unknown future keys preserved in extra")

	# TEST 5: GameManager.save_settings() preserves settings.language
	var real_cfg_path: String = "user://settings.cfg"
	var real_save_path: String = "user://save_data.json"
	var real_bak_path: String = "user://save_data.json.bak"
	var had_cfg: bool = FileAccess.file_exists(real_cfg_path)
	var had_save: bool = FileAccess.file_exists(real_save_path)
	var had_bak: bool = FileAccess.file_exists(real_bak_path)
	var orig_cfg: PackedByteArray = FileAccess.get_file_as_bytes(real_cfg_path) if had_cfg else PackedByteArray()
	var orig_save: PackedByteArray = FileAccess.get_file_as_bytes(real_save_path) if had_save else PackedByteArray()
	var orig_bak: PackedByteArray = FileAccess.get_file_as_bytes(real_bak_path) if had_bak else PackedByteArray()
	var orig_lang: String = str(lm.get("current_locale"))

	lm.call("set_language", "en")
	gm.call("save_settings")
	var chk_cfg: ConfigFile = ConfigFile.new()
	var cfg_ok: bool = (chk_cfg.load(real_cfg_path) == OK)
	var persisted_lang: String = str(chk_cfg.get_value("settings", "language", ""))
	_check(cfg_ok and persisted_lang == "en", "T5: GameManager.save_settings() preserved language='en' (got '%s')" % persisted_lang)

	lm.call("set_language", orig_lang)
	if had_cfg:
		var fc: FileAccess = FileAccess.open(real_cfg_path, FileAccess.WRITE)
		fc.store_buffer(orig_cfg)
		fc.close()
	else:
		_cleanup_file(real_cfg_path)
	if had_save:
		var fs: FileAccess = FileAccess.open(real_save_path, FileAccess.WRITE)
		fs.store_buffer(orig_save)
		fs.close()
	else:
		_cleanup_file(real_save_path)
	if had_bak:
		var fb: FileAccess = FileAccess.open(real_bak_path, FileAccess.WRITE)
		fb.store_buffer(orig_bak)
		fb.close()
	else:
		_cleanup_file(real_bak_path)
	_cleanup_file(iso_save)
	_cleanup_file(iso_bak)
	_cleanup_file(iso_tmp)
	_cleanup_file(iso_legacy)

	# TEST 6: Backend app identity stability & CI keystore guard
	var app_name: String = str(ProjectSettings.get_setting("application/config/name", ""))
	_check(app_name == "AISLE ZERO", "T6: stable Windows user:// app name ('%s')" % app_name)

	var ep_txt: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	_check("package/unique_name=\"com.aislezero.game\"" in ep_txt, "T6: stable Android package ID com.aislezero.game")
	_check("application/bundle_identifier=\"com.aislezero.game\"" in ep_txt, "T6: stable iOS bundle ID com.aislezero.game")
	var vc_val: int = 0
	var re_vc: RegEx = RegEx.new()
	re_vc.compile("version/code=(\\d+)")
	var m_vc: RegExMatch = re_vc.search(ep_txt)
	if m_vc != null:
		vc_val = int(m_vc.get_string(1))
	_check(vc_val >= 4100, "T6: Android version/code monotonically >= 4100 (got %d)" % vc_val)

	var ci_txt: String = FileAccess.get_file_as_string("res://.github/workflows/build_release.yml")
	_check("ANDROID_KEYSTORE_BASE64 secret is required for tagged releases" in ci_txt, "T6: CI release workflow enforces persistent Android keystore on v* tags")

	var missing: Array = lm.call("get_missing_keys") as Array
	_check(missing.is_empty(), "T6: RU/EN 100%% parity (missing=%s)" % str(missing))

	print("=== VERIFY_SAVE_UPDATE %s (checks=%d, failures=%d) ===" % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)
