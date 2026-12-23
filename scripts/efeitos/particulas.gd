class_name Particulas
extends RefCounted
## Partículas dos efeitos, em coordenadas do mundo (x, y no chão e z de altura). Teto em EfeitosConfig.MAX_PARTICULAS.

var fx: Efeitos
var lista: Array = []
var _por_passe: Array = [[], [], []]

func _init(e: Efeitos) -> void:
	fx = e

func limpar() -> void:
	lista.clear()
	_por_passe = [[], [], []]

## Cria uma partícula. forma: "faisca", "lasca", "brasa", "gota", "fumaca", "grao", "osso", "folha", "losango".
## op (opcional): "vida" s, "tam" no mundo, "peso" gravidade (negativa sobe), "tema" {nucleo, corpo, borda}, "arrasto".
func soltar(forma: String, p: Vector2, z: float, v: Vector2, vz: float, op: Dictionary = {}) -> void:
	if lista.size() >= EfeitosConfig.MAX_PARTICULAS:
		return
	lista.append({"forma": forma, "p": p, "z": z, "v": v, "vz": vz, "a": 0.0, "vida": op.get("vida", 0.5),
		"tam": op.get("tam", 4.0), "peso": op.get("peso", 260.0), "arrasto": op.get("arrasto", 1.5),
		"tema": op.get("tema", fx.tema()), "giro": randf() * TAU, "vg": randf_range(-9.0, 9.0), "sem": randi() & 0xffff})

func tick(dt: float) -> void:
	for q in lista:
		q["a"] += dt
		q["vz"] -= q["peso"] * dt
		q["v"] *= maxf(0.0, 1.0 - q["arrasto"] * dt)
		q["p"] += q["v"] * dt
		q["z"] += q["vz"] * dt
		q["giro"] += q["vg"] * dt
		if q["z"] < 0.0:  # quica uma vez, fraco
			q["z"] = 0.0
			q["vz"] = absf(q["vz"]) * 0.3
			q["v"] *= 0.5
	lista = lista.filter(func(q): return q["a"] < q["vida"])

func desenhar(passe: int) -> void:
	if passe == 0:  # sempre o primeiro do quadro: projeta uma vez e separa por profundidade
		_por_passe = [[], [], []]
		for q in lista:
			var pj: Variant = fx.view.cam.project(q["p"].x, q["p"].y, q["z"])
			if pj == null or pj[0] < -40.0 or pj[0] > 400.0:
				continue
			q["proj"] = pj
			_por_passe[0 if pj[3] > fx._d_inimigo else (1 if pj[3] > fx._d_jogador else 2)].append(q)
	for q in _por_passe[passe]:
		_uma(q)

# ---------- desenho ----------
## Poeira neutra, para usar em op["tema"] de uma "fumaca".
const POEIRA := {"nucleo": Color("#cdbca2"), "corpo": Color("#94806c"), "borda": Color("#4a3a2e"), "forma": "fumaca"}

# Formas de raio 1, viradas para +x. As convexas são cheias em leque a partir do 1º ponto.
static var LASCAS: Array[PackedVector2Array] = [
	PackedVector2Array([Vector2(1.1, 0.1), Vector2(0.1, 0.75), Vector2(-0.95, 0.25), Vector2(-0.3, -0.7)]),
	PackedVector2Array([Vector2(1.0, -0.2), Vector2(0.45, 0.7), Vector2(-0.6, 0.65), Vector2(-1.0, -0.2), Vector2(0.1, -0.8)]),
	PackedVector2Array([Vector2(0.95, 0.15), Vector2(0.35, 0.8), Vector2(-0.55, 0.75), Vector2(-0.95, 0.0), Vector2(-0.4, -0.75), Vector2(0.55, -0.65)]),
]
static var GOTA := PackedVector2Array([Vector2(-1.7, 0), Vector2(-0.3, -0.6), Vector2(0.35, -0.7), Vector2(0.9, 0), Vector2(0.35, 0.7), Vector2(-0.3, 0.6)])
static var AGULHA := PackedVector2Array([Vector2(-1, 0), Vector2(0.45, -1), Vector2(1, 0), Vector2(0.45, 1)])
static var LOSANGO := PackedVector2Array([Vector2(1.25, 0), Vector2(0, 0.7), Vector2(-1.25, 0), Vector2(0, -0.7)])
static var BOLA := PackedVector2Array([Vector2(1, 0), Vector2(0.62, 0.78), Vector2(-0.22, 0.97), Vector2(-0.9, 0.43), Vector2(-0.9, -0.43), Vector2(-0.22, -0.97), Vector2(0.62, -0.78)])
## Bola mais redonda, para nuvens grandes na tela.
static var BOLA_G := _redonda(14)
static var OSSO := PackedVector2Array([Vector2(1.7, 0.1), Vector2(-0.6, 0.27), Vector2(-0.95, 0.62), Vector2(-1.45, 0.5),
	Vector2(-1.2, 0), Vector2(-1.45, -0.5), Vector2(-0.95, -0.62), Vector2(-0.6, -0.27)])

static func _redonda(n: int) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in range(n):
		o.append(Vector2.from_angle(i * TAU / n))
	return o

