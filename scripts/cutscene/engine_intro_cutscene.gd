class_name EngineIntroCutscene
extends Node3D

const DURATION_SEC: float = 27.6
const SKIP_HOLD_DURATION: float = 0.60
const ANIM_NAME: String = "opening_descent"
const ENTITY_VISUALS_SCRIPT: Script = preload("res://scripts/entity/entity_visuals.gd")

@export var test_force_play: bool = false

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var reflection_probe: ReflectionProbe = $ReflectionProbe
@onready var showcase_root: Node3D = $Aisle00ShowcaseRoot
@onready var shaft_root: Node3D = $ShaftRoot
@onready var cab: Node3D = $FreightElevatorCab
@onready var floor_display: Label3D = $FreightElevatorCab/FloorDisplay
@onready var cab_amber_light: OmniLight3D = $FreightElevatorCab/CabAmberLight
@onready var camera_rig: Node3D = $FreightElevatorCab/CameraRig
@onready var cutscene_camera: Camera3D = $FreightElevatorCab/CameraRig/CutsceneCamera
@onready var cab_flashlight: SpotLight3D = $FreightElevatorCab/CameraRig/CabFlashlight
@onready var unit_anchor: Node3D = $Unit00Anchor
@onready var rumble_player: AudioStreamPlayer = $CutsceneAudio/ElevatorRumblePlayer
@onready var fx_player: AudioStreamPlayer = $CutsceneAudio/ElevatorFxPlayer
@onready var vo_player: AudioStreamPlayer = $CutsceneAudio/VoiceOverPlayer
@onready var step_player_3d: AudioStreamPlayer3D = $Unit00Anchor/MonsterStepPlayer3D
@onready var anim_player: AnimationPlayer = $AnimationPlayer
@onready var crt_overlay: ColorRect = $CutsceneCanvas/CRTOverlay
@onready var rec_dot: Label = $CutsceneCanvas/SafeAreaMargin/UIRoot/TopLeftStatus/RecDot
@onready var status_label: Label = $CutsceneCanvas/SafeAreaMargin/UIRoot/TopLeftStatus/StatusLabel
@onready var subtitle_panel: PanelContainer = $CutsceneCanvas/SafeAreaMargin/UIRoot/SubtitlePanel
@onready var subtitle_label: Label = $CutsceneCanvas/SafeAreaMargin/UIRoot/SubtitlePanel/SubMargin/SubtitleLabel
@onready var title_overlay: VBoxContainer = $CutsceneCanvas/SafeAreaMargin/UIRoot/TitleOverlay
@onready var title_sub: Label = $CutsceneCanvas/SafeAreaMargin/UIRoot/TitleOverlay/TitleSub
@onready var skip_bar: ProgressBar = $CutsceneCanvas/SafeAreaMargin/UIRoot/SkipContainer/SkipProgressBar
@onready var skip_hint_label: Label = $CutsceneCanvas/SafeAreaMargin/UIRoot/SkipContainer/SkipHintLabel
@onready var skip_mobile_btn: Button = $CutsceneCanvas/SafeAreaMargin/UIRoot/SkipContainer/SkipMobileBtn
@onready var fade_rect: ColorRect = $CutsceneCanvas/FadeRect

var _crt_mat: ShaderMaterial = null
var _unit_visuals: Node3D = null
var _near_spot: SpotLight3D = null
var _near_bounce: OmniLight3D = null
var _near_tube: MeshInstance3D = null
var _near_cone_mat: ShaderMaterial = null
var _cones: Array = []

var _elapsed: float = 0.0
var _skip_hold_time: float = 0.0
var _mobile_skip_held: bool = false
var _is_finishing: bool = false
var _is_paused_by_os: bool = false
var _initialized: bool = false

var _last_floor_str: String = ""
var _last_sub_key: String = ""
var _last_rec_on: bool = true
var _step_accum: float = 0.0
var _eye_react_fired: bool = false
var _fired_flags: int = 0  # bitmask for 1-shot SFX cues


