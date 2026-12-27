class_name NoisyFloorHazard
extends Area3D

const HAZARD_RADIUS: float = 1.15
const TRIGGER_COOLDOWN: float = 1.4
const MIN_SPEED: float = 0.6

var _cooldown: float = 0.0
var _player_inside: Node3D = null


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	monitorable = false

	var col: CollisionShape3D = CollisionShape3D.new()
	var cyl: CylinderShape3D = CylinderShape3D.new()
	cyl.radius = HAZARD_RADIUS
	cyl.height = 0.6
	col.shape = cyl
	col.position = Vector3(0.0, 0.3, 0.0)
	add_child(col)

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_inside = body


func _on_body_exited(body: Node3D) -> void:
	if body == _player_inside:
		_player_inside = null


func _physics_process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown = maxf(0.0, _cooldown - delta)
	if _player_inside != null and _cooldown <= 0.0:
		check_trigger_for_player(_player_inside)


func check_trigger_for_player(player: Node3D) -> bool:
	if player == null or _cooldown > 0.0:
		return false
	if bool(player.get("is_crouching")):
		return false
	var speed: float = 0.0
	if player is CharacterBody3D:
		var v: Vector3 = (player as CharacterBody3D).velocity
		speed = Vector2(v.x, v.z).length()
	if speed <= MIN_SPEED:
		return false
	_cooldown = TRIGGER_COOLDOWN
	AudioManager.play_sfx_3d("glass_crunch", global_position, 22.0, 0.5, 1.0)
	NoiseBus.emit_noise(global_position, 14.0, 60.0, "floor_hazard")
	return true
