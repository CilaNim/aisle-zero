class_name LoreDatabase
extends RefCounted

const LORE_META: Array[Dictionary] = [
	{"id": "log_01", "code": "LOG-01", "zone": "SECURITY POST", "pos": Vector3(8.2, 0.92, 2.2), "rot_y": 0.0, "needs_stand": false, "unlock_shift": 1},
	{"id": "log_02", "code": "LOG-02", "zone": "SECTOR A", "pos": Vector3(16.2, 0.92, 6.9), "rot_y": 0.0, "needs_stand": true, "unlock_shift": 1},
	{"id": "log_03", "code": "LOG-03", "zone": "PACKING BAY", "pos": Vector3(41.2, 0.92, 12.6), "rot_y": -PI * 0.5, "needs_stand": true, "unlock_shift": 1},
	{"id": "log_04", "code": "LOG-04", "zone": "BREAKER ROOM", "pos": Vector3(3.0, 0.85, 38.0), "rot_y": PI * 0.5, "needs_stand": true, "unlock_shift": 1},
	{"id": "log_05", "code": "LOG-05", "zone": "COLD STORAGE", "pos": Vector3(24.9, 1.3, 39.0), "rot_y": PI * 0.5, "needs_stand": false, "unlock_shift": 1},
	{"id": "log_06", "code": "LOG-06", "zone": "AISLE 00", "pos": Vector3(23.25, 0.15, 11.0), "rot_y": 0.0, "needs_stand": false, "unlock_shift": 1},
	{"id": "log_07", "code": "LOG-07", "zone": "BREAKER ROOM", "pos": Vector3(11.8, 0.85, 42.5), "rot_y": -PI * 0.5, "needs_stand": true, "unlock_shift": 4},
	{"id": "log_08", "code": "LOG-08", "zone": "PACKING BAY", "pos": Vector3(44.2, 0.92, 6.0), "rot_y": -PI * 0.5, "needs_stand": true, "unlock_shift": 6},
	{"id": "log_09", "code": "LOG-09", "zone": "COLD STORAGE", "pos": Vector3(36.9, 1.3, 40.0), "rot_y": PI * 0.5, "needs_stand": false, "unlock_shift": 8},
	{"id": "log_10", "code": "LOG-10", "zone": "AISLE 00", "pos": Vector3(23.25, 0.15, 29.0), "rot_y": PI, "needs_stand": false, "unlock_shift": 9},
]


static func get_project_overview() -> String:
	return LocalizationManager.t("lore_overview")


static func get_all_entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for meta: Dictionary in LORE_META:
		result.append(_hydrate_entry(meta))
	return result


static func get_entry(log_id: String) -> Dictionary:
	for meta: Dictionary in LORE_META:
		if str(meta["id"]) == log_id:
			return _hydrate_entry(meta)
	return {}


static func _hydrate_entry(meta: Dictionary) -> Dictionary:
	var lid: String = str(meta["id"])
	var out: Dictionary = meta.duplicate()
	out["title"] = LocalizationManager.t("%s_title" % lid)
	out["author"] = LocalizationManager.t("%s_author" % lid)
	out["body"] = LocalizationManager.t("%s_body" % lid)
	return out


static func get_shift_briefing(shift_level: int) -> Dictionary:
	var s: int = maxi(1, shift_level)
	if s <= 10:
		return {
			"code": LocalizationManager.t("shift_brief_%d_code" % s),
			"headline": LocalizationManager.t("shift_brief_%d_head" % s),
			"text": LocalizationManager.t("shift_brief_%d_text" % s),
		}
	return {
		"code": LocalizationManager.t("shift_brief_endless_code", [s]),
		"headline": LocalizationManager.t("shift_brief_endless_head", [s]),
		"text": LocalizationManager.t("shift_brief_endless_text"),
	}


static func get_ending_report(victory: bool, shift_level: int, lore_count: int, defeat_reason: String = "captured") -> Dictionary:
	var s: int = maxi(1, shift_level)
	if not victory:
		if defeat_reason == "purge_timeout":
			return {
				"title": LocalizationManager.t("end_timeout_title"),
				"subtitle": LocalizationManager.t("end_timeout_sub"),
				"body": LocalizationManager.t("end_timeout_body", [s, lore_count]),
				"is_true_ending": false,
				"ending_kind": "timeout",
			}
		return {
			"title": LocalizationManager.t("end_defeat_title"),
			"subtitle": LocalizationManager.t("end_defeat_sub"),
			"body": LocalizationManager.t("end_defeat_body", [s, lore_count]),
			"is_true_ending": false,
			"ending_kind": "defeat",
		}
	if s >= 1 and s <= 9:
		return {
			"title": LocalizationManager.t("end_v%d_title" % s),
			"subtitle": LocalizationManager.t("end_v%d_sub" % s),
			"body": LocalizationManager.t("end_v%d_body" % s, [lore_count]),
			"is_true_ending": false,
			"ending_kind": "progress",
		}
	if s == 10:
		if lore_count >= 8:
			return {
				"title": LocalizationManager.t("end_v10_true_title"),
				"subtitle": LocalizationManager.t("end_v10_true_sub"),
				"body": LocalizationManager.t("end_v10_true_body", [lore_count]),
				"is_true_ending": true,
				"ending_kind": "true",
			}
		return {
			"title": LocalizationManager.t("end_v10_normal_title"),
			"subtitle": LocalizationManager.t("end_v10_normal_sub"),
			"body": LocalizationManager.t("end_v10_normal_body", [lore_count]),
			"is_true_ending": false,
			"ending_kind": "normal",
		}
	return {
		"title": LocalizationManager.t("end_endless_title", [s]),
		"subtitle": LocalizationManager.t("end_endless_sub"),
		"body": LocalizationManager.t("end_endless_body", [s, lore_count]),
		"is_true_ending": false,
		"ending_kind": "endless",
	}