func _ready() -> void:
	fade_rect.color = Color(0.02, 0.027, 0.039, 1.0)
	fade_rect.modulate.a = 1.0
	fade_rect.visible = true

	if not test_force_play:
		if not GameManager.should_auto_play_launch_cutscene():
			call_deferred("_go_to_main_menu_immediate")
			return
		if DisplayServer.get_name() == "headless":
			GameManager.launch_cutscene_played_this_run = true
			GameManager.intro_cutscene_replay_mode = false
			call_deferred("_go_to_main_menu_immediate")
			return

	_setup_ui_styles()
	_refresh_texts()
	_build_world_and_prewarm()
	_build_opening_animation()
	_wire_signals()
	GameManager.set_cursor_captured_safe(false)

	# 1-frame prewarm under black FadeRect so ReflectionProbe & shaders compile with 0 first-frame stutter
	await get_tree().process_frame
	if not is_instance_valid(self) or not is_inside_tree() or _is_finishing:
		return

	_initialized = true
	_elapsed = 0.0
	_fired_flags = 0
	_eye_react_fired = false
	_apply_director_state(0.0, false)
	anim_player.play(ANIM_NAME)
	_start_rumble()


func _setup_ui_styles() -> void:
	var sub_sb: StyleBoxFlat = StyleBoxFlat.new()
	sub_sb.bg_color = Color(0.02, 0.027, 0.04, 0.78)
	sub_sb.border_color = Color("#d99b26")
	sub_sb.set_border_width_all(1)
	sub_sb.border_width_left = 3
	sub_sb.set_corner_radius_all(2)
	subtitle_panel.add_theme_stylebox_override("panel", sub_sb)

	var mob_sb: StyleBoxFlat = StyleBoxFlat.new()
	mob_sb.bg_color = Color(0.06, 0.075, 0.10, 0.62)
	mob_sb.border_color = Color("#d99b26")
	mob_sb.set_border_width_all(1)
	mob_sb.set_corner_radius_all(4)
	skip_mobile_btn.add_theme_stylebox_override("normal", mob_sb)
	var mob_press: StyleBoxFlat = mob_sb.duplicate() as StyleBoxFlat
	mob_press.bg_color = Color(0.24, 0.14, 0.05, 0.85)
	skip_mobile_btn.add_theme_stylebox_override("pressed", mob_press)

	var mobile_ui: bool = GameManager.is_mobile_ui()
	skip_hint_label.visible = not mobile_ui
	skip_mobile_btn.visible = mobile_ui


func _refresh_texts() -> void:
	status_label.text = LocalizationManager.t("cutscene_lift_status")
	title_sub.text = LocalizationManager.t("cutscene_title_sub")
	skip_hint_label.text = LocalizationManager.t("cutscene_hold_skip_pc")
	skip_mobile_btn.text = LocalizationManager.t("cutscene_hold_skip_mobile")
	if _last_sub_key != "":
		subtitle_label.text = LocalizationManager.t(_last_sub_key)


