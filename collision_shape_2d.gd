extends CollisionShape2D

signal hit

func _on_ground_body_entered(_body: Node2D) -> void:
	hit.emit()
