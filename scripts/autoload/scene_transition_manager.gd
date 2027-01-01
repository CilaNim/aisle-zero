extends CanvasLayer

signal transition_started(target_scene: String)
signal transition_finished(target_scene: String)

var _curtain: ColorRect = null
var _title_lbl: Label = null
var _bar: ProgressBar = null
var _is_transitioning: bool = false
var _fade_tween: Tween = null


func _ready() -> void:
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	_curtain = ColorRect.new()
	_curtain.color = Color(0.02, 0.027, 0.039, 1.0)
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	_curtain.modulate.a = 0.0
	add_child(_curtain)

	var center: VBoxContainer = VBoxContainer.new()
	center.set_anchors_preset(Control.PRESET_CENTER)
	center.custom_minimum_size = Vector2(420.0, 72.0)
	center.position = Vector2(-210.0, -36.0)
	center.add_theme_constant_override("separation", 12)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.add_child(center)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 20)
	_title_lbl.add_theme_color_override("font_color", Color("#f5c256"))
	_title_lbl.text = _get_loading_label()
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_title_lbl)

	_bar = ProgressBar.new()
	_bar.min_value = 0.0
	_bar.max_value = 100.0
	_bar.value = 10.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(420.0, 8.0)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.10, 0.13, 0.95)
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = Color("#d99b26")
	_bar.add_theme_stylebox_override("background", bg)
	_bar.add_theme_stylebox_override("fill", fill)
	center.add_child(_bar)


func _get_loading_label() -> String:
	var lm: Node = get_node_or_null("/root/LocalizationManager")
	if lm != null and lm.has_method("t"):
		var s: String = str(lm.call("t", "LOADING_SHIFT"))
		if s != "LOADING_SHIFT":
			return s
	return "ЗАГРУЗКА..."


func is_transitioning() -> bool:
	return _is_transitioning


func transition_to(scene_key_or_path: String, _params: Dictionary = {}) -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	var vault: Node = get_node_or_null("/root/GlobalAssetVault")
	var target_path: String = scene_key_or_path
	var pr: Node = get_node_or_null("/root/PlatformRouter")
	if pr != null and scene_key_or_path == "main_menu" and pr.has_method("get_ui_scene_path"):
		var routed: String = str(pr.call("get_ui_scene_path", "main_menu"))
		if routed != "":
			target_path = routed
	elif vault != null:
		var sp_map: Dictionary = vault.get("SCENE_PATHS") as Dictionary
		if sp_map.has(scene_key_or_path):
			target_path = str(sp_map[scene_key_or_path])

	transition_started.emit(target_path)
	if _title_lbl != null:
		_title_lbl.text = _get_loading_label()
	if _bar != null:
		_bar.value = 15.0
	visible = true
	if _fade_tween != null and _fade_tween.is_running():
		_fade_tween.kill()
	_curtain.modulate.a = 0.0
	_fade_tween = create_tween()
	_fade_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_fade_tween.tween_property(_curtain, "modulate:a", 1.0, 0.12)

	call_deferred("_perform_async_swap", target_path)


func _perform_async_swap(target_path: String) -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		_is_transitioning = false
		visible = false
		return

	var vault: Node = get_node_or_null("/root/GlobalAssetVault")
	var ps: PackedScene = null
	if vault != null and (vault.get("cached_scenes") as Dictionary).has(target_path):
		ps = (vault.get("cached_scenes") as Dictionary)[target_path] as PackedScene
		if _bar != null:
			_bar.value = 60.0
	else:
		var err: Error = ResourceLoader.load_threaded_request(target_path, "PackedScene")
		if err != OK:
			ps = load(target_path) as PackedScene
		else:
			var prog: Array = []
			while true:
				var st: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(target_path, prog)
				if _bar != null and not prog.is_empty():
					_bar.value = 15.0 + float(prog[0]) * 45.0
				if st == ResourceLoader.THREAD_LOAD_LOADED:
					ps = ResourceLoader.load_threaded_get(target_path) as PackedScene
					if vault != null and ps != null:
						(vault.get("cached_scenes") as Dictionary)[target_path] = ps
					break
				elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
					ps = load(target_path) as PackedScene
					break
				await tree.process_frame
				if not is_instance_valid(self) or not is_inside_tree():
					_is_transitioning = false
					return

	if ps == null:
		_is_transitioning = false
		visible = false
		return

	await tree.process_frame
	if not is_instance_valid(self) or not is_inside_tree():
		_is_transitioning = false
		return
	if _bar != null and is_instance_valid(_bar):
		_bar.value = 78.0

	var old_scene: Node = tree.current_scene
	if old_scene != null and is_instance_valid(old_scene) and old_scene.has_method("close_all_modals_and_stop_audio"):
		old_scene.call("close_all_modals_and_stop_audio")
	if target_path.contains("main_menu"):
		if AudioManager != null and AudioManager.has_method("stop_all_managed_sfx"):
			AudioManager.call("stop_all_managed_sfx")
		tree.paused = false

	var new_scene: Node = ps.instantiate()
	tree.root.add_child(new_scene)
	tree.current_scene = new_scene
	if old_scene != null and is_instance_valid(old_scene) and old_scene != new_scene:
		old_scene.queue_free()

	if _bar != null and is_instance_valid(_bar):
		_bar.value = 92.0
	await tree.process_frame
	if not is_instance_valid(self) or not is_inside_tree():
		_is_transitioning = false
		return
	if new_scene != null and is_instance_valid(new_scene) and new_scene.has_method("prepare_async_time_sliced"):
		await new_scene.call("prepare_async_time_sliced")
		if not is_instance_valid(self) or not is_inside_tree():
			_is_transitioning = false
			return

	if _bar != null and is_instance_valid(_bar):
		_bar.value = 100.0
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	if _curtain != null and is_instance_valid(_curtain):
		_fade_tween = create_tween()
		_fade_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_fade_tween.tween_property(_curtain, "modulate:a", 0.0, 0.15)
		_fade_tween.tween_callback(func() -> void:
			if is_instance_valid(self):
				visible = false
				_is_transitioning = false
				transition_finished.emit(target_path)
		)
	else:
		visible = false
		_is_transitioning = false
		transition_finished.emit(target_path)
