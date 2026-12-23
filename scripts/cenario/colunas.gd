class_name Colunas
extends RefCounted
## Colunas em volta da arena, com as tochas. Desenhadas pelo BattleView, em ordem de profundidade com os personagens.

var _folha := SpriteSheet.new("res://assets/sprites/pillar.png", 96, 220, 48, 210, 0.5, 3)

## v = BattleView (onde desenhar), xf = transformação do quadro, q = [x, y, escala, profundidade] do pé da coluna,
## p = item de Cenario.colunas(), i = índice da coluna.
func desenhar(v: BattleView, xf: Transform2D, q: Array, p: Dictionary, i: int) -> void:
	var fr := 1 + int(v.now * 8.0 + i) % 2 if p["fl"] else 0
	v.draw_set_transform_matrix(xf * Transform2D(0.0, Vector2(q[0], q[1])))
	v.draw_texture_rect_region(_folha.tex, _folha.dst_rect(q[2] * p["h"] / 70.0), _folha.src_rect(fr))
	v.draw_set_transform_matrix(xf)
