class_name SafeAreaMargin
extends MarginContainer

static var simulated_insets: Vector4i = Vector4i.ZERO

var _base_left: int = 0
var _base_top: int = 0
var _base_right: int = 0
var _base_bottom: int = 0
var _captured_base: bool = false


func _ready() -> void:
	_capture_base_margins()
	if get_viewport() != null and not get_viewport().size_changed.is_connected(apply_safe_area):
		get_viewport().size_changed.connect(apply_safe_area)
	apply_safe_area()


func _capture_base_margins() -> void:
	if _captured_base:
		return
	_captured_base = true
	_base_left = get_theme_constant("margin_left")
	_base_top = get_theme_constant("margin_top")
	_base_right = get_theme_constant("margin_right")
	_base_bottom = get_theme_constant("margin_bottom")


func get_applied_insets() -> Vector4i:
	return Vector4i(
		get_theme_constant("margin_left") - _base_left,
		get_theme_constant("margin_top") - _base_top,
		get_theme_constant("margin_right") - _base_right,
		get_theme_constant("margin_bottom") - _base_bottom
	)


static func wrap_control(parent: Node, target: Control) -> SafeAreaMargin:
	if parent == null or target == null:
		return null
	var existing: SafeAreaMargin = target.get_parent() as SafeAreaMargin
	if existing != null:
		return existing
	var sam: SafeAreaMargin = SafeAreaMargin.new()
	sam.name = "SafeAreaMargin"
	sam.set_anchors_preset(Control.PRESET_FULL_RECT)
	sam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var idx: int = target.get_index()
	parent.remove_child(target)
	sam.add_child(target)
	parent.add_child(sam)
	parent.move_child(sam, idx)
	sam.apply_safe_area()
	return sam


func apply_safe_area() -> void:
	_capture_base_margins()
	var inset_l: int = 0
	var inset_t: int = 0
	var inset_r: int = 0
	var inset_b: int = 0

	if simulated_insets != Vector4i.ZERO:
		inset_l = maxi(0, simulated_insets.x)
		inset_t = maxi(0, simulated_insets.y)
		inset_r = maxi(0, simulated_insets.z)
		inset_b = maxi(0, simulated_insets.w)
	elif DisplayServer.get_name() != "headless":
		var win_sz: Vector2i = DisplayServer.window_get_size()
		var safe: Rect2i = DisplayServer.get_display_safe_area()
		var vp: Viewport = get_viewport()
		var vp_sz: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(1920.0, 1080.0)
		if win_sz.x > 0 and win_sz.y > 0 and safe.size.x > 0 and safe.size.y > 0:
			var sx: float = vp_sz.x / float(win_sz.x)
			var sy: float = vp_sz.y / float(win_sz.y)
			inset_l = maxi(0, int(round(float(safe.position.x) * sx)))
			inset_t = maxi(0, int(round(float(safe.position.y) * sy)))
			inset_r = maxi(0, int(round(float(win_sz.x - safe.end.x) * sx)))
			inset_b = maxi(0, int(round(float(win_sz.y - safe.end.y) * sy)))

	add_theme_constant_override("margin_left", _base_left + inset_l)
	add_theme_constant_override("margin_top", _base_top + inset_t)
	add_theme_constant_override("margin_right", _base_right + inset_r)
	add_theme_constant_override("margin_bottom", _base_bottom + inset_b)
