extends SceneTree

var _frame: int = 0
var _phase: String = "checks"
var _failures: int = 0
var _game_node: Node = null
var _wait: int = 0

const S01_TASKS: Dictionary = {
	"box_a14": "Crate_A14",
	"box_b07": "Crate_B07",
	"fuse_1": "FuseBox_1",
	"fuse_2": "FuseBox_2",
	"vent_1": "CoolingValve_1",
	"vent_2": "CoolingValve_2",
}

func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		print("OK   | ", label, (" :: " + detail if detail != "" else ""))
	else:
		_failures += 1
		printerr("FAIL | ", label, (" :: " + detail if detail != "" else ""))

func _count_budget(node: Node) -> Dictionary:
	var out: Dictionary = {"mi": 0, "mmi": 0, "occ": 0, "omni_sh": 0, "spot_sh": 0, "lights": 0}
	if node is MeshInstance3D:
		out["mi"] = int(out["mi"]) + 1
	elif node is MultiMeshInstance3D:
		out["mmi"] = int(out["mmi"]) + 1
	elif node is OccluderInstance3D:
		out["occ"] = int(out["occ"]) + 1
	elif node is Light3D:
		out["lights"] = int(out["lights"]) + 1
		if node is OmniLight3D and (node as OmniLight3D).shadow_enabled:
			out["omni_sh"] = int(out["omni_sh"]) + 1
		elif node is SpotLight3D and (node as SpotLight3D).shadow_enabled:
			out["spot_sh"] = int(out["spot_sh"]) + 1
	for ch: Node in node.get_children():
		var sub: Dictionary = _count_budget(ch)
		for k: Variant in out.keys():
			out[k] = int(out[k]) + int(sub[k])
	return out

func _count_wav_files() -> Dictionary:
	var d: DirAccess = DirAccess.open("res://assets/audio")
	var cnt: int = 0
	var small: int = 0
	var has_open: bool = false
	var has_flip: bool = false
	if d != null:
		d.list_dir_begin()
		var fn: String = d.get_next()
		while fn != "":
			if not d.current_is_dir() and fn.to_lower().ends_with(".wav"):
				cnt += 1
				if fn == "book_open.wav":
					has_open = true
				elif fn == "page_flip.wav":
					has_flip = true
				var f: FileAccess = FileAccess.open("res://assets/audio/" + fn, FileAccess.READ)
				if f == null or f.get_length() <= 1000:
					small += 1
			fn = d.get_next()
		d.list_dir_end()
	return {"count": cnt, "small": small, "has_open": has_open, "has_flip": has_flip}