func _build_world_and_prewarm() -> void:
	ORMTextureBaker.warm_up()
	ProceduralMaterials.apply_shift_decay(0.0, 0.0)

	var mobile: bool = GameManager.is_mobile_ui()
	var quality: int = int(GameManager.settings.get("graphics_quality", 1))
	var crt_on: bool = bool(GameManager.settings.get("crt_enabled", true))

	SharedVisualProfile.apply_shift_01_environment(world_env.environment, mobile, quality)
	_crt_mat = SharedVisualProfile.create_game_crt_material(mobile, quality, crt_on)
	crt_overlay.material = _crt_mat

	# Build real AISLE 00 showcase corridor (Shift 01 clean)
	var show_refs: Dictionary = WarehouseBuilder.build_aisle_00_showcase(showcase_root, mobile)
	_near_spot = show_refs.get("near_spot") as SpotLight3D
	_near_bounce = show_refs.get("near_bounce") as OmniLight3D
	_near_tube = show_refs.get("near_tube") as MeshInstance3D
	_near_cone_mat = show_refs.get("near_cone_mat") as ShaderMaterial
	_cones = show_refs.get("cones", []) as Array
	for c: Variant in _cones:
		if c is Node3D:
			(c as Node3D).visible = quality >= 1

	# Build 4 shaft segments SUB-LEVEL 06..09 (09 has open viewing portal)
	var seg_defs: Array[Array] = [
		["SUB-LEVEL 06", 14.4, false],
		["SUB-LEVEL 07", 9.6, false],
		["SUB-LEVEL 08", 4.8, false],
		["SUB-LEVEL 09", 0.0, true],
	]
	for sd: Array in seg_defs:
		var seg: Node3D = MeshFactory.create_shaft_segment(str(sd[0]), bool(sd[2]))
		seg.position = Vector3(0.0, float(sd[1]), 0.0)
		shaft_root.add_child(seg)

	# Build freight elevator cab inside FreightElevatorCab
	var cab_geom: Node3D = MeshFactory.create_freight_elevator_cab()
	cab.add_child(cab_geom)

	# Instantiate real gameplay UNIT-00 via EntityVisuals (0 shadow lights!)
	_unit_visuals = ENTITY_VISUALS_SCRIPT.new() as Node3D
	_unit_visuals.name = "EntityVisuals"
	_unit_visuals.call_deferred("set_showcase_lod0", true)
	unit_anchor.add_child(_unit_visuals)
	_disable_light_shadows_recursive(_unit_visuals)
	if _unit_visuals.has_method("apply_graphics_quality"):
		_unit_visuals.call("apply_graphics_quality", quality)

	# Configure camera & single allowed shadow light (CabFlashlight)
	cutscene_camera.fov = 75.0
	cutscene_camera.far = 36.0 if mobile else 75.0
	cab_flashlight.light_projector = LightProjectors.get_flashlight_gobo()
	cab_flashlight.shadow_enabled = (quality >= 1)
	cab_flashlight.light_energy = 0.0
	reflection_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	reflection_probe.enable_shadows = false
	reflection_probe.visible = (quality >= 1)

	# Apply mobile PCF5 / engine settings consistent with gameplay
	GameManager.apply_graphics_settings(world_env, null, _crt_mat)
	# Re-enforce Shift 01 exact environment values after apply_graphics_settings
	SharedVisualProfile.apply_shift_01_environment(world_env.environment, mobile, quality)
	if _crt_mat != null:
		_crt_mat.set_shader_parameter("dread_aberration", 0.0)
		_crt_mat.set_shader_parameter("signal_lost_amount", 0.0)


func _disable_light_shadows_recursive(node: Node) -> void:
	if node is Light3D:
		(node as Light3D).shadow_enabled = false
	for ch: Node in node.get_children():
		_disable_light_shadows_recursive(ch)


