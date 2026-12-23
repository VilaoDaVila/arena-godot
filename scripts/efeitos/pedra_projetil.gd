class_name PedraProjetil
extends RefCounted
## O que cada inimigo arremessa no golpe "pedra" (kind "orb"). Só desenho, em tela.
## c = centro, r = raio em tela, g = giro, dir = direção do voo na tela, t = tema do inimigo, s = semente, tempo = s.

const DE_MATERIAL := {"aco": "maca", "pedra": "rocha", "brasa": "fogo", "lava": "lava", "cinza": "cinza", "areia": "rocha",
	"sangue": "sangue", "osso": "cranio", "musgo": "semente", "veneno": "semente", "espirito": "cristal", "arcano": "cristal",
	"eclipse": "eclipse", "oco": "lanca", "real": "coroa"}
const OURO := {"nucleo": Color("#fff0b8"), "corpo": Color("#f0b23c"), "borda": Color("#7a4312")}

static var ROCHA := PackedVector2Array([Vector2(1.0, 0.1), Vector2(0.62, 0.72), Vector2(-0.1, 0.98), Vector2(-0.78, 0.6),
	Vector2(-1.0, -0.12), Vector2(-0.55, -0.82), Vector2(0.2, -0.95), Vector2(0.85, -0.55)])
static var CRISTAL := PackedVector2Array([Vector2(1.5, 0), Vector2(0.55, 0.62), Vector2(-0.75, 0.55), Vector2(-1.3, 0),
	Vector2(-0.75, -0.55), Vector2(0.55, -0.62)])
static var CRANIO := PackedVector2Array([Vector2(-0.95, -0.25), Vector2(-0.6, -0.88), Vector2(0.0, -1.05), Vector2(0.6, -0.88),
	Vector2(0.95, -0.25), Vector2(0.78, 0.35), Vector2(0.5, 0.45), Vector2(0.46, 0.95), Vector2(-0.46, 0.95),
	Vector2(-0.5, 0.45), Vector2(-0.78, 0.35)])
static var COROA := PackedVector2Array([Vector2(-0.85, 0.7), Vector2(-1.15, -0.6), Vector2(-0.52, -0.08), Vector2(0.0, -1.0),
	Vector2(0.52, -0.08), Vector2(1.15, -0.6), Vector2(0.85, 0.7)])
static var LANCA := PackedVector2Array([Vector2(2.3, 0), Vector2(0.9, 0.52), Vector2(0.65, 0.16), Vector2(-2.0, 0.13),
	Vector2(-2.0, -0.13), Vector2(0.65, -0.16), Vector2(0.9, -0.52)])

