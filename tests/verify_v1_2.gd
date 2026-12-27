extends SceneTree

var _failures: int = 0
var _frames: int = 0
var _main_menu: Node = null
var _game: Node = null

const REQUIRED_SOUNDS: Array[String] = [
	"ambient_hum",
	"footstep_1",
	"footstep_2",
	"footstep_3",
	"flashlight_click",
	"crank_charge",
	"scanner_beep",
	"fuse_spark",
	"breaker_switch",
	"vent_hiss",
	"crate_drop",
	"locker_door",
	"entity_step",
	"entity_sonar",
	"entity_alert",
	"jumpscare",
	"heartbeat",
	"airlock_unlock",
	"glass_slam",
	"shutter_open",
]

const REQUIRED_TASKS: Array[String] = [
	"box_a14",
	"box_b07",
	"fuse_1",
	"fuse_2",
	"vent_1",
	"vent_2",
]


func _check(cond: bool, label: String) -> void:
	if cond:
		print("[PASS] ", label)
	else:
		_failures += 1
		print("[FAIL] ", label)


func _has_global_class(node: Node, expected_class: String) -> bool:
	if node == null:
		return false
	var scr: Script = node.get_script() as Script
	if scr == null:
		return false
	return String(scr.get_global_name()) == expected_class


func _physics_process(_delta: float) -> bool:
	_frames += 1

	if _frames == 1:
		_run_audio_branding_and_difficulty_checks()
		var mm_scene: PackedScene = load("res://scenes/main_menu.tscn") as PackedScene
		_check(mm_scene != null, "Load res://scenes/main_menu.tscn")
		if mm_scene != null:
			_main_menu = mm_scene.instantiate()
			_check(_main_menu != null, "Instantiate main_menu.tscn")
			if _main_menu != null:
				root.add_child(_main_menu)
		return false

	if _frames == 3:
		if _main_menu != null:
			var desc: Node = _main_menu.get_node_or_null("UI/MainPanel/Margin/VBox/DiffDescLabel")
			_check(desc != null, "MainMenu difficulty selector description present")
			_main_menu.queue_free()
			_main_menu = null
		var game_scene: PackedScene = load("res://scenes/game.tscn") as PackedScene
		_check(game_scene != null, "Load res://scenes/game.tscn")
		if game_scene != null:
			_game = game_scene.instantiate()
			_check(_game != null, "Instantiate game.tscn")
			if _game != null:
				root.add_child(_game)
		return false

	if _frames == 7:
		_run_vfx_and_intro_checks()
		if _game != null:
			_game.queue_free()
			_game = null
		print("========================================")
		print("VERIFY_V1_2 RESULT: ", "PASS" if _failures == 0 else "FAIL", " (failures=", _failures, ")")
		print("========================================")
		quit(0 if _failures == 0 else 1)
		return true

	return false


