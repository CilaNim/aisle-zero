class_name EntityVisuals
extends Node3D

var _body_pivot: Node3D
var _torso_pivot: Node3D
var _head_pivot: Node3D
var _eye_array_pivot: Node3D
var _left_eyelid: Node3D
var _right_eyelid: Node3D
var _jaw_pivot: Node3D
var _left_mandible: Node3D
var _right_mandible: Node3D
var _left_arm: Node3D
var _right_arm: Node3D
var _left_forearm: Node3D
var _right_forearm: Node3D
var _left_hand: Node3D
var _right_hand: Node3D
var _left_leg: Node3D
var _right_leg: Node3D
var _left_tendon: MeshInstance3D
var _right_tendon: MeshInstance3D
var _left_trail: Node3D
var _right_trail: Node3D
var _eye_mesh: MeshInstance3D
var _micro_eye_left: MeshInstance3D
var _micro_eye_right: MeshInstance3D
var _eye_light: OmniLight3D
var _eye_spot: SpotLight3D
var _aura_particles: GPUParticles3D
var _lod2_mesh: MeshInstance3D = null
var _lod0_meshes: Array[MeshInstance3D] = []
var _showcase_lod0: bool = false
var _eye_halo_quad: Sprite3D = null
static var _eye_halo_tex: ImageTexture = null

var _gait_phase: float = 0.0
var _breath_time: float = 0.0
var _scare_pose_active: bool = false
var _capture_phase: int = 0
var _trails_allowed: bool = true
var _pulse_energy: float = 0.22
var horror_stage: float = 0.0
var _twitch_timer: float = 2.0
var _twitch_active_timer: float = 0.0
var _twitch_roll_target: float = 0.0
var _twitch_yaw_target: float = 0.0
var _eye_react_timer: float = 0.0
var _eye_react_yaw: float = 0.0
var _stun_pose_active: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_twitch_timer = _rng.randf_range(1.4, 3.8)
	var rig: Node3D = MeshFactory.create_unit_00_rig()
	add_child(rig)
	_body_pivot = rig.find_child("BodyPivot", true, false) as Node3D
	_torso_pivot = rig.find_child("TorsoPivot", true, false) as Node3D
	_head_pivot = rig.find_child("HeadPivot", true, false) as Node3D
	_eye_array_pivot = rig.find_child("EyeArrayPivot", true, false) as Node3D
	_left_eyelid = rig.find_child("LeftEyelidPivot", true, false) as Node3D
	_right_eyelid = rig.find_child("RightEyelidPivot", true, false) as Node3D
	_jaw_pivot = rig.find_child("JawPivot", true, false) as Node3D
	_left_mandible = rig.find_child("LeftMandiblePivot", true, false) as Node3D
	_right_mandible = rig.find_child("RightMandiblePivot", true, false) as Node3D
	_left_arm = rig.find_child("LeftArmPivot", true, false) as Node3D
	_right_arm = rig.find_child("RightArmPivot", true, false) as Node3D
	_left_forearm = rig.find_child("LeftForearmPivot", true, false) as Node3D
	_right_forearm = rig.find_child("RightForearmPivot", true, false) as Node3D
	_left_hand = rig.find_child("LeftHandPivot", true, false) as Node3D
	_right_hand = rig.find_child("RightHandPivot", true, false) as Node3D
	_left_leg = rig.find_child("LeftLegPivot", true, false) as Node3D
	_right_leg = rig.find_child("RightLegPivot", true, false) as Node3D
	_left_tendon = rig.find_child("LeftMouthTendon", true, false) as MeshInstance3D
	_right_tendon = rig.find_child("RightMouthTendon", true, false) as MeshInstance3D
	_left_trail = rig.find_child("LeftClawTrail", true, false) as Node3D
	_right_trail = rig.find_child("RightClawTrail", true, false) as Node3D
	_eye_mesh = rig.find_child("EyeMesh", true, false) as MeshInstance3D
	_micro_eye_left = rig.find_child("MicroEyeLeft", true, false) as MeshInstance3D
	_micro_eye_right = rig.find_child("MicroEyeRight", true, false) as MeshInstance3D
	_eye_light = rig.find_child("EyeLight", true, false) as OmniLight3D
	_eye_spot = rig.find_child("EyeSpotLight", true, false) as SpotLight3D
	_aura_particles = rig.find_child("EntityAuraParticles", true, false) as GPUParticles3D
	_lod2_mesh = rig.find_child("Unit00Lod2Silhouette", true, false) as MeshInstance3D
	_collect_lod0_meshes(rig)
	_build_eye_halo_quad()
	_apply_mobile_lod_ranges()
	_set_trails_emitting(false)


