extends Control

const TITLE_TEXT: String = "Video Game"

@onready var _title_label: Label = %TitleLabel


func _ready() -> void:
	_title_label.text = TITLE_TEXT


func get_title() -> String:
	return _title_label.text