func _run_audio_branding_and_difficulty_checks() -> void:
	# 1. All 20 WAVs (including glass_slam and shutter_open)
	var am: Node = root.get_node_or_null("AudioManager")
	_check(am != null, "Autoload AudioManager exists")
	if am != null:
		_check(int(am.call("get_loaded_count")) == REQUIRED_SOUNDS.size(), "AudioManager loaded all %d WAVs" % REQUIRED_SOUNDS.size())
		for sn: String in REQUIRED_SOUNDS:
			_check(bool(am.call("has_sound", sn)), "Audio loaded: " + sn)

	# 2. Branding assets
	for rp: String in [
		"res://assets/branding/aisle_zero_icon.png",
		"res://assets/branding/aisle_zero.ico",
		"res://assets/branding/aisle_zero_logo.png",
		"res://AISLE ZERO.lnk",
	]:
		_check(FileAccess.file_exists(ProjectSettings.globalize_path(rp)), "Exists: " + rp)

	# 3. 6 Tasks
	var tm: Node = root.get_node_or_null("TaskManager")
	_check(tm != null and int(tm.call("get_total_count")) == 6, "TaskManager has 6 tasks")
	if tm != null:
		var tdict: Dictionary = tm.get("tasks") as Dictionary
		for tid: String in REQUIRED_TASKS:
			_check(tdict.has(tid), "Task registered: " + tid)

	# 4. Guide line shader has NO blend_add
	var sh_src: String = FileAccess.get_file_as_string("res://shaders/guide_line.gdshader")
	_check(not sh_src.contains("blend_add"), "guide_line.gdshader does NOT contain blend_add")
	_check(sh_src.contains("blend_mix") and sh_src.contains("camera_fade"), "guide_line.gdshader uses blend_mix + camera_fade")

	# 5. Difficulty presets & cumulative shift scaling + assist rule
	var gm: Node = root.get_node_or_null("GameManager")
	_check(gm != null, "Autoload GameManager exists")
	if gm != null:
		var orig_diff: int = int(gm.get("current_difficulty"))
		var orig_lvl: int = int(gm.get("shift_level"))
		var orig_settings: Dictionary = (gm.get("settings") as Dictionary).duplicate()
		var orig_done: bool = bool(gm.get("first_shift_completed"))

		# Assist rule on Shift 1 vs Shift 2
		gm.set("shift_level", 1)
		(gm.get("settings") as Dictionary)["assist_enabled"] = false
		_check(bool(gm.call("is_assist_active")) == true, "Shift 1: assist forced ON")
		gm.set("shift_level", 2)
		_check(bool(gm.call("is_assist_active")) == false, "Shift 2: assist OFF by default")
		gm.call("set_assist_enabled", true)
		_check(bool(gm.call("is_assist_active")) == true, "Shift 2: assist ON after set_assist_enabled(true)")

		# Preset monotonicity across EASY < STANDARD < HARD < NIGHTMARE
		var prev_s1_patrol: float = 0.0
		var prev_s1_chase: float = 0.0
		var prev_s1_hear: float = 0.0
		for preset: int in [0, 1, 2, 3]:
			gm.set("current_difficulty", preset)
			var pname: String = str(gm.call("get_difficulty_name", preset))
			gm.set("shift_level", 1)
			var m1: Dictionary = gm.call("get_effective_modifiers") as Dictionary
			gm.set("shift_level", 3)
			var m3: Dictionary = gm.call("get_effective_modifiers") as Dictionary

			_check(float(m1["patrol_speed"]) > prev_s1_patrol, "Preset patrol S1 grows: " + pname)
			_check(float(m1["chase_speed"]) > prev_s1_chase, "Preset chase S1 grows: " + pname)
			_check(float(m1["hearing_mult"]) > prev_s1_hear, "Preset hearing S1 grows: " + pname)
			_check(float(m3["patrol_speed"]) > float(m1["patrol_speed"]), "Shift 3 > Shift 1 patrol: " + pname)
			_check(float(m3["chase_speed"]) >= float(m1["chase_speed"]) and float(m3["chase_speed"]) <= 6.701, "Shift 3 chase clamped <= 6.7: " + pname)
			_check(float(m3["hearing_mult"]) > float(m1["hearing_mult"]), "Shift 3 > Shift 1 hearing: " + pname)
			_check(float(m3["vision_mult"]) > float(m1["vision_mult"]), "Shift 3 > Shift 1 vision: " + pname)
			_check(float(m3["max_battery"]) < float(m1["max_battery"]), "Shift 3 < Shift 1 max_battery: " + pname)

			prev_s1_patrol = float(m1["patrol_speed"])
			prev_s1_chase = float(m1["chase_speed"])
			prev_s1_hear = float(m1["hearing_mult"])

		# Restore cleanly
		gm.set("current_difficulty", orig_diff)
		gm.set("shift_level", orig_lvl)
		gm.set("settings", orig_settings)
		gm.set("first_shift_completed", orig_done)
		gm.call("save_settings")