func _build_opening_animation() -> void:
	var anim: Animation = Animation.new()
	anim.length = DURATION_SEC
	anim.loop_mode = Animation.LOOP_NONE

	# Track 0: FreightElevatorCab position (14.4 -> 11.8 -> 4.6 -> 0.0 locked at 8.0s)
	var t_cab: int = anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_cab, NodePath("FreightElevatorCab:position"))
	anim.value_track_set_update_mode(t_cab, Animation.UPDATE_CONTINUOUS)
	anim.track_insert_key(t_cab, 0.0, Vector3(0.0, 14.4, 0.0))
	anim.track_insert_key(t_cab, 2.2, Vector3(0.0, 11.8, 0.0))
	anim.track_insert_key(t_cab, 5.8, Vector3(0.0, 4.6, 0.0))
	anim.track_insert_key(t_cab, 8.0, Vector3(0.0, 0.0, 0.0), 0.45)
	anim.track_insert_key(t_cab, DURATION_SEC, Vector3(0.0, 0.0, 0.0))

	# Track 1: CameraRig local position (eye level 1.68, stop bump at 8.0s)
	var t_rig_p: int = anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_rig_p, NodePath("FreightElevatorCab/CameraRig:position"))
	anim.value_track_set_update_mode(t_rig_p, Animation.UPDATE_CONTINUOUS)
	anim.track_insert_key(t_rig_p, 0.0, Vector3(0.0, 1.68, 0.35))
	anim.track_insert_key(t_rig_p, 7.95, Vector3(0.0, 1.68, 0.35))
	anim.track_insert_key(t_rig_p, 8.08, Vector3(0.0, 1.62, 0.35))
	anim.track_insert_key(t_rig_p, 8.40, Vector3(0.0, 1.68, 0.35))
	anim.track_insert_key(t_rig_p, DURATION_SEC, Vector3(0.0, 1.68, 0.35))

	# Track 2: CameraRig rotation degrees (yaw pan following UNIT-00 + stop dip)
	var t_rig_r: int = anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_rig_r, NodePath("FreightElevatorCab/CameraRig:rotation_degrees"))
	anim.value_track_set_update_mode(t_rig_r, Animation.UPDATE_CONTINUOUS)
	anim.track_insert_key(t_rig_r, 0.0, Vector3(-2.5, 0.0, 0.0))
	anim.track_insert_key(t_rig_r, 7.95, Vector3(-2.5, 0.0, 0.0))
	anim.track_insert_key(t_rig_r, 8.08, Vector3(-4.7, 0.0, 0.0))
	anim.track_insert_key(t_rig_r, 8.45, Vector3(-2.5, 0.0, 0.0))
	anim.track_insert_key(t_rig_r, 9.00, Vector3(-2.0, 8.0, 0.0))
	anim.track_insert_key(t_rig_r, 20.80, Vector3(-1.5, -3.0, 0.0))
	anim.track_insert_key(t_rig_r, 25.10, Vector3(-1.2, -3.0, 0.0))
	anim.track_insert_key(t_rig_r, 26.60, Vector3(-3.8, -1.5, 0.0))
	anim.track_insert_key(t_rig_r, DURATION_SEC, Vector3(-3.5, 0.0, 0.0))

	# Track 3: CutsceneCamera FOV (75 -> 69 on eye contact -> 75)
	var t_fov: int = anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_fov, NodePath("FreightElevatorCab/CameraRig/CutsceneCamera:fov"))
	anim.value_track_set_update_mode(t_fov, Animation.UPDATE_CONTINUOUS)
	anim.track_insert_key(t_fov, 0.0, 75.0)
	anim.track_insert_key(t_fov, 22.00, 75.0)
	anim.track_insert_key(t_fov, 22.40, 69.0)
	anim.track_insert_key(t_fov, 25.10, 69.0)
	anim.track_insert_key(t_fov, 25.80, 75.0)
	anim.track_insert_key(t_fov, DURATION_SEC, 75.0)

	# Track 4: Unit00Anchor position (-4.6 -> -3.4 -> 0.25 -> 1.8, Z -6.4 -> -16.5)
	var t_up: int = anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_up, NodePath("Unit00Anchor:position"))
	anim.value_track_set_update_mode(t_up, Animation.UPDATE_CONTINUOUS)
	anim.track_insert_key(t_up, 0.0, Vector3(-4.6, 0.0, -6.4))
	anim.track_insert_key(t_up, 8.2, Vector3(-4.6, 0.0, -6.4))
	anim.track_insert_key(t_up, 9.6, Vector3(-3.4, 0.0, -6.4))
	anim.track_insert_key(t_up, 20.8, Vector3(0.25, 0.0, -6.4))
	anim.track_insert_key(t_up, 25.1, Vector3(0.25, 0.0, -6.4))
	anim.track_insert_key(t_up, 26.6, Vector3(1.8, 0.0, -14.0))
	anim.track_insert_key(t_up, DURATION_SEC, Vector3(2.2, 0.0, -16.5))

	# Track 5: Unit00Anchor rotation_degrees (-90 = facing +X across window, 180 = facing +Z camera, 0 = away into -Z)
	var t_ur: int = anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_ur, NodePath("Unit00Anchor:rotation_degrees"))
	anim.value_track_set_update_mode(t_ur, Animation.UPDATE_CONTINUOUS)
	anim.track_insert_key(t_ur, 0.0, Vector3(0.0, -90.0, 0.0))
	anim.track_insert_key(t_ur, 20.9, Vector3(0.0, -90.0, 0.0))
	anim.track_insert_key(t_ur, 21.6, Vector3(0.0, -180.0, 0.0))
	anim.track_insert_key(t_ur, 25.1, Vector3(0.0, -180.0, 0.0))
	anim.track_insert_key(t_ur, 25.6, Vector3(0.0, 0.0, 0.0))
	anim.track_insert_key(t_ur, DURATION_SEC, Vector3(0.0, 0.0, 0.0))

	# Track 6: CabFlashlight energy (off until flashlight click at 8.3s)
	var t_fl: int = anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_fl, NodePath("FreightElevatorCab/CameraRig/CabFlashlight:light_energy"))
	anim.value_track_set_update_mode(t_fl, Animation.UPDATE_CONTINUOUS)
	anim.track_insert_key(t_fl, 0.0, 0.0)
	anim.track_insert_key(t_fl, 8.28, 0.0)
	anim.track_insert_key(t_fl, 8.36, 3.6)
	anim.track_insert_key(t_fl, 21.30, 3.6)
	anim.track_insert_key(t_fl, 21.55, 2.9)
	anim.track_insert_key(t_fl, 21.80, 3.6)
	anim.track_insert_key(t_fl, DURATION_SEC, 3.2)

	# Track 7: FadeRect alpha (1->0 in 0..0.6s, 0->1 in 26.85..27.55s)
	var t_fade: int = anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_fade, NodePath("CutsceneCanvas/FadeRect:modulate"))
	anim.value_track_set_update_mode(t_fade, Animation.UPDATE_CONTINUOUS)
	anim.track_insert_key(t_fade, 0.0, Color(1.0, 1.0, 1.0, 1.0))
	anim.track_insert_key(t_fade, 0.60, Color(1.0, 1.0, 1.0, 0.0))
	anim.track_insert_key(t_fade, 26.85, Color(1.0, 1.0, 1.0, 0.0))
	anim.track_insert_key(t_fade, 27.55, Color(1.0, 1.0, 1.0, 1.0))
	anim.track_insert_key(t_fade, DURATION_SEC, Color(1.0, 1.0, 1.0, 1.0))

	# Track 8: TitleOverlay modulate alpha (0->1 in 25.60..26.90s)
	var t_ttl: int = anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_ttl, NodePath("CutsceneCanvas/SafeAreaMargin/UIRoot/TitleOverlay:modulate"))
	anim.value_track_set_update_mode(t_ttl, Animation.UPDATE_CONTINUOUS)
	anim.track_insert_key(t_ttl, 0.0, Color(1.0, 1.0, 1.0, 0.0))
	anim.track_insert_key(t_ttl, 25.60, Color(1.0, 1.0, 1.0, 0.0))
	anim.track_insert_key(t_ttl, 26.90, Color(1.0, 1.0, 1.0, 1.0))
	anim.track_insert_key(t_ttl, DURATION_SEC, Color(1.0, 1.0, 1.0, 1.0))

	var lib: AnimationLibrary = AnimationLibrary.new()
	lib.add_animation(ANIM_NAME, anim)
	if anim_player.has_animation_library(""):
		anim_player.remove_animation_library("")
	anim_player.add_animation_library("", lib)


