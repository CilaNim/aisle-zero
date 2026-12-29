class_name MenuOscilloscope
extends Control

var _samples: PackedFloat32Array = PackedFloat32Array()
var _accum: float = 0.0
var _phase: float = 0.0
var _fault_spike: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(180.0, 28.0)
	_samples.resize(48)
	_samples.fill(0.0)


func set_fault_spike(amount: float) -> void:
	_fault_spike = maxf(_fault_spike, clampf(amount, 0.0, 1.0))


func _process(delta: float) -> void:
	_fault_spike = maxf(0.0, _fault_spike - delta * 3.5)
	_accum += delta
	if _accum < 0.066:  # 15 Hz update
		return
	_accum = 0.0
	_phase += 0.42
	var n: int = _samples.size()
	for i: int in range(n - 1):
		_samples[i] = _samples[i + 1]
	var base: float = sin(_phase * 1.4) * 0.16 + sin(_phase * 4.3) * 0.08
	var noise: float = (randf() * 2.0 - 1.0) * (0.08 + _fault_spike * 0.72)
	var hb: float = 0.0
	var beat_pos: float = fmod(_phase, 5.2)
	if beat_pos > 4.2 and beat_pos < 4.55:
		hb = 0.58 * sin(((beat_pos - 4.2) / 0.35) * PI)
	_samples[n - 1] = clampf(base + noise + hb, -1.0, 1.0)
	queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 10.0 or h < 6.0:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.018, 0.025, 0.036, 0.78), true)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.45, 0.14, 0.12, 0.55), false, 1.0)
	var mid_y: float = h * 0.5
	draw_line(Vector2(0.0, mid_y), Vector2(w, mid_y), Color(0.24, 0.30, 0.36, 0.45), 1.0)
	var pts: PackedVector2Array = PackedVector2Array()
	var n: int = _samples.size()
	pts.resize(n)
	for i: int in range(n):
		var x: float = (float(i) / float(maxi(1, n - 1))) * (w - 4.0) + 2.0
		var y: float = mid_y - _samples[i] * (h * 0.42)
		pts[i] = Vector2(x, y)
	var col: Color = Color(0.95, 0.22, 0.18, 0.95) if _fault_spike > 0.2 else Color(0.85, 0.61, 0.15, 0.88)
	draw_polyline(pts, col, 1.5, true)