func _process(_delta: float) -> bool:
	_frame += 1
	if _frame < 3:
		return false

	var loc: Node = root.get_node_or_null("LocalizationManager")
	var gm: Node = root.get_node_or_null("GameManager")
	var tm: Node = root.get_node_or_null("TaskManager")
	var am: Node = root.get_node_or_null("AudioManager")

	if _phase == "checks":
		_phase = "spawn_game"

		# 1. Audio (39 WAVs including book_open & page_flip)
		var winfo: Dictionary = _count_wav_files()
		_check(int(winfo["count"]) == 39 and int(winfo["small"]) == 0, "Audio WAV == 39 and all > 1000 B", "count=%d small=%d" % [int(winfo["count"]), int(winfo["small"])])
		_check(bool(winfo["has_open"]) and bool(winfo["has_flip"]), "book_open.wav and page_flip.wav exist")
		var streams: Dictionary = am.get("_streams") as Dictionary
		_check(streams.has("book_open") and streams.has("page_flip") and streams.size() == 39, "AudioManager preloaded 39 streams", "size=%d" % streams.size())

		# 2. 100% RU/EN parity
		var missing: Array = loc.call("get_missing_keys")
		_check(missing.is_empty(), "RU/EN 100% parity (0 missing)", "missing=%s" % str(missing))

		# 3. ManualBookData 5 pages non-empty on BOTH RU and EN
		var mbd: Script = load("res://scripts/lore/manual_book_data.gd")
		var pcount: int = int(mbd.call("get_page_count"))
		_check(pcount == 5, "ManualBookData has 5 pages", "count=%d" % pcount)
		var pages: Array = mbd.call("get_pages") as Array
		var key_fields: Array[String] = [
			"tab_key", "title_key", "left_heading_key", "left_body_key",
			"right_heading_key", "right_body_key", "margin_note_author_key", "margin_note_key",
		]
		var orig_lang: String = str(loc.get("current_locale"))
		for lang: String in ["ru", "en"]:
			loc.call("set_language", lang)
			var lang_ok: bool = true
			for i: int in range(pages.size()):
				var p: Dictionary = pages[i] as Dictionary
				for f: String in key_fields:
					var k: String = str(p.get(f, ""))
					var txt: String = str(loc.call("t", k))
					if k == "" or txt == "" or txt == k:
						lang_ok = false
						printerr("FAIL | Missing/empty manual key [%s] page %d field %s (%s)" % [lang, i + 1, f, k])
			_check(lang_ok, "All 5 manual pages fully translated (%s)" % lang.to_upper())
		loc.call("set_language", orig_lang)

		# 4. Spawn game.tscn on Shift 01 (MEDIUM quality in-memory, do not save)
		var sdict: Dictionary = gm.get("settings") as Dictionary
		sdict["graphics_quality"] = 1
		gm.set("shift_level", 1)
		tm.call("configure_for_shift", 1)
		var gsc: PackedScene = load("res://scenes/game.tscn")
		_game_node = gsc.instantiate()
		root.add_child(_game_node)
		_wait = 0
		return false

	if _phase == "spawn_game":
		_wait += 1
		if _wait < 5:
			return false
		_phase = "done"

		var wb: Node3D = _game_node.get_node_or_null("WarehouseBuilder") as Node3D
		var nav_reg: NavigationRegion3D = wb.get_node_or_null("NavigationRegion3D") as NavigationRegion3D
		var pl: Node3D = _game_node.get_node_or_null("Player") as Node3D
		var mb: Node3D = wb.get_node_or_null("ManualBook") as Node3D
		var mbui: Control = _game_node.get_node_or_null("UILayer/ManualBookUI") as Control

		_check(mb != null, "ManualBook node exists in WarehouseBuilder")
		if mb != null:
			var pos: Vector3 = mb.position
			_check(pos.distance_to(Vector3(9.52, 1.15, 6.50)) < 0.01, "ManualBook placed at (9.52, 1.15, 6.50)", str(pos))
			var area: Area3D = mb.get_node_or_null("InteractArea") as Area3D
			_check(area != null and area.collision_layer == 8, "ManualBook InteractArea on Layer 4 (mask 8)")
			var mb_b: Dictionary = _count_budget(mb)
			_check(int(mb_b["mi"]) <= 2 and int(mb_b["lights"]) == 0, "ManualBook budget <= 2 MI, 0 lights", "mi=%d lights=%d" % [int(mb_b["mi"]), int(mb_b["lights"])])
			_check(str(mb.call("get_prompt_text", pl)).length() > 5, "ManualBook prompt non-empty")

		_check(mbui != null, "ManualBookUI exists in UILayer")
		if mbui != null:
			_check(mbui.process_mode == Node.PROCESS_MODE_ALWAYS, "ManualBookUI PROCESS_MODE_ALWAYS")
			mbui.call("open_manual", 0)
			_check(paused and mbui.visible, "open_manual(0) pauses tree & shows UI")
			var flips_ok: bool = true
			for i: int in range(5):
				mbui.call("set_page", i, false)
				if int(mbui.call("get_current_page")) != i:
					flips_ok = false
				var lb: Label = mbui.find_child("LeftBody", true, false) as Label
				var rb: Label = mbui.find_child("RightBody", true, false) as Label
				if lb == null or rb == null or lb.text.length() < 40 or rb.text.length() < 40:
					flips_ok = false
			_check(flips_ok, "ManualBookUI flips across all 5 pages with full content")
			mbui.call("close_manual")
			_check((not paused) and (not mbui.visible), "close_manual() unpauses tree & hides UI")

		if mb != null and mbui != null:
			mb.set("has_been_read", false)
			mb.call("interact", pl)
			_check(bool(mb.get("has_been_read")) and paused and mbui.visible, "ManualBook.interact(player) marks read & opens ManualBookUI")
			mbui.call("close_manual")
			_check(not paused and not mbui.visible, "Post-interact close restores normal play")

		# FPS & draw call budget check
		var b: Dictionary = _count_budget(wb)
		var bp: Dictionary = _count_budget(pl)
		var omni_sh: int = int(b["omni_sh"]) + int(bp["omni_sh"])
		var spot_sh: int = int(b["spot_sh"]) + int(bp["spot_sh"])
		print("BUDGET S01 v2.6 | MI=%d MMI=%d OCC=%d omni_sh=%d spot_sh=%d" % [int(b["mi"]), int(b["mmi"]), int(b["occ"]), omni_sh, spot_sh])
		_check(int(b["mi"]) < 168, "S01 WarehouseBuilder MI < 168", "mi=%d" % int(b["mi"]))
		_check(int(b["mmi"]) >= 10, "S01 MultiMeshInstance3D >= 10", "mmi=%d" % int(b["mmi"]))
		_check(int(b["occ"]) >= 10, "S01 OccluderInstance3D >= 10", "occ=%d" % int(b["occ"]))
		_check(omni_sh == 0, "S01 0 shadow OmniLight3D")
		_check(spot_sh <= 1, "S01 <= 1 shadow SpotLight3D (MEDIUM)", "spot_sh=%d" % spot_sh)

		# NavMesh reachability from SECURITY POST spawn (4, 0.1, 4) to all 6 Shift 01 tasks
		var map_rid: RID = nav_reg.get_navigation_map()
		var nav_ok: bool = true
		var worst: float = 0.0
		var active_tasks: Array = (tm.get("tasks") as Dictionary).keys()
		for tid_v: Variant in active_tasks:
			var tid: String = str(tid_v)
			var tnode: Node3D = wb.get_node_or_null(str(S01_TASKS.get(tid, ""))) as Node3D
			if tnode == null:
				nav_ok = false
				continue
			var goal: Vector3 = tnode.global_position
			var path: PackedVector3Array = NavigationServer3D.map_get_path(map_rid, Vector3(4.0, 0.1, 4.0), Vector3(goal.x, 0.1, goal.z), true)
			if path.is_empty():
				nav_ok = false
			else:
				var end_d: float = Vector2(path[path.size() - 1].x - goal.x, path[path.size() - 1].z - goal.z).length()
				worst = maxf(worst, end_d)
				if end_d > 2.5:
					nav_ok = false
		_check(nav_ok, "S01 NavMesh from spawn through doorway to all 6 tasks", "worst_end=%.2fm" % worst)

		_game_node.queue_free()
		_game_node = null
		if _failures == 0:
			print("VERIFY_V2_6_MANUAL PASS (failures=0)")
			quit(0)
		else:
			printerr("VERIFY_V2_6_MANUAL FAIL (failures=%d)" % _failures)
			quit(1)
		return true

	return false
