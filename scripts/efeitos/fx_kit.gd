class_name FxKit
extends RefCounted
## Desenho dos efeitos: junta triângulos com cor por vértice e manda tudo numa chamada só (soltar()).
## Leve no celular e sem falha de triangulação. Pontos em tela, sem a inclinação da câmera (o BattleView já a aplica).
## Quem usa não precisa chamar soltar(): Efeitos chama no fim de cada passe.

const SUAVE := 0.45  # franja transparente das bordas, em unidades da tela base (360x640)

var view: BattleView
var _p := PackedVector2Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()
var triangulos := 0  # do quadro atual (para medir)

func _init(v: BattleView) -> void:
	view = v

func soltar() -> void:
	if _i.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(view.get_canvas_item(), _i, _p, _c)
	triangulos += _i.size() / 3
	_p = PackedVector2Array()
	_c = PackedColorArray()
	_i = PackedInt32Array()

# ---------- projeção ----------
## Ponto do mundo (chão x,y e altura z) na tela. Dentro da arena sempre está na frente da câmera.
## Mesma conta de FakeCam.project(), sem criar uma lista por ponto (é chamada centenas de vezes por quadro).
func tela(p: Vector2, z: float = 0.0) -> Vector2:
	var cam := view.cam
	var dx := p.x - cam._cx0
	var dy := p.y - cam._cy0
	var d := dx * cam._fx0 + dy * cam._fy0
	if d < 8.0:
		return Vector2(-9999, -9999)
	var k := FakeCam.FOC / d
	return Vector2(FakeCam.CX + (dy * cam._fx0 - dx * cam._fy0) * k, FakeCam.HOR + (FakeCam.CH - z) * k)

## Escala da perspectiva naquele ponto (tamanho no mundo x escala = tamanho na tela).
func escala(p: Vector2) -> float:
	var d := prof(p)
	return FakeCam.FOC / d if d >= 8.0 else 0.0

## Distância até a câmera (maior = mais ao fundo).
func prof(p: Vector2) -> float:
	var cam := view.cam
	return (p.x - cam._cx0) * cam._fx0 + (p.y - cam._cy0) * cam._fy0

func polar(ang: float, r: float) -> Vector2:
	return FakeCam.world_pos(ang, r)

# ---------- formas (em tela) ----------
func tri(a: Vector2, b: Vector2, c: Vector2, ca: Color, cb: Color, cc: Color) -> void:
	var n := _p.size()
	_p.append(a); _p.append(b); _p.append(c)
	_c.append(ca); _c.append(cb); _c.append(cc)
	_i.append(n); _i.append(n + 1); _i.append(n + 2)

func quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	var n := _p.size()
	_p.append(a); _p.append(b); _p.append(c); _p.append(d)
	_c.append(ca); _c.append(cb); _c.append(cc); _c.append(cd)
	_i.append(n); _i.append(n + 1); _i.append(n + 2)
	_i.append(n); _i.append(n + 2); _i.append(n + 3)

## Faixa entre duas linhas com o mesmo número de pontos (setores, paredes, crescentes, anéis).
func faixa(a: PackedVector2Array, b: PackedVector2Array, ca: Color, cb: Color) -> void:
	var n := _p.size()
	var m := mini(a.size(), b.size())
	for k in range(m):
		_p.append(a[k]); _p.append(b[k])
		_c.append(ca); _c.append(cb)
		if k > 0:
			var q := n + k * 2
			_i.append(q - 2); _i.append(q - 1); _i.append(q + 1)
			_i.append(q - 2); _i.append(q + 1); _i.append(q)

## Igual à faixa, com uma cor por ponto em cada lado.
func faixa_cores(a: PackedVector2Array, b: PackedVector2Array, ca: PackedColorArray, cb: PackedColorArray) -> void:
	var n := _p.size()
	var m := mini(a.size(), b.size())
	for k in range(m):
		_p.append(a[k]); _p.append(b[k])
		_c.append(ca[k]); _c.append(cb[k])
		if k > 0:
			var q := n + k * 2
			_i.append(q - 2); _i.append(q - 1); _i.append(q + 1)
			_i.append(q - 2); _i.append(q + 1); _i.append(q)