static func _get_eye_halo_texture() -> ImageTexture:
	if _eye_halo_tex != null:
		return _eye_halo_tex
	var sz: int = 32
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var center: Vector2 = Vector2(sz * 0.5, sz * 0.5)
	for y: int in range(sz):
		for x: int in range(sz):
			var d: float = Vector2(x + 0.5, y + 0.5).distance_to(center) / (sz * 0.5)
			var a: float = pow(clampf(1.0 - d, 0.0, 1.0), 2.2)
			img.set_pixel(x, y, Color(1.0, 0.12, 0.10, a * 0.85))
	_eye_halo_tex = ImageTexture.create_from_image(img)
	return _eye_halo_tex


func _build_eye_halo_quad() -> void:
	if _eye_mesh == null:
		return
	_eye_halo_quad = Sprite3D.new()
	_eye_halo_quad.name = "EyeGlowHalo"
	_eye_halo_quad.texture = _get_eye_halo_texture()
	_eye_halo_quad.pixel_size = 0.0075
	_eye_halo_quad.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_eye_halo_quad.no_depth_test = false
	_eye_halo_quad.shaded = false
	_eye_halo_quad.modulate = Color(1.0, 0.25, 0.20, 0.85)
	_eye_halo_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = _get_eye_halo_texture()
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.disable_receive_shadows = true
	_eye_halo_quad.material_override = mat
	_eye_mesh.add_child(_eye_halo_quad)


func _apply_mobile_lod_ranges() -> void:
	if _showcase_lod0:
		return
	var is_mob: bool = GameManager.is_mobile_ui() if GameManager != null else false
	for mi: MeshInstance3D in _lod0_meshes:
		if not is_instance_valid(mi):
			continue
		if is_mob:
			var nm: String = mi.name.to_lower()
			var is_fine: bool = ("tooth" in nm) or ("teeth" in nm) or ("mandible" in nm) or ("cable" in nm) or ("bolt" in nm) or ("tendon" in nm) or ("lens" in nm) or ("claw" in nm)
			mi.visibility_range_end = 8.0 if is_fine else 18.0
		else:
			mi.visibility_range_end = 22.0
	if _lod2_mesh != null and is_instance_valid(_lod2_mesh):
		_lod2_mesh.visibility_range_begin = 18.0 if is_mob else 22.0
		_lod2_mesh.visibility_range_end = 45.0


func _collect_lod0_meshes(node: Node) -> void:
	if node is MeshInstance3D and node.name != "Unit00Lod2Silhouette":
		_lod0_meshes.append(node as MeshInstance3D)
	for ch: Node in node.get_children():
		_collect_lod0_meshes(ch)


func set_showcase_lod0(enabled: bool) -> void:
	_showcase_lod0 = enabled
	if enabled:
		for mi: MeshInstance3D in _lod0_meshes:
			if is_instance_valid(mi):
				mi.visibility_range_end = 0.0
	else:
		_apply_mobile_lod_ranges()
	if _lod2_mesh != null and is_instance_valid(_lod2_mesh):
		_lod2_mesh.visible = not enabled


func set_horror_stage(stage: float) -> void:
	horror_stage = clampf(stage, 0.0, 1.0)
	ProceduralMaterials.set_entity_horror_stage(horror_stage)


