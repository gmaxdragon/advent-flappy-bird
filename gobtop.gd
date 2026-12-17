extends Area2D

signal hit
signal scored

func get_reach() -> int:
	# Both sprites are mirrored the same distance from the gap center.
	var lower: Sprite2D = $lower
	return floori(lower.position.y + lower.get_rect().end.y * lower.scale.y)

func _on_body_entered(body: Node2D) -> void:
	if body is CharacterBody2D:
		hit.emit()

func _on_score_area_body_entered(body: Node2D) -> void:
	# The trigger is one sleigh length beyond the goblins' trailing edge.
	if body is CharacterBody2D:
		scored.emit()