func _wire_signals() -> void:
	LocalizationManager.language_changed.connect(_on_language_changed)
	GameManager.app_focus_lost.connect(_on_app_focus_lost)
	GameManager.mobile_ui_mode_changed.connect(_on_mobile_ui_mode_changed)
	skip_mobile_btn.button_down.connect(func() -> void: _mobile_skip_held = true)
	skip_mobile_btn.button_up.connect(func() -> void: _mobile_skip_held = false)


func _exit_tree() -> void:
	if LocalizationManager != null and LocalizationManager.language_changed.is_connected(_on_language_changed):
		LocalizationManager.language_changed.disconnect(_on_language_changed)
	if GameManager != null:
		if GameManager.app_focus_lost.is_connected(_on_app_focus_lost):
			GameManager.app_focus_lost.disconnect(_on_app_focus_lost)
		if GameManager.mobile_ui_mode_changed.is_connected(_on_mobile_ui_mode_changed):
			GameManager.mobile_ui_mode_changed.disconnect(_on_mobile_ui_mode_changed)


func _on_language_changed(_loc: String) -> void:
	_refresh_texts()


func _on_mobile_ui_mode_changed(enabled: bool) -> void:
	if skip_hint_label != null:
		skip_hint_label.visible = not enabled
	if skip_mobile_btn != null:
		skip_mobile_btn.visible = enabled


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if not _is_finishing:
			_finish_to_main_menu()
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if _is_paused_by_os and not _is_finishing and _initialized:
			_is_paused_by_os = false
			anim_player.play()
			if rumble_player != null:
				rumble_player.stream_paused = false
			if vo_player != null:
				vo_player.stream_paused = false