func apply_graphics_quality(quality: int) -> void:
	_trails_allowed = quality >= 1
	if not _trails_allowed:
		_set_trails_emitting(false)
	if _aura_particles != null:
		_aura_particles.emitting = quality >= 1
	_apply_mobile_lod_ranges()


func _set_trails_emitting(active: bool) -> void:
	var on: bool = active and _trails_allowed
	if _left_trail != null:
		_left_trail.set("emitting", on)
	if _right_trail != null:
		_right_trail.set("emitting", on)


func _set_micro_eyes(energy: float) -> void:
	for me: MeshInstance3D in [_micro_eye_left, _micro_eye_right]:
		if me != null and me.material_override is StandardMaterial3D:
			var sm: StandardMaterial3D = me.material_override as StandardMaterial3D
			sm.emission_energy_multiplier = energy
			sm.albedo_color = Color("#ff1e1e") if energy > 1.0 else Color("#2a0808")


func _update_mouth_tendons(jaw_rad: float) -> void:
	var stretch: float = 1.0 + clampf(jaw_rad / deg_to_rad(46.0), 0.0, 1.0) * 1.45
	var thin: float = clampf(1.0 / sqrt(stretch), 0.55, 1.0)
	if _left_tendon != null:
		_left_tendon.scale = Vector3(thin, stretch, thin)
	if _right_tendon != null:
		_right_tendon.scale = Vector3(thin, stretch, thin)


func play_scare_pose(active: bool) -> void:
	_scare_pose_active = active
	_capture_phase = 2 if active else 0
	_set_trails_emitting(active)
	ProceduralMaterials.set_entity_pulse_energy(3.6 if active else 0.22)
	if _eye_light != null:
		_eye_light.light_energy = 8.5 if active else 1.85
		_eye_light.omni_range = 9.0 if active else 4.2
	if _eye_spot != null:
		_eye_spot.light_energy = 9.0 if active else 3.4
	_set_micro_eyes(4.5 if active else 0.2)


func play_stun_pose(active: bool) -> void:
	_stun_pose_active = active
	if active:
		_set_trails_emitting(false)
		if _eye_light != null:
			_eye_light.light_energy = 0.35
		if _eye_spot != null:
			_eye_spot.light_energy = 0.25
		_set_micro_eyes(0.1)


func trigger_mimic_twitch() -> void:
	_twitch_roll_target = deg_to_rad(_rng.randf_range(-24.0, 24.0))
	_twitch_yaw_target = deg_to_rad(_rng.randf_range(-16.0, 16.0))
	_twitch_active_timer = 0.42


func trigger_eye_contact_react(player_eye_pos: Vector3) -> void:
	_eye_react_timer = 0.72
	if _head_pivot != null:
		var local_target: Vector3 = to_local(player_eye_pos)
		var yaw: float = atan2(-local_target.x, -local_target.z)
		_eye_react_yaw = clampf(yaw, -0.75, 0.75)
	_twitch_roll_target = deg_to_rad(_rng.randf_range(-20.0, 20.0))
	_twitch_active_timer = 0.35
	ProceduralMaterials.set_entity_pulse_energy(2.8)
	if _eye_light != null:
		_eye_light.light_energy = 6.5
	if _eye_spot != null:
		_eye_spot.light_energy = 8.0
	_set_micro_eyes(3.8)


func play_capture_animation(phase: int) -> void:
	_capture_phase = phase
	_scare_pose_active = phase > 0
	_set_trails_emitting(phase > 0)
	if phase == 0:
		_set_micro_eyes(0.2)
		ProceduralMaterials.set_entity_pulse_energy(0.22)
		if _eye_light != null:
			_eye_light.light_energy = 1.85
			_eye_light.omni_range = 4.2
		if _eye_spot != null:
			_eye_spot.light_energy = 3.4
	elif phase == 1:
		_set_micro_eyes(3.8)
		ProceduralMaterials.set_entity_pulse_energy(2.9)
		if _eye_light != null:
			_eye_light.light_energy = 6.8
			_eye_light.omni_range = 7.0
		if _eye_spot != null:
			_eye_spot.light_energy = 8.5
	elif phase >= 2:
		_set_micro_eyes(5.8)
		ProceduralMaterials.set_entity_pulse_energy(3.6)
		if _eye_light != null:
			_eye_light.light_energy = 9.5
			_eye_light.omni_range = 9.5
		if _eye_spot != null:
			_eye_spot.light_energy = 11.0