## Contorno das formas sólidas.
static func contorno(tema: Dictionary) -> Color:
	return (tema["borda"] as Color).darkened(0.4)

## Posiciona uma forma de raio 1: rot, meia medida em x e em y.
static func _xf(c: Vector2, rot: float, rx: float, ry: float) -> Transform2D:
	var d := Vector2(cos(rot), sin(rot))
	return Transform2D(d * rx, Vector2(-d.y, d.x) * ry, c)

## Polígono convexo de uma cor só (n - 2 triângulos).
func _cheio(pts: PackedVector2Array, cor: Color) -> void:
	var k := fx.kit
	var n := k._p.size()
	k._p.append_array(pts)
	for i in range(pts.size()):
		k._c.append(cor)
	for i in range(2, pts.size()):
		k._i.append(n)
		k._i.append(n + i - 1)
		k._i.append(n + i)

func _uma(q: Dictionary) -> void:
	var t: Dictionary = q["tema"]
	var pj: Array = q["proj"]
	var u: float = q["a"] / q["vida"]
	var c := Vector2(pj[0], pj[1])
	var cheio: float = q["tam"] * pj[2]
	if cheio < 0.4:
		return
	var r := maxf(0.5, cheio * (1.0 - u * u * u))  # fica inteira e encolhe só no fim
	var w := clampf(cheio * 0.16, 0.7, 1.8)       # contorno
	var g: float = q["giro"]
	var s: int = q["sem"]
	match q["forma"]:
		"faisca":
			var v := _na_tela(q, c, pj)
			var comp := r * (0.7 + minf(2.2, v.length() * 0.012 / maxf(0.3, pj[2])))
			_cheio(_xf(c, v.angle(), comp, r * 0.34) * AGULHA, t["corpo"])
			_cheio(_xf(c + v.normalized() * comp * 0.18, v.angle(), comp * 0.72, r * 0.17) * AGULHA, t["nucleo"])
		"lasca":
			_lasca(c, g, r, w, u, LASCAS[s % 3], t)
		"brasa":
			var viva := r * (0.88 + 0.16 * sin(q["a"] * 26.0 + s))
			var f := GOTA.duplicate()
			f[0] = Vector2(-1.9, 0.55 * sin(q["a"] * 17.0 + s))  # a ponta da chama balança
			_cheio(_xf(c, PI / 2.0, viva, viva * 0.95) * f, t["borda"])
			_cheio(_xf(c + Vector2(0, viva * 0.08), PI / 2.0, viva * 0.76, viva * 0.7) * f, t["corpo"])
			_cheio(_xf(c + Vector2(0, viva * 0.22), PI / 2.0, viva * 0.42, viva * 0.4) * f, t["nucleo"])
		"gota":
			var v := _na_tela(q, c, pj)
			var a := v.angle()
			var est := 1.0 + minf(0.9, v.length() * 0.004 / maxf(0.3, pj[2]))  # quanto mais rápida, mais comprida
			_cheio(_xf(c, a, r * est + w, r / sqrt(est) + w) * GOTA, contorno(t))
			_cheio(_xf(c, a, r * est, r / sqrt(est)) * GOTA, t["corpo"])
			_cheio(_xf(c + Vector2(-0.1, -0.28) * r, a, r * 0.38, r * 0.2) * LOSANGO, t["nucleo"])
		"fumaca":
			_fumaca(c, cheio, w, u, s, g * 0.12, t)
		"grao":
			_cheio(_xf(c, g, r + 0.6, r + 0.6) * LOSANGO, contorno(t))
			_cheio(_xf(c, g, r, r) * LOSANGO, t["nucleo"] if s % 3 == 0 else t["corpo"])
		"osso":
			var k := fx.kit
			var xf := _xf(c, g, r, r)
			var meio := xf * Vector2(-0.95, 0.0)
			var fora := contorno(t)
			k.leque(meio, _xf(c, g, r + w * 0.8, r + w * 1.7) * OSSO, fora, fora)
			k.leque(meio, xf * OSSO, t["corpo"], t["corpo"])
			var claro := Vector2(0, -r * 0.1)  # luz sempre vem de cima
			k.tri(xf * Vector2(1.4, 0.0) + claro, xf * Vector2(-0.9, 0.16) + claro, xf * Vector2(-0.9, -0.16) + claro, t["nucleo"], t["nucleo"], t["nucleo"])
		"folha":
			_folha(c, g, r, w, 1.2 + 2.6 * u, t)
		_:  # losango: cristal em facetas, com reflexo que pisca
			var xl := _xf(c, g * 0.35 + PI / 2.0, r, r)
			_cheio(_xf(c, g * 0.35 + PI / 2.0, r + w, r + w * 1.3) * LOSANGO, t["borda"])
			var p := xl * LOSANGO
			var k2 := fx.kit
			k2.tri(p[0], p[1], p[2], t["corpo"], t["corpo"], t["corpo"])
			k2.tri(p[0], p[2], p[3], t["nucleo"], t["nucleo"], t["nucleo"])
			var b := r * (0.55 + 0.6 * absf(sin(q["a"] * 11.0 + s)))
			_cheio(_xf(c, 0.0, b, b * 0.16) * LOSANGO, t["nucleo"])
			_cheio(_xf(c, PI / 2.0, b, b * 0.16) * LOSANGO, t["nucleo"])

