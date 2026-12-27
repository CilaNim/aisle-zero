class_name InteractableBase
extends Node3D


func get_prompt_text(_player: Node) -> String:
	return ""


func can_interact(_player: Node) -> bool:
	return true


func interact(_player: Node) -> void:
	return


func interact_hold(_player: Node, _delta: float) -> float:
	return -1.0


func interact_release(_player: Node) -> void:
	return
