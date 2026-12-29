class_name SaveBackupManager
extends RefCounted

const SAVE_PATH: String = "user://save_data.json"
const SAVE_TMP_PATH: String = "user://save_data.json.tmp"
const SAVE_BAK_PATH: String = "user://save_data.json.bak"
const BACKUP_DIR: String = "user://backups"
const LEGACY_CFG_PATH: String = "user://settings.cfg"
const SAVE_SCHEMA_VERSION: int = 2
const SAVE_CODE_PREFIX: String = "AZSAVE1."
const CHECKSUM_SALT: String = "AISLE_ZERO_VECTRA_SAVE_V2"
const MAX_AUTO_BACKUPS: int = 5

const KNOWN_KEYS: Array[String] = [
	"first_shift_completed",
	"best_shift_completed",
	"max_unlocked_shift",
	"campaign_completed",
	"true_ending_unlocked",
	"lore_collected_ids",
	"credits",
	"purchased_upgrades",
	"unlocked_achievements",
	"player_nickname",
	"active_protocol_id",
	"difficulty_preset",
	"extra",
]


static func compute_checksum(payload_json: String) -> String:
	var hc: HashingContext = HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update((payload_json + CHECKSUM_SALT).to_utf8_buffer())
	var digest: PackedByteArray = hc.finish()
	return digest.hex_encode()


static func _dedupe_strings(val: Variant) -> Array[String]:
	var out: Array[String] = []
	if val is Array:
		for item: Variant in (val as Array):
			var s: String = str(item).strip_edges()
			if s != "" and not (s in out):
				out.append(s)
	return out


static func _sanitize_tag(tag: String) -> String:
	var out: String = ""
	for i: int in range(tag.length()):
		var ch: String = tag.substr(i, 1)
		var code: int = ch.unicode_at(0)
		var is_alnum: bool = (code >= 48 and code <= 57) or (code >= 65 and code <= 90) or (code >= 97 and code <= 122)
		if is_alnum or ch == "_" or ch == "-":
			out += ch
		else:
			out += "_"
	return out if out != "" else "snapshot"


static func normalize_and_migrate_payload(raw: Dictionary, _from_schema: int) -> Dictionary:
	var best_shift: int = maxi(0, int(raw.get("best_shift_completed", 0)))
	var min_unlocked: int = maxi(1, mini(best_shift + 1, 11))
	var max_unlocked: int = clampi(int(raw.get("max_unlocked_shift", min_unlocked)), 1, 11)
	if max_unlocked < min_unlocked:
		max_unlocked = min_unlocked

	var extra_dict: Dictionary = {}
	if raw.has("extra") and raw["extra"] is Dictionary:
		extra_dict = (raw["extra"] as Dictionary).duplicate(true)
	for k: Variant in raw.keys():
		var ks: String = str(k)
		if not (ks in KNOWN_KEYS):
			extra_dict[ks] = raw[k]

	var nick: String = str(raw.get("player_nickname", "")).strip_edges().left(16)
	var proto: String = str(raw.get("active_protocol_id", "proto_ghost")).strip_edges()
	if proto == "":
		proto = "proto_ghost"

	return {
		"first_shift_completed": bool(raw.get("first_shift_completed", best_shift >= 1)),
		"best_shift_completed": best_shift,
		"max_unlocked_shift": max_unlocked,
		"campaign_completed": bool(raw.get("campaign_completed", best_shift >= 10)) or (best_shift >= 10),
		"true_ending_unlocked": bool(raw.get("true_ending_unlocked", false)),
		"lore_collected_ids": _dedupe_strings(raw.get("lore_collected_ids", [])),
		"credits": maxi(0, int(raw.get("credits", 0))),
		"purchased_upgrades": _dedupe_strings(raw.get("purchased_upgrades", [])),
		"unlocked_achievements": _dedupe_strings(raw.get("unlocked_achievements", [])),
		"player_nickname": nick,
		"active_protocol_id": proto,
		"difficulty_preset": clampi(int(raw.get("difficulty_preset", 1)), 0, 3),
		"extra": extra_dict,
	}


