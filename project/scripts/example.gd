extends Node

## Example script for gdlint verification.

@export var player_name: String = "Player"

var _health: int = 100
var _max_health: int = 100


func _ready() -> void:
	_reset_health()


func _reset_health() -> void:
	_health = _max_health


func take_damage(amount: int) -> void:
	_health = max(0, _health - amount)
	if _health == 0:
		_on_death()


func _on_death() -> void:
	print("%s has been defeated" % player_name)
