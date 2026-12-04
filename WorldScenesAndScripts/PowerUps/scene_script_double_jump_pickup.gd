extends Area2D

@export var powerup_id: String = "powerup_double_jump"


func _ready() -> void:
	if SaveManager.has_powerup(powerup_id):
		queue_free()
		return
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	SaveManager.unlock_powerup(powerup_id)
	SaveManager.add_unlock_flag("unlock_double_jump")
	body.grant_double_jump()
	SFXManager.play("pickup")
	queue_free()
