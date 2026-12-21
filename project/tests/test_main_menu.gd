extends GutTest

func test_main_menu_title() -> void:
	var scene: PackedScene = load("res://scenes/main_menu.tscn")
	var menu: Control = autofree(scene.instantiate())
	add_child(menu)
	assert_eq(menu.get_title(), "Video Game", "Title label shows game title")