## Velocidade da partícula vista na tela.
func _na_tela(q: Dictionary, c: Vector2, pj: Array) -> Vector2:
	var p: Vector2 = q["p"] + q["v"] * 0.02
	var o: Variant = fx.view.cam.project(p.x, p.y, q["z"] + q["vz"] * 0.02)
	if o == null:
		return Vector2(0, -pj[2])
	return (Vector2(o[0], o[1]) - c) * 50.0

## Caco com contorno, corpo e uma faceta clara. No fim racha em dois.
func _lasca(c: Vector2, g: float, r: float, w: float, u: float, f: PackedVector2Array, t: Dictionary) -> void:
	if u > 0.68:
		var lado := Vector2(cos(g), sin(g)) * r * (u - 0.55) * 2.2
		for d: Vector2 in [lado, -lado]:
			_cheio(_xf(c + d, g + d.x, r * 0.6 + w, r * 0.6 + w) * LASCAS[0], contorno(t))
			_cheio(_xf(c + d, g + d.x, r * 0.6, r * 0.6) * LASCAS[0], t["corpo"])
		return
	_cheio(_xf(c, g, r + w, r + w) * f, contorno(t))
	var p := _xf(c, g, r, r) * f
	_cheio(p, t["corpo"])
	# a faceta clara é a metade virada para cima
	var m := p.size()
	var alto := 0
	for i in range(1, m):
		if p[i].y < p[alto].y:
			alto = i
	var dentro := c + (c - p[alto]) * 0.12
	var n: Color = t["nucleo"]
	fx.kit.tri(p[alto], p[(alto + 1) % m].lerp(p[alto], 0.15), dentro, n, n, n)
	fx.kit.tri(p[alto], dentro, p[(alto + m - 1) % m].lerp(p[alto], 0.45), n, n, n)

## Nuvem cartum de bolhas: cresce rápido e some uma bolha de cada vez, sem ficar transparente.
func _fumaca(c: Vector2, tam: float, w: float, u: float, s: int, g: float, t: Dictionary) -> void:
	var r := tam * (0.5 + 0.6 * minf(1.0, u * 3.2))
	var cc: Color = t["corpo"]
	var luz := cc.lightened(0.2).lerp(t["nucleo"], 0.15)
	var cf := contorno(t)
	var bola := BOLA_G if tam > 9.0 else BOLA
	var bolhas: Array[Vector3] = []  # x, y, raio
	for i in range(4 if tam > 10.0 else 3):  # pequena na tela: uma bolha a menos
		var vida := clampf((1.0 - u) * 3.2 - 1.5 * FxKit.acaso(s, i), 0.0, 1.0)
		if vida <= 0.05:
			continue
		var d := Vector2.from_angle(g + (i + 1) * TAU / 3.0) * r * (0.0 if i == 0 else 0.62 + 0.3 * u)
		bolhas.append(Vector3(c.x + d.x, c.y + d.y * 0.7, r * (0.68 if i == 0 else 0.42 + 0.22 * FxKit.acaso(s, i + 9)) * vida))
	for b in bolhas:
		_cheio(Transform2D(g + b.x * 0.1, Vector2.ONE * (b.z + w), 0.0, Vector2(b.x, b.y)) * bola, cf)
	for b in bolhas:
		_cheio(Transform2D(g + b.x * 0.1, Vector2.ONE * b.z, 0.0, Vector2(b.x, b.y)) * bola, cc)
	if not bolhas.is_empty():
		var b := bolhas[0]
		_cheio(Transform2D(0.0, Vector2(0.62, 0.5) * b.z, 0.0, Vector2(b.x - b.z * 0.24, b.y - b.z * 0.32)) * bola, luz)

## Gancho que vai enrolando ("curva" em radianos ao longo da folha).
func _folha(c: Vector2, g: float, r: float, w: float, curva: float, t: Dictionary) -> void:
	var fa := PackedVector2Array(); var fb := PackedVector2Array()
	var da := PackedVector2Array(); var db := PackedVector2Array()
	var a := g
	var p := c - Vector2(cos(g + curva * 0.5), sin(g + curva * 0.5)) * r * 0.9
	for i in range(5):
		var d := Vector2(cos(a), sin(a))
		var nn := Vector2(-d.y, d.x)
		var l: float = r * [0.12, 0.42, 0.46, 0.28, 0.02][i]
		var po := p + d * w * (-1.0 if i == 0 else (1.4 if i == 4 else 0.0))
		fa.append(po + nn * (l + w)); fb.append(po - nn * (l + w))
		da.append(p + nn * l); db.append(p - nn * l)
		p += d * r * 0.55
		a += curva / 4.0
	var cf := contorno(t)
	fx.kit.faixa(fa, fb, cf, cf)
	fx.kit.faixa(da, db, t["corpo"], t["corpo"].lerp(t["nucleo"], 0.75))
