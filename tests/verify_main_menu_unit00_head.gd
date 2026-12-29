extends SceneTree

var passed: int = 0
var failed: int = 0


func _check(cond: bool, label: String) -> void:
	if cond:
		passed += 1
		print("PASS: ", label)
	else:
		failed += 1
		printerr("FAIL: ", label)


func _init() -> void:
	call_deferred("_run")


func _flat_dir(from_p: Vector3, to_p: Vector3) -> Vector3:
	var v: Vector3 = Vector3(to_p.x - from_p.x, 0.0, to_p.z - from_p.z)
	if v.length_squared() < 0.000001:
		return Vector3.ZERO
	return v.normalized()


func _run() -> void:
	print("=== AISLE ZERO v5.4.1 MAINMENU UNIT-00 HEAD ORIENTATION MATH TEST ===")
	var mm_scene: PackedScene = load("res://scenes/main_menu.tscn") as PackedScene
	var mm: Node = mm_scene.instantiate()
	root.add_child(mm)
	await process_frame
	await process_frame

	var cam: Camera3D = mm.find_child("BgCamera", true, false) as Camera3D
	var rig: Node3D = mm.find_child("ApparitionUnit00", true, false) as Node3D
	var torso: Node3D = rig.find_child("TorsoPivot", true, false) as Node3D if rig != null else null
	var head: Node3D = rig.find_child("HeadPivot", true, false) as Node3D if rig != null else null
	var eyes: Node3D = rig.find_child("EyeArrayPivot", true, false) as Node3D if rig != null else null
	_check(cam != null and rig != null and torso != null and head != null and eyes != null, "Found BgCamera, ApparitionUnit00, TorsoPivot, HeadPivot, EyeArrayPivot")
	if cam == null or rig == null or torso == null or head == null or eyes == null:
		mm.queue_free()
		quit(1)
		return

	# Verify resting rig alignment (geometry forward matches torso forward)
	var rest_head_c: Vector3 = head.to_global(Vector3(0.0, 0.222, 0.0))
	var rest_face: Vector3 = _flat_dir(rest_head_c, eyes.global_position)
	var rest_torso: Vector3 = _flat_dir(torso.to_global(Vector3(0.0, 0.55, 0.17)), torso.to_global(Vector3(0.0, 0.55, -0.18)))
	_check(rest_face.dot(rest_torso) > 0.99, "Rig base geometry aligned: dot(face, torso)=%.4f" % rest_face.dot(rest_torso))

	# Force start at Phase 0 t=0
	mm.set("_apparition_state", 0)
	mm.set("_menu_patrol_phase_t", 0.0)

	var dt: float = 0.25
	var p0_min_ft: float = 2.0
	var p0_min_fc: float = 2.0
	var p0_ticks: int = 0
	var p1_min_ft: float = 2.0
	var p1_min_yaw: float = 10.0
	var p1_max_yaw: float = -10.0
	var p1_stare_min_fc: float = 2.0
	var p1_stare_ticks: int = 0
	var p1_ticks: int = 0
	var p2_min_ft: float = 2.0
	var p2_retreat_back_min: float = 2.0
	var p2_ticks: int = 0

	var guard: int = 0
	while guard < 120:
		guard += 1
		var phase_before: int = int(mm.get("_apparition_state"))
		mm.call("_update_apparition", dt)
		var phase: int = int(mm.get("_apparition_state"))
		var phase_t: float = float(mm.get("_menu_patrol_phase_t"))
		if phase == 0 and phase_before == 2:
			break # Completed full cycle 0 -> 1 -> 2 -> 0

		var head_c: Vector3 = head.to_global(Vector3(0.0, 0.222, 0.0))
		var face_dir: Vector3 = _flat_dir(head_c, eyes.global_position)
		var spine_w: Vector3 = torso.to_global(Vector3(0.0, 0.55, 0.17))
		var chest_w: Vector3 = torso.to_global(Vector3(0.0, 0.55, -0.18))
		var torso_dir: Vector3 = _flat_dir(spine_w, chest_w)
		var cam_dir: Vector3 = _flat_dir(head_c, cam.global_position)
		var d_ft: float = face_dir.dot(torso_dir)
		var d_fc: float = face_dir.dot(cam_dir)

		if phase == 0:
			p0_ticks += 1
			p0_min_ft = minf(p0_min_ft, d_ft)
			p0_min_fc = minf(p0_min_fc, d_fc)
		elif phase == 1:
			p1_ticks += 1
			p1_min_ft = minf(p1_min_ft, d_ft)
			p1_min_yaw = minf(p1_min_yaw, head.rotation.y)
			p1_max_yaw = maxf(p1_max_yaw, head.rotation.y)
			var sp: float = clampf(phase_t / 5.0, 0.0, 1.0)
			if sp >= 0.68 and sp <= 0.86:
				p1_stare_ticks += 1
				p1_stare_min_fc = minf(p1_stare_min_fc, d_fc)
		elif phase == 2:
			p2_ticks += 1
			p2_min_ft = minf(p2_min_ft, d_ft)
			var rp: float = clampf(phase_t / 6.0, 0.0, 1.0)
			if rp > 0.35:
				p2_retreat_back_min = minf(p2_retreat_back_min, torso_dir.dot(Vector3(0.0, 0.0, -1.0)))

	print("METRICS: p0_ticks=%d p0_min_ft=%.4f p0_min_fc=%.4f" % [p0_ticks, p0_min_ft, p0_min_fc])
	print("METRICS: p1_ticks=%d p1_min_ft=%.4f p1_min_yaw=%.3f p1_max_yaw=%.3f p1_stare_ticks=%d p1_stare_min_fc=%.4f" % [p1_ticks, p1_min_ft, p1_min_yaw, p1_max_yaw, p1_stare_ticks, p1_stare_min_fc])
	print("METRICS: p2_ticks=%d p2_min_ft=%.4f p2_retreat_back_min=%.4f" % [p2_ticks, p2_min_ft, p2_retreat_back_min])

	_check(p0_ticks >= 15 and p0_min_ft > 0.85, "Phase 0 walk: dot(face, torso) > 0.85 (min=%.4f)" % p0_min_ft)
	_check(p0_min_fc > 0.75, "Phase 0 walk: dot(face, camera) > 0.75 (min=%.4f)" % p0_min_fc)
	_check(p1_ticks >= 15 and p1_min_ft > 0.45, "Phase 1 search: dot(face, torso) > 0.45 (min=%.4f)" % p1_min_ft)
	_check(p1_min_yaw < -0.5 and p1_max_yaw > 0.5, "Phase 1 search sweeps both left and right (min=%.3f, max=%.3f)" % [p1_min_yaw, p1_max_yaw])
	_check(p1_stare_ticks >= 1 and p1_stare_min_fc > 0.75, "Phase 1 camera stare: dot(face, camera) > 0.75 (min=%.4f)" % p1_stare_min_fc)
	_check(p2_ticks >= 15 and p2_min_ft > 0.85, "Phase 2 retreat: dot(face, torso) > 0.85 (min=%.4f)" % p2_min_ft)
	_check(p2_retreat_back_min > 0.90, "Phase 2 retreat faces -Z away from camera (min=%.4f)" % p2_retreat_back_min)

	mm.queue_free()
	await process_frame
	print("SUMMARY: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