func _on_app_focus_lost() -> void:
	if _is_finishing or not _initialized:
		return
	_is_paused_by_os = true
	_skip_hold_time = 0.0
	_mobile_skip_held = false
	skip_bar.value = 0.0
	anim_player.pause()
	if rumble_player != null:
		rumble_player.stream_paused = true
	if vo_player != null:
		vo_player.stream_paused = true


func _start_rumble() -> void:
	if rumble_player == null:
		return
	var st: AudioStream = AudioManager.get_stream_loop("elevator_creak_loop")
	if st != null:
		rumble_player.bus = &"SFXClean"
		rumble_player.pitch_scale = 1.0
		rumble_player.stream = st
		rumble_player.volume_db = -5.5
		rumble_player.play()


func _play_fx_once(bit: int, sound_name: String, vol_db: float = -3.0) -> void:
	if (_fired_flags & bit) != 0:
		return
	_fired_flags |= bit
	var st: AudioStream = AudioManager.get_stream(sound_name)
	if st != null and fx_player != null:
		fx_player.bus = &"SFXClean"
		fx_player.pitch_scale = 1.0
		fx_player.stream = st
		fx_player.volume_db = vol_db
		fx_player.play()


func seek_cutscene(t: float) -> void:
	var clamped_t: float = clampf(t, 0.0, DURATION_SEC)
	_elapsed = clamped_t
	if anim_player.has_animation(ANIM_NAME):
		if anim_player.current_animation != ANIM_NAME:
			anim_player.current_animation = ANIM_NAME
		anim_player.seek(clamped_t, true)
	_apply_director_state(clamped_t, false)


func _process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)
	if not _initialized or _is_finishing or _is_paused_by_os:
		return

	# Hold-to-skip (0.60 s)
	if _is_skip_held():
		_skip_hold_time = minf(SKIP_HOLD_DURATION, _skip_hold_time + dt)
		skip_bar.value = _skip_hold_time / SKIP_HOLD_DURATION
		if _skip_hold_time >= SKIP_HOLD_DURATION:
			_finish_to_main_menu()
			return
	elif _skip_hold_time > 0.0:
		_skip_hold_time = maxf(0.0, _skip_hold_time - dt * 2.5)
		skip_bar.value = _skip_hold_time / SKIP_HOLD_DURATION

	_elapsed = minf(DURATION_SEC, _elapsed + dt)
	_apply_director_state(_elapsed, true, dt)

	if _elapsed >= DURATION_SEC:
		_finish_to_main_menu()