static func desenhar(k: FxKit, material: String, c: Vector2, r: float, g: float, dir: float, t: Dictionary, s: int, tempo: float) -> void:
	var w := clampf(r * 0.16, 1.0, 2.6)
	var fora := Particulas.contorno(t)
	var nu: Color = t["nucleo"]
	var co: Color = t["corpo"]
	var bo: Color = t["borda"]
	match DE_MATERIAL.get(material, "rocha"):
		"rocha":
			_rocha(k, c, r, g, w, fora, bo.lerp(co, 0.45), co, nu)
		"lava":
			_rocha(k, c, r, g, w, fora, bo, bo.lightened(0.16), bo.lightened(0.36))
			var x := Particulas._xf(c, g, r, r)
			var meio := x * Vector2(0.05, 0.05)
			for i in range(3):  # rachaduras acesas saindo de um miolo
				var a := i * TAU / 3.0 + 0.5
				var p := x * (Vector2(cos(a), sin(a)) * 0.9)
				var j := x * (Vector2(cos(a + 0.35), sin(a + 0.35)) * 0.45)
				k.linha(PackedVector2Array([meio, j, p]), r * 0.3, co, false, r * 0.1)
			k.disco(meio, r * 0.3, r * 0.3, 7, nu, nu)
		"maca":
			for i in range(8):  # espinhos de aço em volta da bola
				var d := Vector2.from_angle(g + i * TAU / 8.0)
				var n := Vector2(-d.y, d.x)
				k.tri(c + d * (r * 1.42 + w * 1.6), c + d * r * 0.6 + n * (r * 0.3 + w), c + d * r * 0.6 - n * (r * 0.3 + w), fora, fora, fora)
				k.tri(c + d * r * 1.42, c + d * r * 0.6 + n * r * 0.3, c + d * r * 0.6, nu, co, co)
				k.tri(c + d * r * 1.42, c + d * r * 0.6, c + d * r * 0.6 - n * r * 0.3, bo, bo, bo)
			_bola(k, c, r * 0.84, w, fora, bo, co, nu)
		"fogo":
			_chama(k, c, r * 1.35 + w, dir, tempo, s, bo)
			_chama(k, c, r * 1.18, dir, tempo, s, co)
			_chama(k, c + Vector2.from_angle(dir) * r * 0.14, r * 0.72, dir, tempo + 0.4, s, nu)
			k.disco(c + Vector2.from_angle(dir) * r * 0.3, r * 0.34, r * 0.34, 8, Color.WHITE, Color("#fff8d8"))
		"cinza":
			# nuvem dura de cinza com miolo aceso
			var f := PackedVector2Array(); var b := PackedVector2Array()
			for i in range(14):
				var a := g * 0.6 + i * TAU / 14.0
				var x := r * (1.08 if i % 2 == 0 else 0.9) * (0.94 + 0.16 * FxKit.acaso(s, i / 2))
				f.append(c + Vector2.from_angle(a) * (x + w)); b.append(c + Vector2.from_angle(a) * x)
			k.leque(c, f, fora, fora)
			k.leque(c, b, bo, bo.lerp(co, 0.35))
			k.disco(c + Vector2(-0.26, -0.34) * r, r * 0.56, r * 0.46, 8, co, co)
			var br := 0.9 + 0.1 * sin(tempo * 30.0)
			k.disco(c + Vector2(0.08, 0.12) * r, r * 0.6 * br, r * 0.52 * br, 6, Color("#ff6a1a"), Color("#ff6a1a"))
			k.disco(c + Vector2(0.08, 0.12) * r, r * 0.34 * br, r * 0.3 * br, 6, Color("#fff1cf"), nu)
		"sangue":  # bolha que treme, com cauda grossa e gotas soltas
			var x := Particulas._xf(c, dir, r * (1.0 + 0.1 * sin(tempo * 24.0)), r * (1.0 - 0.1 * sin(tempo * 24.0)))
			for q: Vector3 in [Vector3(-1.75, 0.3, 0.2), Vector3(-1.45, -0.5, 0.15)]:
				k.disco(x * Vector2(q.x, q.y), r * q.z + w, r * q.z + w, 7, fora, fora)
				k.disco(x * Vector2(q.x, q.y), r * q.z, r * q.z, 7, co, co)
			var f := PackedVector2Array(); var b := PackedVector2Array()
			for i in range(16):
				var a := i * TAU / 16.0
				var p := Vector2(cos(a), sin(a)) * (1.0 + 0.06 * sin(a * 3.0 + tempo * 20.0))
				if i == 8:
					p.x = -1.7
				elif i == 7 or i == 9:
					p = Vector2(-1.05, 0.32 if i == 7 else -0.32)
				b.append(x * p)
				f.append(x * p + (x * p - c).normalized() * w)
			k.leque(c, f, fora, fora)
			k.leque(c, b, bo.lerp(co, 0.4), bo.lerp(co, 0.4))
			k.disco(c + Vector2(-0.1, -0.12) * r, r * 0.76, r * 0.74, 12, co, co)
			k.disco(c + Vector2(-0.32, -0.38) * r, r * 0.3, r * 0.18, 8, nu, nu)
		"cranio":
			var x := Particulas._xf(c, sin(tempo * 9.0) * 0.45, r * 1.12, r * 1.12)
			var xw := Particulas._xf(c, sin(tempo * 9.0) * 0.45, r * 1.12 + w, r * 1.12 + w)
			k.leque(c, xw * CRANIO, fora, fora)
			k.leque(x * Vector2(0, -0.2), x * CRANIO, nu, co)
			for l: float in [-1.0, 1.0]:
				k.disco(x * Vector2(0.4 * l, -0.12), r * 0.32, r * 0.36, 7, Color("#ff7a2a"), fora)
				k.tri(x * Vector2(0.17 * l, 0.6), x * Vector2(0.23 * l, 0.95), x * Vector2(0.11 * l, 0.95), fora, fora, fora)
			k.tri(x * Vector2(0, 0.18), x * Vector2(0.13, 0.42), x * Vector2(-0.13, 0.42), fora, fora, fora)
		"semente":
			for i in range(7):  # espinhos curvos
				var d := Vector2.from_angle(g + i * TAU / 7.0)
				var n := Vector2(-d.y, d.x)
				var b := c + d * r * 0.6
				var ponta := c + d * r * 1.4 + n * r * 0.38
				k.tri(ponta + (ponta - c).normalized() * w * 1.7, b + n * (r * 0.32 + w), b - n * (r * 0.3 + w), fora, fora, fora)
				k.tri(ponta, b + n * r * 0.3, b - n * r * 0.28, nu, nu, co)
			_bola(k, c, r * 0.86, w, fora, bo.lerp(co, 0.3), co, nu)
			for i in range(3):  # sulcos da casca
				var a := g + i * TAU / 3.0
				k.linha(PackedVector2Array([c + Vector2.from_angle(a) * r * 0.12, c + Vector2.from_angle(a + 0.5) * r * 0.45,
					c + Vector2.from_angle(a + 0.6) * r * 0.78]), r * 0.13, bo)
		"cristal":
			var x := Particulas._xf(c, g * 0.5, r * 1.05, r * 1.15)
			k.leque(c, Particulas._xf(c, g * 0.5, r * 1.05 + w * 1.2, r * 1.15 + w * 1.4) * CRISTAL, bo.darkened(0.25), bo.darkened(0.25))
			var p := x * CRISTAL
			var m1 := x * Vector2(0.5, 0)
			var m2 := x * Vector2(-0.7, 0)
			k.quad(p[0], p[1], p[2], p[3], co, bo.lerp(co, 0.6), bo.lerp(co, 0.4), co)
			k.quad(p[0], p[3], p[4], p[5], nu, co, nu, nu)
			k.quad(p[0], m1, m2, p[5], nu, Color.WHITE, nu, nu)
			k.linha(PackedVector2Array([p[1], m1, m2, p[2]]), r * 0.08, nu)
		"eclipse":
			for i in range(12):  # coroa solar dourada, igual à cabeça do Arauto
				var d := Vector2.from_angle(g * 0.5 + i * TAU / 12.0)
				var n := Vector2(-d.y, d.x) * r * 0.24
				var comp := r * (1.62 if i % 2 == 0 else 1.28)
				k.tri(c + d * (comp + w * 1.4), c + d * r * 0.7 + n * 1.35, c + d * r * 0.7 - n * 1.35, bo, bo, bo)
				k.tri(c + d * comp, c + d * r * 0.7 + n, c + d * r * 0.7 - n, nu, Color("#f0a53a"), Color("#f0a53a"))
			k.disco(c, r + 0.4, r + 0.4, 16, nu, nu)
			k.disco(c, r * 0.84, r * 0.84, 16, Color("#0d0618"), bo)
			k.disco(c + Vector2(-0.3, -0.34) * r, r * 0.26, r * 0.15, 7, co, co)
		"lanca":
			var x := Particulas._xf(c, dir, r * 0.95, r * 1.1)
			var m := x * Vector2(0.9, 0)
			k.leque(m, Particulas._xf(c, dir, r * 0.95 + w * 0.7, r * 1.1 + w * 2.4) * LANCA, fora, fora)
			k.leque(m, x * LANCA, co, co)
			k.tri(x * Vector2(2.2, 0), x * Vector2(0.9, -0.42), m, nu, nu, nu)
		"coroa":
			var x := Particulas._xf(c, sin(tempo * 8.0) * 0.6, r * 1.15, r * 1.15)
			var xw := Particulas._xf(c, sin(tempo * 8.0) * 0.6, r * 1.15 + w, r * 1.15 + w)
			var cf := bo.darkened(0.45)
			var base := x * Vector2(0, 0.3)
			var ou: Color = OURO["corpo"]
			var cl: Color = OURO["nucleo"]
			for px: float in [-1.15, 0.0, 1.15]:  # bolas nas pontas
				var pp := x * Vector2(px, -1.05 if px == 0.0 else -0.66)
				k.disco(pp, r * 0.2 + w, r * 0.2 + w, 7, cf, cf)
			k.leque(base, xw * COROA, cf, cf)
			k.leque(base, x * COROA, cl, ou)
			for px: float in [-1.15, 0.0, 1.15]:
				var pp := x * Vector2(px, -1.05 if px == 0.0 else -0.66)
				k.disco(pp, r * 0.2, r * 0.2, 6, cl, cl)
			var e: Color = OURO["borda"]
			k.quad(x * Vector2(-0.86, 0.7), x * Vector2(-0.93, 0.36), x * Vector2(0.93, 0.36), x * Vector2(0.86, 0.7), e, e, e, e)
			k.disco(x * Vector2(0, 0.12), r * 0.24, r * 0.3, 6, Color("#ff9a7a"), co)
			k.disco(x * Vector2(-0.6, 0.53), r * 0.12, r * 0.12, 5, co, co)
			k.disco(x * Vector2(0.6, 0.53), r * 0.12, r * 0.12, 5, co, co)

