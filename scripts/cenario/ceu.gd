class_name CamadaCeu
extends CamadaCenario
## Céu, lua e estrelas. As nuvens que derivam na frente da lua são um nó filho (ceu_nuvens.gd), com shader próprio.
## As imagens saem de fonte-cenario/ceu.py.

const NuvensCeu := preload("res://scripts/cenario/ceu_nuvens.gd")

const VOLTA := 720.0  # largura do céu: uma volta inteira da câmera
const SOBRA := 60.0   # a tela inclina e treme
const LUA := Vector2(420, 150)  # centro da lua no céu
const LUA_LADO := 68.0
## Estrelas que cintilam: x, y e tamanho. Impressas por ceu.py, que foge das nuvens pintadas e da lua.
const ESTRELAS: Array[Vector3] = [
	Vector3(26, 107, 5.8), Vector3(65, 148, 3.6), Vector3(67, 102, 6.8), Vector3(121, 134, 4.1), Vector3(137, 179, 3.5), Vector3(196, 184, 4.5),
	Vector3(206, 130, 3.6), Vector3(222, 200, 6.6), Vector3(231, 172, 4.3), Vector3(243, 132, 4.3), Vector3(261, 191, 8.3), Vector3(284, 98, 4.6),
	Vector3(314, 105, 4.2), Vector3(338, 132, 3.5), Vector3(365, 148, 4.5), Vector3(485, 144, 8.0), Vector3(507, 115, 7.4), Vector3(549, 109, 4.5),
	Vector3(562, 157, 3.8), Vector3(573, 108, 4.2), Vector3(597, 101, 3.8), Vector3(634, 180, 4.6), Vector3(656, 130, 7.6), Vector3(669, 179, 6.6),
	Vector3(691, 189, 4.4), Vector3(705, 106, 6.2),
]
const CORES: Array[Color] = [Color("#e9e1f5"), Color("#f3dfb6"), Color("#cfc8ee")]

var _ceu: Texture2D = load("res://assets/sprites/cenario/ceu_fundo.png")
var _lua: Texture2D = load("res://assets/sprites/cenario/ceu_lua.png")
var _estrela: Texture2D = load("res://assets/sprites/cenario/ceu_estrela.png")
var _nuvens: Node2D

func _init(v: BattleView) -> void:
	super(v)
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED  # o céu dá a volta sozinho, sem emenda
	_nuvens = NuvensCeu.new(v)
	add_child(_nuvens)

func atualizar(xf: Transform2D) -> void:
	super(xf)
	_nuvens.atualizar(_na_tela(LUA.x, 100.0), LUA.y)

func _draw() -> void:
	var larg := view.W + SOBRA * 2.0
	draw_rect(Rect2(-SOBRA, -SOBRA, larg, SOBRA + 1.0), Color("#07050c"))
	var k := _ceu.get_width() / VOLTA
	draw_texture_rect_region(_ceu, Rect2(-SOBRA, 0, larg, view.HOR), Rect2((_giro() - SOBRA) * k, 0, larg * k, _ceu.get_height()))
	for i in range(ESTRELAS.size()):
		var e := ESTRELAS[i]
		var x := _na_tela(e.x, 10.0)
		if x < view.W + SOBRA:
			# cada uma no seu ritmo; passa a maior parte do tempo apagada e abre de vez em quando
			var b := 0.5 + 0.5 * sin(view.now * (0.7 + 0.13 * (i % 7)) + i * 2.4)
			b *= b
			var c := CORES[i % 3]
			c.a = 0.25 + 0.6 * b
			var l := e.z * (0.7 + 0.5 * b)
			draw_texture_rect(_estrela, Rect2(x - l * 0.5, e.y - l * 0.5, l, l), false, c)
	var lx := _na_tela(LUA.x, LUA_LADO)
	if lx < view.W + SOBRA + LUA_LADO:
		draw_texture_rect(_lua, Rect2(lx - LUA_LADO * 0.5, LUA.y - LUA_LADO * 0.5, LUA_LADO, LUA_LADO), false)

## Quanto o céu já andou, em pixels, com a câmera neste ângulo.
func _giro() -> float:
	return fposmod(view.cam.ca * VOLTA / TAU, VOLTA)

## Onde um ponto x do céu cai na tela (a cópia mais à esquerda que ainda pode aparecer).
func _na_tela(x: float, raio: float) -> float:
	return fposmod(x - _giro() + SOBRA + raio, VOLTA) - SOBRA - raio
