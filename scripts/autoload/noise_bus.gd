extends Node

signal noise_emitted(position: Vector3, radius: float, intensity: float, source_type: String)


func emit_noise(pos: Vector3, radius: float, intensity: float, source_type: String) -> void:
	noise_emitted.emit(pos, radius, intensity, source_type)
	if NetworkManager.is_online() and not NetworkManager.is_authority():
		_rpc_report_noise.rpc_id(1, pos, radius, intensity, source_type)


@rpc("any_peer", "reliable")
func _rpc_report_noise(pos: Vector3, radius: float, intensity: float, source_type: String) -> void:
	if not multiplayer.is_server():
		return
	noise_emitted.emit(pos, clampf(radius, 0.0, 40.0), clampf(intensity, 0.0, 100.0), source_type)
