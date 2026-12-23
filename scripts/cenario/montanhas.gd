class_name CamadaMontanhas
extends CamadaCenario
## Montanhas do horizonte: três cadeias com velocidades diferentes e névoa baixa entre elas.
## Imagens geradas por fonte-cenario/montanhas.py. Cada imagem repete 2 px nas pontas, para não abrir emenda.

const PASTA := "res://assets/sprites/cenario/"
const PAD := 2.0        # pixels repetidos em cada ponta
const BASE := 2.0       # a base fica um pouco abaixo do horizonte
const NEVOA_A := 44.0

var _longe: Texture2D = load(PASTA + "montanhas_longe.png")
var _meio: Texture2D = load(PASTA + "montanhas_meio.png")
var _perto: Texture2D = load(PASTA + "montanhas_perto.png")
var _nevoa: Texture2D = load(PASTA + "nevoa_baixa.png")

func _draw() -> void:
	_cadeia(_longe, 900.0, 116.0, 2.0)
	_banco(900.0, 1, 1.1, 0.0, 1.2, Color(0.34, 0.155, 0.175, 0.8))
	_cadeia(_meio, 1080.0, 92.0, 2.0)
	_banco(1260.0, 2, -1.8, 300.0, 0.9, Color(0.28, 0.125, 0.145, 0.8))
	_cadeia(_perto, 1440.0, 70.0, 2.5, 2)

## Uma cadeia: larg x alt lógicos; esc = pixels da imagem por unidade; linhas = em quantas tiras a imagem foi dobrada.
func _cadeia(tex: Texture2D, larg: float, alt: float, esc: float, linhas: int = 1) -> void:
	var w := larg / linhas
	var y := view.HOR + BASE - alt
	for o: float in view.tile_offsets(larg):
		for i in range(linhas):
			var x := o + i * w
			if x > view.W + 60.0 or x + w < -60.0:
				continue
			var sy := i * (alt * esc + 4.0) + (4.0 if linhas > 1 else 0.0)
			draw_texture_rect_region(tex, Rect2(x, y, w, alt), Rect2(PAD, sy, w * esc, alt * esc), Color.WHITE, false, false)

## Névoa: gira com a câmera (volta = largura de um giro completo, coberta por n imagens) e ainda deriva v px/s.
func _banco(volta: float, n: int, v: float, desloc: float, altura: float, cor: Color) -> void:
	var w := volta / n
	var h := NEVOA_A * altura
	var x := fposmod(-view.cam.ca * volta / TAU + view.now * v + desloc + 60.0, w) - w - 60.0
	while x < view.W + 60.0:
		draw_texture_rect_region(_nevoa, Rect2(x, view.HOR + BASE - h, w, h), Rect2(PAD, 0, 1080, 66), cor, false, false)
		x += w