func _is_skip_held() -> bool:
	if _mobile_skip_held:
		return true
	if Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ESCAPE) or Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_KP_ENTER):
		return true
	if Input.is_joy_button_pressed(0, JOY_BUTTON_A) or Input.is_joy_button_pressed(0, JOY_BUTTON_START):
		return true
	return false


func _apply_director_state(t: float, play_audio: bool, delta: float = 0.016) -> void:
	# 1. Floor display (06 -> 07 -> 08 -> 09)
	var floor_txt: String = "06"
	if t >= 8.0:
		floor_txt = "09"
	elif t >= 5.2:
		floor_txt = "08"
	elif t >= 2.6:
		floor_txt = "07"
	if floor_txt != _last_floor_str:
		_last_floor_str = floor_txt
		floor_display.text = floor_txt

	# 2. Subtitles (aligned to exact studio RU/EN voiceover durations)
	var sub_key: String = ""
	if t >= 0.40 and t <= 8.00:
		sub_key = "cutscene_sub_1"
	elif t >= 8.35 and t <= 21.35:
		sub_key = "cutscene_sub_2"
	elif t >= 21.45 and t <= 26.75:
		sub_key = "cutscene_sub_3"
	if sub_key != _last_sub_key:
		_last_sub_key = sub_key
		if sub_key == "":
			subtitle_panel.visible = false
		else:
			subtitle_label.text = LocalizationManager.t(sub_key)
			subtitle_panel.visible = true

	# 3. Blinking red REC indicator
	var rec_on: bool = fmod(t, 1.2) < 0.72
	if rec_on != _last_rec_on:
		_last_rec_on = rec_on
		rec_dot.modulate.a = 1.0 if rec_on else 0.25

	# 4. Cab amber light flicker (3.8s dip & 22.2s dip)
	var amber_e: float = 1.15
	if (t >= 3.70 and t <= 3.92) or (t >= 22.10 and t <= 22.55):
		amber_e = 0.35
	cab_amber_light.light_energy = amber_e

	# 5. Near aisle ballast blip at 13.5s
	var near_mult: float = 1.0
	if t >= 13.45 and t <= 13.68:
		near_mult = 0.22
	if _near_spot != null:
		_near_spot.light_energy = 4.6 * near_mult
	if _near_bounce != null:
		_near_bounce.light_energy = 0.85 * near_mult
	if _near_tube != null:
		_near_tube.visible = near_mult > 0.5
	if _near_cone_mat != null:
		_near_cone_mat.set_shader_parameter("intensity_mult", near_mult)

	# 6. CRT dread aberration (eye contact spike 0.0 -> 0.36 -> 0.08 -> 0.0)
	if _crt_mat != null:
		var dread: float = 0.0
		if t >= 22.00 and t < 22.40:
			dread = lerpf(0.0, 0.36, (t - 22.00) / 0.40)
		elif t >= 22.40 and t < 25.10:
			dread = lerpf(0.36, 0.08, (t - 22.40) / 2.70)
		elif t >= 25.10 and t < 25.80:
			dread = lerpf(0.08, 0.0, (t - 25.10) / 0.70)
		_crt_mat.set_shader_parameter("dread_aberration", dread)

	# 7. Real UNIT-00 EntityVisuals animation sync
	if _unit_visuals != null and _unit_visuals.has_method("update_animation_state"):
		var walking: bool = (t >= 8.2 and t < 20.8) or (t >= 25.1 and t < 27.4)
		var staring: bool = (t >= 20.8 and t < 25.1)
		var state_name: String = "ALERT" if staring else "PATROL"
		var spd: float = 2.4 if walking else 0.0
		_unit_visuals.call("update_animation_state", delta, spd, state_name, 0.0)
		if t >= 22.00 and t < 25.10:
			ProceduralMaterials.set_entity_pulse_energy(2.6)
			if not _eye_react_fired:
				_eye_react_fired = true
				if _unit_visuals.has_method("trigger_eye_contact_react"):
					_unit_visuals.call("trigger_eye_contact_react", cutscene_camera.global_position)
		elif t >= 25.10:
			ProceduralMaterials.set_entity_pulse_energy(0.22)

	# 8. One-shot SFX cues, localized studio VO + auto-ducking (-9.5 dB lines 1-2, -12.0 dB whisper line 3), & clean UNIT-00 movement
	if play_audio:
		var lang: String = "en" if LocalizationManager.current_locale == "en" else "ru"
		if t >= 0.40:
			_play_vo_once(64, "vo_intro_01_" + lang)
		if t >= 8.35:
			_play_vo_once(128, "vo_intro_02_" + lang)
		if t >= 21.45:
			_play_vo_once(256, "vo_intro_03_" + lang)
		var duck_db: float = 0.0
		if vo_player != null and vo_player.playing:
			duck_db = -12.0 if t >= 21.45 else -9.5
		if rumble_player != null and rumble_player.playing:
			var base_rumble: float = -5.5 if t < 6.80 else lerpf(-5.5, -24.0, clampf((t - 6.80) / 1.40, 0.0, 1.0))
			rumble_player.volume_db = base_rumble + duck_db
		if t >= 6.80:
			_play_fx_once(4, "elevator_brake_hiss", -3.0)
		if t >= 8.05:
			_play_fx_once(8, "elevator_floor_chime", -5.0)
		if t >= 8.30:
			_play_fx_once(16, "flashlight_toggle", -2.0)
		if t >= 22.00:
			_play_fx_once(32, "eye_contact_sting", -4.0)
		var unit_walking: bool = (t >= 8.2 and t < 20.8) or (t >= 25.1 and t < 27.2)
		if step_player_3d != null:
			if unit_walking:
				if not step_player_3d.playing:
					var step_st: AudioStream = AudioManager.get_stream_loop("robot_move_step")
					if step_st != null:
						step_player_3d.bus = &"SFXClean"
						step_player_3d.pitch_scale = 1.0
						step_player_3d.stream = step_st
						step_player_3d.play()
			elif step_player_3d.playing:
				step_player_3d.stop()


