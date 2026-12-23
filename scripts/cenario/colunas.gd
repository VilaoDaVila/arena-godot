class_name Colunas
extends RefCounted
## Colunas em volta da arena, com as tochas. Desenhadas pelo BattleView, em ordem de profundidade com os personagens.
## Tudo sai de um atlas só (fonte-cenario/colunas.py), para o desenho inteiro caber em um lote.

const RES := 2.5                  # pixels do atlas por unidade do mundo
const CEL := Vector2(200, 400)    # célula da coluna, em pixels
const PE := Vector2(40, 148)      # pé da coluna na célula, em unidades
const CHAMA := Vector2(130, 160)
const PE_CHAMA := Vector2(26, 56)
const BOCA := 126.0               # altura do braseiro, em unidades
const TAMANHO := 0.92
const BRILHO := Rect2(1048, 408, 128, 128)
const SOMBRA := Rect2(1192, 408, 128, 64)
const FAISCA := Rect2(1192, 488, 24, 24)

# tipo de cada coluna: nas pares (com tocha) 0 a 2, nas ímpares (ruínas) 6 a 9
const TIPO: Array[int] = [0, 6, 1, 7, 2, 9, 0, 8, 2, 6, 1, 9, 0, 7]
const LUZ := 3                    # a camada de luz quente fica 3 células depois da coluna com tocha

var _tex := CanvasTexture.new()

func _init() -> void:
	_tex.diffuse_texture = load("res://assets/sprites/cenario/colunas.png")
	_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # a coluna aparece bem menor que a imagem

## v = BattleView (onde desenhar), xf = transformação do quadro, q = [x, y, escala, profundidade] do pé da coluna,
## p = item de Cenario.colunas(), i = índice da coluna.
func desenhar(v: BattleView, xf: Transform2D, q: Array, p: Dictionary, i: int) -> void:
	# a altura varia inteira e a grossura só a metade, para nenhuma ficar fina
	var h: float = p["h"] / 70.0
	var e := Vector2(0.5 + 0.5 * h, h) * float(q[2]) * TAMANHO
	var vira: bool = i % 4 == 1   # metade das ruínas é espelhada, para não repetir
	var base := xf * Transform2D(0.0, Vector2(q[0], q[1]))
	v.draw_set_transform_matrix(base * Transform2D(0.0, Vector2(-e.x if vira else e.x, e.y), 0.0, Vector2.ZERO))
	v.draw_texture_rect_region(_tex, Rect2(-40, -9, 80, 18), SOMBRA, Color(1, 1, 1, 0.6))
	var dst := Rect2(-PE, CEL / RES)
	var tipo: int = TIPO[i % TIPO.size()]
	if not p["fl"]:
		v.draw_texture_rect_region(_tex, dst, Rect2(Vector2(tipo * CEL.x, 0), CEL))
		v.draw_set_transform_matrix(xf)
		return

	var luz := Cenario.tremula(i, v.now)
	var forca := (luz - 0.75) * 4.0   # 0 a 1
	_brilho(v, Vector2(0, -BOCA - 12.0), 92.0 * luz, Color(1.0, 0.42, 0.12, 0.44 * luz))   # atrás da coluna
	v.draw_texture_rect_region(_tex, dst, Rect2(Vector2(tipo * CEL.x, 0), CEL))
	v.draw_texture_rect_region(_tex, dst, Rect2(Vector2((tipo + LUZ) * CEL.x, 0), CEL), Color(1, 1, 1, 0.45 + 0.5 * forca))

	# chama: 8 quadros, com ritmo e começo próprios de cada tocha
	var fr := int(v.now * (9.0 + i % 3) + i * 3) % 8
	v.draw_set_transform_matrix(base * Transform2D(0.0, Vector2(e.x, e.y) * (0.86 + 0.1 * forca), 0.0, Vector2(0, -BOCA * e.y)))
	v.draw_texture_rect_region(_tex, Rect2(-PE_CHAMA, CHAMA / RES), Rect2(Vector2(fr * CHAMA.x, CEL.y), CHAMA), Color(0.95, 0.91, 0.88))
	_brilho(v, Vector2(0, -14), 34.0, Color(1.0, 0.72, 0.3, 0.28 * luz))
	for n in range(3):   # faíscas: sobem, balançam e apagam
		var s := v.now * (0.42 + 0.07 * n) + i * 0.37 + n * 0.33
		var u := fposmod(s, 1.0)
		var lado := fposmod(floorf(s) * 0.618 + n * 0.4 + i * 0.23, 1.0) - 0.5
		var pos := Vector2(lado * 18.0 + sin(u * 7.0 + n * 2.0 + i) * 4.0 * u, -26.0 - 44.0 * u)
		var r := 2.6 * (1.0 - 0.6 * u)
		v.draw_texture_rect_region(_tex, Rect2(pos - Vector2(r, r), Vector2(r, r) * 2.0), FAISCA, Color(1.0, 0.75 - 0.35 * u, 0.3 - 0.2 * u, minf(1.0, (1.0 - u) * 1.8)))
	v.draw_set_transform_matrix(xf)

func _brilho(v: BattleView, c: Vector2, r: float, cor: Color) -> void:
	v.draw_texture_rect_region(_tex, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), BRILHO, cor)
