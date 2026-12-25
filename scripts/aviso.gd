class_name Aviso
extends CanvasLayer
## Aviso de arte provisória, logo depois do carregamento (24/12/2026, pedido do usuário). Só apresentação.
## Cobre a tela por TEMPO s, some em FADE s e se apaga sozinho. Um toque (ou tecla) pula, sem valer para o menu atrás.
## Também avisa do envio das lutas (Telemetria, 25/12/2026): se tirar o aviso quando a arte definitiva entrar, mude essa parte de lugar.

const TEMPO := 5.0  # 25/12/2026 (era 3): entrou o texto do envio das lutas
const FADE := 0.4
const TITULO := "ATENÇÃO"
const TEXTO := "Jogo em alfa.\n\nAs artes e músicas são provisórias e serão trocadas pelas definitivas."
const DADOS := "O resultado das suas lutas é enviado, sem nome nem contato, para eu ver quais inimigos estão fortes ou fracos demais e equilibrar o jogo. Dá para desligar em OPÇÕES, na pausa."
const W := 360.0
const H := 640.0

var _falta := TEMPO + FADE
var _tela: ColorRect

func _ready() -> void:
	layer = 20  # por cima dos menus
	_tela = ColorRect.new()
	_tela.color = UIStyle.INK
	_tela.size = Vector2(W, H)
	_tela.mouse_filter = Control.MOUSE_FILTER_STOP
	_tela.theme = UIStyle.build_theme()
	add_child(_tela)
	_texto(TITULO, "title", 32, UIStyle.GOLD, 208.0, 44.0)
	_texto(TEXTO, "body", 19, UIStyle.BONE, 276.0, 170.0)
	if TelemetriaConfig.URL != "":
		_texto(DADOS, "body", 14, UIStyle.BONE, 480.0, 120.0)

func _texto(t: String, fonte: String, tamanho: int, cor: Color, y: float, altura: float) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", UIStyle.font(fonte))
	l.add_theme_font_size_override("font_size", tamanho)
	l.add_theme_color_override("font_color", cor)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.position = Vector2(36.0, y)
	l.size = Vector2(W - 72.0, altura)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tela.add_child(l)

## Começa a sumir já.
func pular() -> void:
	_falta = minf(_falta, FADE)

func _process(delta: float) -> void:
	_falta -= minf(delta, 0.1)  # o quadro longo do carregamento não encurta o aviso
	_tela.modulate.a = clampf(_falta / FADE, 0.0, 1.0)
	if _falta <= 0.0:
		queue_free()
