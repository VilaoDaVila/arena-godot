class_name CamadaMontanhas
extends CamadaCenario
## Montanhas do horizonte, em camadas com velocidades diferentes.

var _ridge1: Texture2D = load("res://assets/sprites/ridge1.png")
var _ridge2: Texture2D = load("res://assets/sprites/ridge2.png")

func _draw() -> void:
	for o in view.tile_offsets(1080.0):
		draw_texture_rect(_ridge1, Rect2(o, view.HOR + 2 - 80, 1081, 80), false)
	for o in view.tile_offsets(1440.0):
		draw_texture_rect(_ridge2, Rect2(o, view.HOR + 2 - 80, 1441, 80), false)