func _audit_vfx_tree(node: Node, counts: Dictionary) -> void:
	if node is GPUParticles3D:
		counts["particles"] = int(counts["particles"]) + 1
		var gp: GPUParticles3D = node as GPUParticles3D
		var mat: StandardMaterial3D = gp.draw_pass_1.material as StandardMaterial3D if gp.draw_pass_1 != null else null
		_check(mat != null and mat.albedo_texture != null, "Particle has alpha texture: " + node.name)
		_check(mat != null and mat.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED, "Particle has distance_fade: " + node.name)
	elif node is CPUParticles3D:
		counts["particles"] = int(counts["particles"]) + 1
		var cp: CPUParticles3D = node as CPUParticles3D
		var cmat: StandardMaterial3D = cp.mesh.material as StandardMaterial3D if cp.mesh != null else null
		_check(cmat != null and cmat.albedo_texture != null, "CPUParticle has alpha texture: " + node.name)
		_check(cmat != null and cmat.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED, "CPUParticle has distance_fade: " + node.name)

	if node is NavigationAgent3D:
		counts["navs"] = int(counts["navs"]) + 1
		_check(not (node as NavigationAgent3D).debug_enabled, "NavigationAgent3D.debug_enabled == false: " + node.name)

	for c: Node in node.get_children():
		_audit_vfx_tree(c, counts)


func _run_vfx_and_intro_checks() -> void:
	if _game == null:
		_check(false, "Game scene available")
		return

	# 1. VFX & NavigationAgent3D audit
	var counts: Dictionary = {"particles": 0, "navs": 0}
	_audit_vfx_tree(_game, counts)
	_check(int(counts["particles"]) >= 4, "At least 4 textured GPUParticles3D audited (got %d)" % int(counts["particles"]))
	_check(int(counts["navs"]) >= 1, "NavigationAgent3D audited")

	# 2. IntroScareController & SecurityShutter outside NavMesh
	var isc: Node = _game.get_node_or_null("IntroScareController")
	_check(_has_global_class(isc, "IntroScareController"), "IntroScareController present")

	var wb: Node = _game.get_node_or_null("WarehouseBuilder")
	var shutter: Node = wb.get_node_or_null("SecurityShutter") if wb != null else null
	var nav: NavigationRegion3D = wb.get("nav_region") as NavigationRegion3D if wb != null else null
	_check(shutter is AnimatableBody3D, "SecurityShutter AnimatableBody3D present")
	_check(nav != null and nav.find_child("SecurityShutter", true, false) == null, "SecurityShutter is OUTSIDE NavigationRegion3D")

	# Prove NavServer routes straight through Security Post doorway (X=10, Z=7.0..9.2)
	var nav_map: RID = (_game as Node3D).get_world_3d().navigation_map
	var path: PackedVector3Array = NavigationServer3D.map_get_path(nav_map, Vector3(4.0, 0.0, 4.0), Vector3(18.0, 0.0, 6.9), true)
	var crossed_door: bool = false
	for p: Vector3 in path:
		if p.x >= 9.0 and p.x <= 11.5 and p.z >= 6.5 and p.z <= 9.8:
			crossed_door = true
	_check(path.size() >= 2 and crossed_door, "NavServer path crosses Security Post doorway (pts=%d)" % path.size())

	# 3. Entity starts in INTRO_SCARE (0) and transitions to PATROL (1) on finish_intro_scare
	var entity: Node = _game.get_node_or_null("Entity")
	_check(_has_global_class(entity, "EntityAI"), "EntityAI present")
	if entity != null:
		_check(int(entity.get("current_state")) == 0, "Entity starts in INTRO_SCARE (0)")
		entity.call("finish_intro_scare", Vector3(42.0, 0.1, 42.0), 15.0)
		_check(int(entity.get("current_state")) == 1, "Entity transitions to PATROL (1) after finish_intro_scare")
		_check(is_equal_approx(float(entity.get("grace_timer")), 15.0), "Entity grace_timer initialized from finish_intro_scare")

	# 4. UI nodes
	var hud: Node = _game.get_node_or_null("UILayer/HUD")
	var es: Node = _game.get_node_or_null("UILayer/EndScreen")
	var pm: Node = _game.get_node_or_null("UILayer/PauseMenu")
	_check(hud != null and hud.get_node_or_null("IntroAlertPanel/Margin/IntroAlertLabel") != null, "HUD IntroAlertPanel present")
	_check(es != null and es.get_node_or_null("CenterPanel/Margin/VBox/DiffRow/EasyBtn") != null, "EndScreen difficulty selector present")
	_check(pm != null and pm.get_node_or_null("PausePanel/Margin/VBox/ShiftInfoLabel") != null, "PauseMenu ShiftInfoLabel present")
