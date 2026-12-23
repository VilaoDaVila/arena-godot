class_name CamadaCeu
extends CamadaCenario
## Céu, lua e estrelas.

var _sky: Texture2D = load("res://assets/sprites/sky.png")

func _draw() -> void:
	draw_rect(Rect2(-60, -60, view.W + 120, view.HOR + 62), Color("#06050a"))
	for o in view.tile_offsets(720.0):
		draw_texture_rect(_sky, Rect2(o, 0, 721, view.HOR), false)