func update_animation(delta: float, speed: float, is_chasing: bool, is_alert: bool, look_yaw_offset: float) -> void:
	var state_name: String = "CHASE" if is_chasing else ("ALERT" if is_alert else "PATROL")
	update_animation_state(delta, speed, state_name, look_yaw_offset)


func update_animation_state(delta: float, speed: float, state_name: String, look_yaw_offset: float) -> void:
	if _body_pivot == null or _torso_pivot == null:
		return

	_breath_time += delta

	# Continuous eerie breathing ribcage expansion even when frozen
	var breath_wave: float = sin(_breath_time * 1.85)
	_torso_pivot.scale = Vector3(1.0 + breath_wave * 0.025, 1.0 + breath_wave * 0.016, 1.0 + breath_wave * 0.032)

	# Capture & intro scare poses override locomotion
	if _capture_phase > 0:
		_apply_capture_pose(delta)
		return

	if _stun_pose_active or state_name == "STUNNED":
		var sp: float = 1.0 - exp(-14.0 * delta)
		_torso_pivot.rotation.x = lerpf(_torso_pivot.rotation.x, deg_to_rad(18.0), sp)
		_body_pivot.position.y = lerpf(_body_pivot.position.y, -0.14, sp)
		if _left_arm != null:
			_left_arm.rotation = Vector3(lerpf(_left_arm.rotation.x, -1.65, sp), lerpf(_left_arm.rotation.y, -0.45, sp), 0.0)
		if _right_arm != null:
			_right_arm.rotation = Vector3(lerpf(_right_arm.rotation.x, -1.65, sp), lerpf(_right_arm.rotation.y, 0.45, sp), 0.0)
		if _left_forearm != null:
			_left_forearm.rotation.x = lerpf(_left_forearm.rotation.x, -1.05, sp)
		if _right_forearm != null:
			_right_forearm.rotation.x = lerpf(_right_forearm.rotation.x, -1.05, sp)
		if _left_eyelid != null:
			_left_eyelid.rotation.x = lerpf(_left_eyelid.rotation.x, deg_to_rad(-44.0), sp)
		if _right_eyelid != null:
			_right_eyelid.rotation.x = lerpf(_right_eyelid.rotation.x, deg_to_rad(-44.0), sp)
		if _head_pivot != null:
			_head_pivot.rotation.z = sin(_breath_time * 36.0) * 0.14
		if _eye_light != null:
			_eye_light.light_energy = 0.25 + 1.8 * absf(sin(_breath_time * 28.0))
		return

	# Nervous head twitches (sharper and more frequent at Stage 3+ horror_stage >= 0.44)
	_twitch_timer -= delta
	if _twitch_timer <= 0.0:
		var freq_mult: float = 1.0 - horror_stage * 0.45
		_twitch_timer = _rng.randf_range(1.4 * freq_mult, 3.8 * freq_mult)
		_twitch_active_timer = _rng.randf_range(0.11, 0.24)
		var max_deg: float = (26.0 if (state_name == "CHASE" or state_name == "ALERT") else 18.0) + horror_stage * 10.0
		_twitch_roll_target = deg_to_rad(_rng.randf_range(-max_deg, max_deg))
		_twitch_yaw_target = deg_to_rad(_rng.randf_range(-12.0 - horror_stage * 6.0, 12.0 + horror_stage * 6.0))
	if _twitch_active_timer > 0.0:
		_twitch_active_timer -= delta
	else:
		_twitch_roll_target = 0.0
		_twitch_yaw_target = 0.0

	if _eye_react_timer > 0.0:
		_eye_react_timer -= delta

	var is_chasing: bool = state_name == "CHASE"
	var is_stalk: bool = state_name == "STALK"
	var is_alert: bool = state_name == "ALERT"
	var is_checking_locker: bool = state_name == "CHECK_LOCKER"

	_set_trails_emitting(is_chasing)

	var target_pulse: float = 0.22
	if is_stalk:
		target_pulse = 0.08
	elif is_checking_locker:
		target_pulse = 1.45
	elif is_alert or is_chasing or _eye_react_timer > 0.0:
		target_pulse = 2.8
	_pulse_energy = DeviceParityManager.damp(_pulse_energy, target_pulse, 6.0, delta)
	ProceduralMaterials.set_entity_pulse_energy(_pulse_energy)

	var base_y: float = -0.25 if is_stalk else 0.0
	var move_factor: float = clampf(speed / 3.0, 0.0, 1.9)
	if move_factor > 0.05 and not is_checking_locker:
		var freq: float = 3.8 + move_factor * 3.8
		if is_stalk:
			freq *= 0.70
		_gait_phase += delta * freq
		# Asymmetrical limping gait (right leg heavier than left)
		var step_sin: float = sin(_gait_phase)
		var limp: float = maxf(0.0, -step_sin) * 0.14
		var wobble: float = step_sin + 0.28 * sin(_gait_phase * 2.15)
		var leg_amp: float = (0.26 if is_stalk else 0.39) * move_factor
		var arm_amp: float = (0.18 if is_stalk else 0.34) * move_factor
		if _left_leg != null:
			_left_leg.rotation.x = wobble * leg_amp
		if _right_leg != null:
			_right_leg.rotation.x = -wobble * leg_amp * 1.12
		var arm_raise: float = -0.62 if is_chasing else (-0.28 if is_stalk else 0.0)
		if _left_arm != null:
			_left_arm.rotation.x = -wobble * arm_amp + arm_raise
		if _right_arm != null:
			_right_arm.rotation.x = wobble * arm_amp + arm_raise + limp * 0.35
		# Delayed forearm & claw inertia drag
		var fore_bend: float = -0.58 if is_chasing else (-0.34 if is_stalk else -0.20)
		var d9: float = 1.0 - exp(-9.0 * delta)
		var d8: float = 1.0 - exp(-8.0 * delta)
		var d10: float = 1.0 - exp(-10.0 * delta)
		var d12: float = 1.0 - exp(-12.0 * delta)
		if _left_forearm != null:
			_left_forearm.rotation.x = lerpf(_left_forearm.rotation.x, fore_bend + sin(_gait_phase - 0.5) * 0.12, d9)
		if _right_forearm != null:
			_right_forearm.rotation.x = lerpf(_right_forearm.rotation.x, fore_bend - sin(_gait_phase - 0.5) * 0.12, d9)
		if _left_hand != null:
			_left_hand.rotation.x = lerpf(_left_hand.rotation.x, sin(_gait_phase - 0.85) * 0.18, d8)
		if _right_hand != null:
			_right_hand.rotation.x = lerpf(_right_hand.rotation.x, -sin(_gait_phase - 0.85) * 0.18, d8)
		# Weight transfer + shoulder counter-twist
		var bob_amp: float = 0.032 if is_stalk else 0.075
		_body_pivot.position.y = lerpf(_body_pivot.position.y, base_y + absf(step_sin) * bob_amp * move_factor - limp * 0.32, d12)
		_torso_pivot.rotation.z = lerpf(_torso_pivot.rotation.z, (step_sin * (0.03 if is_stalk else 0.068) - limp * 0.25) * move_factor, d10)
		_torso_pivot.rotation.y = lerpf(_torso_pivot.rotation.y, -step_sin * 0.095 * move_factor, d9)
	elif is_checking_locker:
		# Leaning straight into locker louvers, claws poised cm away, head snapped 38 deg
		var d8c: float = 1.0 - exp(-8.0 * delta)
		var d6c: float = 1.0 - exp(-6.0 * delta)
		if _left_leg != null:
			_left_leg.rotation.x = lerpf(_left_leg.rotation.x, 0.08, d8c)
		if _right_leg != null:
			_right_leg.rotation.x = lerpf(_right_leg.rotation.x, -0.06, d8c)
		if _left_arm != null:
			_left_arm.rotation.x = lerpf(_left_arm.rotation.x, -1.02, d8c)
		if _right_arm != null:
			_right_arm.rotation.x = lerpf(_right_arm.rotation.x, -1.16, d8c)
		if _left_forearm != null:
			_left_forearm.rotation.x = lerpf(_left_forearm.rotation.x, -0.42, d8c)
		if _right_forearm != null:
			_right_forearm.rotation.x = lerpf(_right_forearm.rotation.x, -0.34, d8c)
		_body_pivot.position.y = lerpf(_body_pivot.position.y, -0.06 + breath_wave * 0.015, d6c)
		_torso_pivot.rotation.z = lerpf(_torso_pivot.rotation.z, 0.09, d6c)
		_torso_pivot.rotation.y = lerpf(_torso_pivot.rotation.y, 0.0, d6c)
	else:
		var d8i: float = 1.0 - exp(-8.0 * delta)
		if _left_leg != null:
			_left_leg.rotation.x = lerpf(_left_leg.rotation.x, 0.0, d8i)
		if _right_leg != null:
			_right_leg.rotation.x = lerpf(_right_leg.rotation.x, 0.0, d8i)
		if _left_arm != null:
			_left_arm.rotation.x = lerpf(_left_arm.rotation.x, -0.10 + breath_wave * 0.025, d8i)
		if _right_arm != null:
			_right_arm.rotation.x = lerpf(_right_arm.rotation.x, -0.14 - breath_wave * 0.025, d8i)
		if _left_forearm != null:
			_left_forearm.rotation.x = lerpf(_left_forearm.rotation.x, -0.22, d8i)
		if _right_forearm != null:
			_right_forearm.rotation.x = lerpf(_right_forearm.rotation.x, -0.22, d8i)
		_body_pivot.position.y = lerpf(_body_pivot.position.y, base_y + breath_wave * 0.018, d8i)
		_torso_pivot.rotation.z = lerpf(_torso_pivot.rotation.z, 0.0, d8i)
		_torso_pivot.rotation.y = lerpf(_torso_pivot.rotation.y, 0.0, d8i)

	# State lean on hunched torso (progressive +0 -> +11 deg hunch + Stage 3+ spine shiver)
	var torso_lean: float = deg_to_rad(-12.0)
	if is_chasing or is_alert:
		torso_lean = deg_to_rad(-32.0)
	elif is_stalk:
		torso_lean = deg_to_rad(-24.0)
	elif is_checking_locker:
		torso_lean = deg_to_rad(-28.0)
	var spine_shiver: float = sin(_breath_time * 34.0) * 0.014 * horror_stage if horror_stage >= 0.44 else 0.0
	_torso_pivot.rotation.x = DeviceParityManager.damp(_torso_pivot.rotation.x, torso_lean - deg_to_rad(11.0 * horror_stage) + breath_wave * 0.015 + spine_shiver, 9.0, delta)

	# Head tracking + scanning sway + twitch snaps + 38 deg locker peer
	if _head_pivot != null:
		var scan_sway: float = sin(_breath_time * 0.9) * 0.16 if (state_name == "PATROL" and move_factor <= 0.6) else 0.0
		var target_yaw: float = _eye_react_yaw if _eye_react_timer > 0.0 else (look_yaw_offset + _twitch_yaw_target + scan_sway)
		var target_roll: float = _twitch_roll_target + (deg_to_rad(38.0) if is_checking_locker else 0.0)
		_head_pivot.rotation.y = DeviceParityManager.damp_angle(_head_pivot.rotation.y, target_yaw, 11.0, delta)
		_head_pivot.rotation.z = DeviceParityManager.damp(_head_pivot.rotation.z, target_roll, 18.0 if _twitch_active_timer > 0.0 else 9.0, delta)

	# Jaw animation + eyelids + mandibles (16 -> 38 deg flare scale with horror_stage) + micro-eye darts
	var lid_deg: float = -24.0
	var base_mand_flare: float = lerpf(16.0, 38.0, horror_stage)
	var mand_deg: float = base_mand_flare * 0.25
	var jaw_deg: float = 3.0 + horror_stage * 8.0
	if _eye_react_timer > 0.0:
		lid_deg = 32.0
		mand_deg = maxf(18.0, base_mand_flare * 0.8) + sin(_breath_time * 32.0) * 3.0
		jaw_deg = 36.0 + sin(_breath_time * 26.0) * 6.0
	elif is_chasing:
		lid_deg = 28.0
		mand_deg = base_mand_flare + sin(_breath_time * 24.0) * 3.5
		jaw_deg = 34.0 + sin(_breath_time * 22.0) * 7.5
	elif is_alert:
		lid_deg = 24.0
		mand_deg = base_mand_flare * 0.72 + sin(_breath_time * 18.0) * 3.0
		jaw_deg = 24.0 + sin(_breath_time * 18.0) * 4.0
	elif is_checking_locker:
		lid_deg = 16.0
		mand_deg = base_mand_flare * 0.45 + sin(_breath_time * 14.0) * 2.5
		jaw_deg = 18.0 + sin(_breath_time * 8.0) * 3.0
	elif is_stalk:
		lid_deg = -32.0
		mand_deg = base_mand_flare * 0.30
		jaw_deg = 5.0 + horror_stage * 4.0
	else:
		jaw_deg = 3.0 + horror_stage * 6.0 + breath_wave * 1.6

	if _jaw_pivot != null:
		_jaw_pivot.rotation.x = DeviceParityManager.damp(_jaw_pivot.rotation.x, deg_to_rad(jaw_deg), 12.0, delta)
		_update_mouth_tendons(_jaw_pivot.rotation.x)
	if _left_eyelid != null:
		_left_eyelid.rotation.x = DeviceParityManager.damp(_left_eyelid.rotation.x, deg_to_rad(lid_deg), 16.0, delta)
	if _right_eyelid != null:
		_right_eyelid.rotation.x = DeviceParityManager.damp(_right_eyelid.rotation.x, deg_to_rad(lid_deg), 16.0, delta)
	if _left_mandible != null:
		_left_mandible.rotation.y = DeviceParityManager.damp(_left_mandible.rotation.y, deg_to_rad(-mand_deg), 14.0, delta)
	if _right_mandible != null:
		_right_mandible.rotation.y = DeviceParityManager.damp(_right_mandible.rotation.y, deg_to_rad(mand_deg), 14.0, delta)
	if _eye_array_pivot != null:
		var dart_spd: float = 11.0 if (is_chasing or is_checking_locker) else 2.4
		var dart_amp: float = 0.045 if (is_chasing or _eye_react_timer > 0.0) else 0.025
		_eye_array_pivot.rotation.y = sin(_breath_time * dart_spd) * dart_amp
		_eye_array_pivot.rotation.x = cos(_breath_time * dart_spd * 1.3) * (dart_amp * 0.5)

	# Eye lighting & dead micro-lenses
	var target_omni: float = 1.85
	var target_spot: float = 3.4
	var micro_energy: float = 0.2
	if is_stalk:
		target_omni = 0.65
		target_spot = 1.0
		micro_energy = 0.08
	elif is_chasing:
		target_omni = 5.0
		target_spot = 7.2
		micro_energy = 4.4
	elif is_alert or _eye_react_timer > 0.0:
		target_omni = 4.4
		target_spot = 6.2
		micro_energy = 3.4
	elif is_checking_locker:
		target_omni = 2.9
		target_spot = 4.5
		micro_energy = 1.8

	if _eye_light != null:
		_eye_light.light_energy = DeviceParityManager.damp(_eye_light.light_energy, target_omni, 10.0, delta)
	if _eye_spot != null:
		_eye_spot.light_energy = DeviceParityManager.damp(_eye_spot.light_energy, target_spot, 10.0, delta)
	_set_micro_eyes(micro_energy)