## Polígono em leque a partir do centro c. Serve para formas "estreladas" vistas de c (lascas, nuvens, estrelas).
func leque(c: Vector2, pts: PackedVector2Array, cor_centro: Color, cor_borda: Color) -> void:
	var n := _p.size()
	var m := pts.size()
	_p.append(c); _c.append(cor_centro)
	for k in range(m):
		_p.append(pts[k]); _c.append(cor_borda)
		_i.append(n); _i.append(n + 1 + k); _i.append(n + 1 + (k + 1) % m)

func disco(c: Vector2, rx: float, ry: float, lados: int, cor_centro: Color, cor_borda: Color) -> void:
	var pts := PackedVector2Array()
	for k in range(lados):
		var t := k * TAU / lados
		pts.append(c + Vector2(cos(t) * rx, sin(t) * ry))
	leque(c, pts, cor_centro, cor_borda)

## Linha grossa com borda suave. Se larg_fim >= 0 a largura vai de larg (início) a larg_fim (fim).
func linha(pts: PackedVector2Array, larg: float, cor: Color, fechada: bool = false, larg_fim: float = -1.0) -> void:
	var m := pts.size()
	if m < 2:
		return
	var a0 := PackedVector2Array(); var a1 := PackedVector2Array()
	var b0 := PackedVector2Array(); var b1 := PackedVector2Array()
	var total := m + (1 if fechada else 0)
	for k in range(total):
		var j := k % m
		var ant := pts[(j - 1 + m) % m] if fechada or j > 0 else pts[j]
		var pro := pts[(j + 1) % m] if fechada or j < m - 1 else pts[j]
		var d := (pro - ant).normalized()
		var nn := Vector2(-d.y, d.x)
		var w := (larg if larg_fim < 0.0 else lerpf(larg, larg_fim, float(k) / (total - 1))) * 0.5
		a1.append(pts[j] + nn * (w + SUAVE)); a0.append(pts[j] + nn * w)
		b0.append(pts[j] - nn * w); b1.append(pts[j] - nn * (w + SUAVE))
	var z := Color(cor, 0.0)
	faixa(a1, a0, z, cor)
	faixa(a0, b0, cor, cor)
	faixa(b0, b1, cor, z)

# ---------- curvas no chão ----------
## Arco no chão (ou na altura z) projetado, com centro no mundo (padrão: centro da arena).
func arco(r: float, a0: float, a1: float, n: int, z: float = 0.0, c: Vector2 = Vector2(FakeCam.CX, FakeCam.CY)) -> PackedVector2Array:
	var o := PackedVector2Array()
	o.resize(n + 1)
	var cam := view.cam
	var fx := cam._fx0
	var fy := cam._fy0
	var cx := c.x - cam._cx0
	var cy := c.y - cam._cy0
	var passo := (a1 - a0) / n
	for k in range(n + 1):
		var t := a0 + passo * k
		var dx := cx + cos(t) * r
		var dy := cy + sin(t) * r
		var e := FakeCam.FOC / maxf(8.0, dx * fx + dy * fy)
		o[k] = Vector2(FakeCam.CX + (dy * fx - dx * fy) * e, FakeCam.HOR + (FakeCam.CH - z) * e)
	return o

# ---------- acaso que não treme ----------
## Número de 0 a 1 fixo para (semente, i): use no lugar de randf() dentro do desenho.
static func acaso(semente: int, i: int) -> float:
	var x := (semente * 374761393 + i * 668265263) & 0x7fffffff
	x = ((x ^ (x >> 13)) * 1274126177) & 0x7fffffff
	return float((x ^ (x >> 16)) & 0xffff) / 65535.0