static func _rocha(k: FxKit, c: Vector2, r: float, g: float, w: float, fora: Color, sombra: Color, corpo: Color, luz: Color) -> void:
	k.leque(c, Particulas._xf(c, g, r + w, r + w) * ROCHA, fora, fora)
	var p := Particulas._xf(c, g, r, r) * ROCHA
	k.leque(c, p, sombra, sombra)
	# planos da pedra: cada lado recebe luz conforme aponta para cima e para a esquerda
	var dentro := Particulas._xf(c + Vector2(-0.1, -0.12) * r, g, r * 0.62, r * 0.62) * ROCHA
	for i in range(8):
		var j := (i + 1) % 8
		var n := ((p[i] + p[j]) * 0.5 - c).normalized().dot(Vector2(-0.5, -0.86))
		if n > 0.15:
			var cor := luz if n > 0.72 else corpo
			k.quad(p[i], p[j], dentro[j], dentro[i], cor, cor, cor, cor)
	k.leque(c, dentro, corpo, corpo)

static func _bola(k: FxKit, c: Vector2, r: float, w: float, fora: Color, sombra: Color, corpo: Color, luz: Color) -> void:
	k.disco(c, r + w, r + w, 14, fora, fora)
	k.disco(c, r, r, 14, sombra, sombra)
	k.disco(c + Vector2(-0.12, -0.14) * r, r * 0.8, r * 0.78, 12, corpo, corpo)
	k.disco(c + Vector2(-0.32, -0.4) * r, r * 0.3, r * 0.2, 7, luz, luz)

## Bola de fogo: redonda na frente e com línguas para trás do voo.
static func _chama(k: FxKit, c: Vector2, r: float, dir: float, tempo: float, s: int, cor: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(14):
		var a := i * TAU / 14.0
		var tras := maxf(0.0, -cos(a))
		var x := r * 0.82
		if i % 2 == 1:
			x += r * tras * (0.75 + 0.35 * sin(tempo * 31.0 + i * 2.1 + s))
		pts.append(c + Vector2.from_angle(dir + a) * x)
	k.leque(c, pts, cor, cor)
