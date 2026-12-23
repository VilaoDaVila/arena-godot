class_name CamadaChao
extends CamadaCenario
## Chão: o terreno fora da arena, o círculo da arena e a névoa do horizonte.

func _draw() -> void:
	var W := view.W
	var H := view.H
	var HOR := view.HOR
	draw_rect(Rect2(-60, HOR, W + 120, H - HOR + 60), Color("#0a0809"))
	var ar := GameConfig.ARENA_RADIUS
	var pr := GameConfig.ORBIT_RADIUS
	_poly(view._arc(ar, 0, TAU, 80), Color("#1b1715"))
	_poly(view._arc(150, 0, TAU, 56), Color("#211d1a"))
	_poly(view._arc(80, 0, TAU, 36), Color("#29241f"))
	for i in range(12):
		_line([view._pos(i * TAU / 12.0, 82.0), view._pos(i * TAU / 12.0, ar)], Color(0.59, 0.49, 0.27, 0.16), 1.0)
	_line(view._arc(pr, 0, TAU, 80), Color(0.59, 0.49, 0.27, 0.2), 1.0)
	_line(view._arc(ar, 0, TAU, 80), Color("#7a6733"), 3.0)
	for i in range(12):  # névoa no horizonte
		draw_rect(Rect2(-60, HOR + i * 5.0, W + 120, 5.0), Color(0.227, 0.082, 0.086, 0.55 * (1.0 - i / 12.0)))

func _poly(pts: Array, color: Color) -> void:
	var p := view._pts(pts)
	if p.size() >= 3:
		draw_colored_polygon(p, color)

func _line(pts: Array, color: Color, width: float) -> void:
	var p := view._pts(pts)
	if p.size() >= 2:
		draw_polyline(p, color, width)