static func _canonicalize_value(val: Variant) -> Variant:
	if val is float:
		var fv: float = float(val)
		if is_finite(fv) and absf(fv) < 9007199254740992.0 and fv == floorf(fv):
			return int(fv)
		return fv
	elif val is Dictionary:
		var out: Dictionary = {}
		for k: Variant in (val as Dictionary).keys():
			out[str(k)] = _canonicalize_value((val as Dictionary)[k])
		return out
	elif val is Array:
		var arr: Array = []
		for item: Variant in (val as Array):
			arr.append(_canonicalize_value(item))
		return arr
	return val


static func _canonical_json(d: Dictionary) -> String:
	return JSON.stringify(_canonicalize_value(d), "", true)


static func save_progress(payload: Dictionary, app_version: String, target_path: String = SAVE_PATH) -> bool:
	var clean: Dictionary = normalize_and_migrate_payload(payload, SAVE_SCHEMA_VERSION)
	var canon: String = _canonical_json(clean)
	var envelope: Dictionary = {
		"schema_version": SAVE_SCHEMA_VERSION,
		"app_version": app_version,
		"saved_at_unix": int(Time.get_unix_time_from_system()),
		"checksum": compute_checksum(canon),
		"payload": clean,
	}
	var env_text: String = JSON.stringify(envelope, "\t", true)

	var tmp_path: String = target_path + ".tmp"
	var bak_path: String = target_path + ".bak"
	var abs_target: String = ProjectSettings.globalize_path(target_path)
	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var abs_bak: String = ProjectSettings.globalize_path(bak_path)
	var parent_dir: String = abs_target.get_base_dir()
	if not DirAccess.dir_exists_absolute(parent_dir):
		DirAccess.make_dir_recursive_absolute(parent_dir)

	var f_tmp: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if f_tmp == null:
		return false
	f_tmp.store_string(env_text)
	f_tmp.flush()
	f_tmp.close()

	# Verify tmp file round-trips cleanly with matching checksum before touching live save
	var verify: Dictionary = _try_read_envelope(tmp_path)
	if not bool(verify.get("ok", false)):
		DirAccess.remove_absolute(abs_tmp)
		return false

	# Rotate previous live save into .bak
	if FileAccess.file_exists(target_path):
		var prev_check: Dictionary = _try_read_envelope(target_path)
		if bool(prev_check.get("ok", false)):
			var err_bak: Error = DirAccess.copy_absolute(abs_target, abs_bak)
			if err_bak != OK:
				var src_bytes: PackedByteArray = FileAccess.get_file_as_bytes(target_path)
				if not src_bytes.is_empty():
					var fb: FileAccess = FileAccess.open(bak_path, FileAccess.WRITE)
					if fb != null:
						fb.store_buffer(src_bytes)
						fb.flush()
						fb.close()

	# Atomic replace .tmp -> target
	if FileAccess.file_exists(target_path):
		DirAccess.remove_absolute(abs_target)
	var r_err: Error = DirAccess.rename_absolute(abs_tmp, abs_target)
	if r_err != OK:
		var c_err: Error = DirAccess.copy_absolute(abs_tmp, abs_target)
		DirAccess.remove_absolute(abs_tmp)
		return c_err == OK
	return true


static func _try_read_envelope(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false}
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"ok": false}
	var txt: String = f.get_as_text()
	f.close()
	if txt.strip_edges() == "":
		return {"ok": false}

	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return {"ok": false}
	var env: Dictionary = parsed as Dictionary
	if not env.has("payload") or not (env["payload"] is Dictionary):
		return {"ok": false}

	var raw_payload: Dictionary = env["payload"] as Dictionary
	var expected_sum: String = str(env.get("checksum", "")).strip_edges().to_lower()
	if expected_sum != "":
		var actual_sum: String = compute_checksum(_canonical_json(raw_payload)).to_lower()
		if actual_sum != expected_sum:
			return {"ok": false, "error": "checksum_mismatch"}

	return {
		"ok": true,
		"schema_version": int(env.get("schema_version", 1)),
		"app_version": str(env.get("app_version", "")),
		"saved_at_unix": int(env.get("saved_at_unix", 0)),
		"payload": raw_payload,
	}


