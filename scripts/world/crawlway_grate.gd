class_name CrawlwayGrate
extends Area3D

var crawlway_id: String = "crawl_1"
var _cooldown: float = 0.0


func _ready() -> void:
	name = "CrawlwayGrate_" + crawlway_id
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	monitorable = false

	var col: CollisionShape3D = CollisionShape3D.new()
	var bx: BoxShape3D = BoxShape3D.new()
	bx.size = Vector3(1.25, 1.20, 0.90)
	col.shape = bx
	col.position = Vector3(0.0, 0.62, 0.0)
	add_child(col)

	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown = maxf(0.0, _cooldown - delta)


func _on_body_entered(body: Node3D) -> void:
	if _cooldown > 0.0:
		return
	if not body.is_in_group("player"):
		return
	_cooldown = 1.5
	AudioManager.play_sfx_3d("vent_crawl_grate", global_position, 14.0, -2.0, randf_range(0.94, 1.06))
	NoiseBus.emit_noise(global_position, 5.0, 22.0, "vent_grate")
	if body.has_method("is_local_player") and bool(body.call("is_local_player")):
		if GameManager.has_method("note_crawlway_used"):
			GameManager.call("note_crawlway_used")