func _play_vo_once(bit: int, sound_name: String) -> void:
	if (_fired_flags & bit) != 0:
		return
	_fired_flags |= bit
	var st: AudioStream = AudioManager.get_stream(sound_name)
	if st != null and vo_player != null:
		if vo_player.playing:
			vo_player.stop()
		if st is AudioStreamMP3:
			(st as AudioStreamMP3).loop = false
		vo_player.bus = &"VoiceClean"
		vo_player.pitch_scale = 1.0
		vo_player.stream = st
		vo_player.volume_db = 0.0
		vo_player.play()


func _finish_to_main_menu() -> void:
	if _is_finishing:
		return
	_is_finishing = true
	anim_player.pause()
	if vo_player != null and vo_player.playing:
		vo_player.stop()
	GameManager.launch_cutscene_played_this_run = true
	GameManager.intro_cutscene_replay_mode = false
	ProceduralMaterials.set_entity_pulse_energy(0.22)
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(fade_rect, "modulate:a", 1.0, 0.30)
	if rumble_player != null and rumble_player.playing:
		tw.tween_property(rumble_player, "volume_db", -50.0, 0.28)
	tw.chain().tween_callback(func() -> void:
		if rumble_player != null:
			rumble_player.stop()
		if step_player_3d != null:
			step_player_3d.stop()
		SceneTransitionManager.transition_to("main_menu")
	)


func _go_to_main_menu_immediate() -> void:
	SceneTransitionManager.transition_to("main_menu")