static func _try_read_legacy_cfg(legacy_cfg_path: String) -> Dictionary:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(legacy_cfg_path) != OK:
		return {"ok": false}
	var has_any_progress: bool = (
		cfg.has_section("progress")
		or cfg.has_section("progression")
		or cfg.has_section("achievements")
	)
	if not has_any_progress:
		return {"ok": false}
	var best_shift: int = maxi(0, int(cfg.get_value("progress", "best_shift_completed", 0)))
	var raw: Dictionary = {
		"first_shift_completed": bool(cfg.get_value("progress", "first_shift_completed", false)),
		"best_shift_completed": best_shift,
		"max_unlocked_shift": int(cfg.get_value("progress", "max_unlocked_shift", maxi(1, mini(best_shift + 1, 11)))),
		"campaign_completed": bool(cfg.get_value("progress", "campaign_completed", best_shift >= 10)),
		"true_ending_unlocked": bool(cfg.get_value("progress", "true_ending_unlocked", false)),
		"lore_collected_ids": cfg.get_value("progress", "lore_collected", []),
		"credits": int(cfg.get_value("progression", "credits", 0)),
		"purchased_upgrades": cfg.get_value("progression", "purchased_upgrades", []),
		"unlocked_achievements": cfg.get_value("achievements", "unlocked", []),
		"player_nickname": str(cfg.get_value("network", "player_nickname", "")),
		"active_protocol_id": str(cfg.get_value("progression", "active_protocol_id", "proto_ghost")),
		"difficulty_preset": int(cfg.get_value("settings", "difficulty_preset", 1)),
	}
	return {
		"ok": true,
		"schema_version": 1,
		"app_version": str(cfg.get_value("meta", "app_version", "legacy")),
		"payload": raw,
	}


static func create_snapshot(payload: Dictionary, app_version: String, tag: String = "manual") -> String:
	var abs_dir: String = ProjectSettings.globalize_path(BACKUP_DIR)
	if not DirAccess.dir_exists_absolute(abs_dir):
		var mk_err: Error = DirAccess.make_dir_recursive_absolute(abs_dir)
		if mk_err != OK and not DirAccess.dir_exists_absolute(abs_dir):
			return ""
	var safe_tag: String = _sanitize_tag(tag)
	var ts: int = int(Time.get_unix_time_from_system())
	var snap_path: String = "%s/save_%s_%d.json" % [BACKUP_DIR, safe_tag, ts]
	var suffix: int = 1
	while FileAccess.file_exists(snap_path):
		snap_path = "%s/save_%s_%d_%d.json" % [BACKUP_DIR, safe_tag, ts, suffix]
		suffix += 1
	if not save_progress(payload, app_version, snap_path):
		return ""
	# Clean up .bak created by save_progress inside backup dir if any
	var snap_bak: String = ProjectSettings.globalize_path(snap_path + ".bak")
	if FileAccess.file_exists(snap_path + ".bak"):
		DirAccess.remove_absolute(snap_bak)
	_prune_snapshots()
	return snap_path


static func _prune_snapshots() -> void:
	var d: DirAccess = DirAccess.open(BACKUP_DIR)
	if d == null:
		return
	var files: Array[Dictionary] = []
	d.list_dir_begin()
	var fn: String = d.get_next()
	while fn != "":
		if not d.current_is_dir() and fn.ends_with(".json") and fn.begins_with("save_"):
			var full: String = BACKUP_DIR + "/" + fn
			files.append({"name": fn, "path": full, "mtime": FileAccess.get_modified_time(full)})
		fn = d.get_next()
	d.list_dir_end()
	if files.size() <= MAX_AUTO_BACKUPS:
		return
	files.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ma: int = int(a["mtime"])
		var mb: int = int(b["mtime"])
		if ma == mb:
			return str(a["name"]) < str(b["name"])
		return ma < mb
	)
	var remove_cnt: int = files.size() - MAX_AUTO_BACKUPS
	for i: int in range(remove_cnt):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(str(files[i]["path"])))