func _apply_capture_pose(delta: float) -> void:
	var spd: float = 1.0 - exp(-18.0 * delta)
	if _capture_phase == 1:
		# Phase 1: lunge forward, claws flared wide across view
		_torso_pivot.rotation.x = lerpf(_torso_pivot.rotation.x, deg_to_rad(-28.0), spd)
		if _left_arm != null:
			_left_arm.rotation = Vector3(lerpf(_left_arm.rotation.x, -1.32, spd), lerpf(_left_arm.rotation.y, 0.58, spd), 0.0)
		if _right_arm != null:
			_right_arm.rotation = Vector3(lerpf(_right_arm.rotation.x, -1.32, spd), lerpf(_right_arm.rotation.y, -0.58, spd), 0.0)
		if _jaw_pivot != null:
			_jaw_pivot.rotation.x = lerpf(_jaw_pivot.rotation.x, deg_to_rad(30.0), spd)
			_update_mouth_tendons(_jaw_pivot.rotation.x)
		if _left_eyelid != null:
			_left_eyelid.rotation.x = lerpf(_left_eyelid.rotation.x, deg_to_rad(34.0), spd)
		if _right_eyelid != null:
			_right_eyelid.rotation.x = lerpf(_right_eyelid.rotation.x, deg_to_rad(34.0), spd)
		if _left_mandible != null:
			_left_mandible.rotation.y = lerpf(_left_mandible.rotation.y, deg_to_rad(-18.0), spd)
		if _right_mandible != null:
			_right_mandible.rotation.y = lerpf(_right_mandible.rotation.y, deg_to_rad(18.0), spd)
	else:
		# Phase 2/3: claws slam inward, jaw snapped wide 48 deg, mandibles flared 28 deg
		_torso_pivot.rotation.x = lerpf(_torso_pivot.rotation.x, deg_to_rad(-20.0), spd)
		if _left_arm != null:
			_left_arm.rotation = Vector3(lerpf(_left_arm.rotation.x, -1.52, spd), lerpf(_left_arm.rotation.y, -0.24, spd), 0.0)
		if _right_arm != null:
			_right_arm.rotation = Vector3(lerpf(_right_arm.rotation.x, -1.52, spd), lerpf(_right_arm.rotation.y, 0.24, spd), 0.0)
		if _left_forearm != null:
			_left_forearm.rotation.x = lerpf(_left_forearm.rotation.x, -0.35, spd)
		if _right_forearm != null:
			_right_forearm.rotation.x = lerpf(_right_forearm.rotation.x, -0.35, spd)
		if _jaw_pivot != null:
			_jaw_pivot.rotation.x = lerpf(_jaw_pivot.rotation.x, deg_to_rad(48.0), spd)
			_update_mouth_tendons(_jaw_pivot.rotation.x)
		if _left_eyelid != null:
			_left_eyelid.rotation.x = lerpf(_left_eyelid.rotation.x, deg_to_rad(36.0), spd)
		if _right_eyelid != null:
			_right_eyelid.rotation.x = lerpf(_right_eyelid.rotation.x, deg_to_rad(36.0), spd)
		if _left_mandible != null:
			_left_mandible.rotation.y = lerpf(_left_mandible.rotation.y, deg_to_rad(-28.0), spd)
		if _right_mandible != null:
			_right_mandible.rotation.y = lerpf(_right_mandible.rotation.y, deg_to_rad(28.0), spd)
		if _head_pivot != null:
			_head_pivot.rotation.y = sin(Time.get_ticks_msec() * 0.045) * 0.09
			_head_pivot.rotation.z = cos(Time.get_ticks_msec() * 0.06) * 0.16
	if _left_leg != null:
		_left_leg.rotation.x = 0.0
	if _right_leg != null:
		_right_leg.rotation.x = 0.0


func get_eye_world_position() -> Vector3:
	if _eye_mesh != null:
		return _eye_mesh.global_position
	return global_position + Vector3(0.0, 2.42, 0.0)