static func load_progress(current_app_version: String, primary_path: String = SAVE_PATH, legacy_cfg_path: String = LEGACY_CFG_PATH) -> Dictionary:
	var bak_path: String = primary_path + ".bak"
	var source: String = "none"
	var env: Dictionary = _try_read_envelope(primary_path)
	if bool(env.get("ok", false)):
		source = "primary"
	else:
		env = _try_read_envelope(bak_path)
		if bool(env.get("ok", false)):
			source = "backup"
		else:
			env = _try_read_legacy_cfg(legacy_cfg_path)
			if bool(env.get("ok", false)):
				source = "legacy_cfg"

	if source == "none":
		return {
			"found": false,
			"source": "none",
			"migrated": false,
			"upgraded_from": "",
			"schema_version": SAVE_SCHEMA_VERSION,
			"payload": {},
		}

	var loaded_schema: int = int(env.get("schema_version", 1))
	var loaded_app_ver: String = str(env.get("app_version", ""))
	var raw_payload: Dictionary = env.get("payload", {}) as Dictionary
	var migrated_payload: Dictionary = normalize_and_migrate_payload(raw_payload, loaded_schema)
	var did_migrate: bool = (source == "legacy_cfg") or (loaded_schema < SAVE_SCHEMA_VERSION)
	var upgraded_from: String = ""

	if loaded_app_ver != "" and current_app_version != "" and loaded_app_ver != current_app_version:
		upgraded_from = loaded_app_ver
		create_snapshot(migrated_payload, loaded_app_ver, "upgrade_from_" + loaded_app_ver.replace(".", "_"))

	return {
		"found": true,
		"source": source,
		"migrated": did_migrate,
		"upgraded_from": upgraded_from,
		"schema_version": SAVE_SCHEMA_VERSION,
		"payload": migrated_payload,
	}


static func export_save_code(payload: Dictionary, app_version: String) -> String:
	var clean: Dictionary = normalize_and_migrate_payload(payload, SAVE_SCHEMA_VERSION)
	var body: Dictionary = {
		"v": SAVE_SCHEMA_VERSION,
		"app": app_version,
		"p": clean,
	}
	var json_str: String = JSON.stringify(body, "", true)
	var b64: String = Marshalls.utf8_to_base64(json_str)
	b64 = b64.replace("+", "-").replace("/", "_").trim_suffix("==").trim_suffix("=")
	var sig: String = compute_checksum(b64).left(16)
	return SAVE_CODE_PREFIX + b64 + "." + sig


static func import_save_code(code: String) -> Dictionary:
	var trimmed: String = code.strip_edges().replace("\n", "").replace("\r", "").replace(" ", "")
	if not trimmed.begins_with(SAVE_CODE_PREFIX):
		return {"ok": false, "error": "prefix"}
	var rest: String = trimmed.substr(SAVE_CODE_PREFIX.length())
	var parts: PackedStringArray = rest.split(".")
	if parts.size() != 2:
		return {"ok": false, "error": "format"}
	var b64_url: String = parts[0]
	var sig: String = parts[1].to_lower()
	if b64_url == "" or sig.length() != 16:
		return {"ok": false, "error": "format"}
	var expected_sig: String = compute_checksum(b64_url).left(16).to_lower()
	if sig != expected_sig:
		return {"ok": false, "error": "checksum"}

	var b64_std: String = b64_url.replace("-", "+").replace("_", "/")
	var rem: int = b64_std.length() % 4
	if rem == 2:
		b64_std += "=="
	elif rem == 3:
		b64_std += "="
	elif rem == 1:
		return {"ok": false, "error": "base64"}

	var decoded: String = Marshalls.base64_to_utf8(b64_std)
	if decoded == "":
		return {"ok": false, "error": "decode"}
	var parsed: Variant = JSON.parse_string(decoded)
	if not (parsed is Dictionary):
		return {"ok": false, "error": "json"}
	var env: Dictionary = parsed as Dictionary
	if not env.has("p") or not (env["p"] is Dictionary):
		return {"ok": false, "error": "payload"}

	var schema_v: int = int(env.get("v", 1))
	var app_v: String = str(env.get("app", ""))
	var clean_payload: Dictionary = normalize_and_migrate_payload(env["p"] as Dictionary, schema_v)
	return {
		"ok": true,
		"schema_version": schema_v,
		"app_version": app_v,
		"payload": clean_payload,
	}
