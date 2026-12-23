class_name EstadoFormas
extends RefCounted
## Formas cartum dos efeitos de estado, sempre em 3 tons (borda escura, corpo, núcleo claro) e em pixels de tela.
## t = tema {"nucleo", "corpo", "borda"}. Só monta triângulos no FxKit; não guarda nada.

const OURO := {"nucleo": Color("#fffbe0"), "corpo": Color("#ffcf4a"), "borda": Color("#a8560f")}
const LARANJA := {"nucleo": Color("#fff3a8"), "corpo": Color("#ffb01f"), "borda": Color("#d9480f")}
const ACERTO := {"nucleo": Color("#ffffff"), "corpo": Color("#ffdf8f"), "borda": Color("#a8481a")}
const AZUL := {"nucleo": Color("#f6fdff"), "corpo": Color("#a9e2ff"), "borda": Color("#3f7fc4")}
const CARMIM := {"nucleo": Color("#ff9a86"), "corpo": Color("#dd1f3a"), "borda": Color("#43060f")}
const VERDE := {"nucleo": Color("#eaffc4"), "corpo": Color("#62d957"), "borda": Color("#17502a")}
const POEIRA := {"nucleo": Color("#a8977c"), "corpo": Color("#7a6b58"), "borda": Color("#2b2420")}
const FUMACA := {"nucleo": Color("#a88374"), "corpo": Color("#6b5250"), "borda": Color("#241719")}
const FOGO := {"nucleo": Color("#fff2b0"), "corpo": Color("#ff8a1f"), "borda": Color("#9c2410")}

var kit: FxKit

func _init(k: FxKit) -> void:
	kit = k

## Tema com menos opacidade.
static func fraco(t: Dictionary, a: float) -> Dictionary:
	return {"nucleo": Color(t["nucleo"], a), "corpo": Color(t["corpo"], a), "borda": Color(t["borda"], a)}

## Sobe rápido (até o quarto inicial) e depois cai até 0.
static func pico(u: float) -> float:
	return clampf(u * 4.0, 0.0, 1.0) * (1.0 - smoothstep(0.35, 1.0, u))

func _estrela(c: Vector2, n: int, r: float, dentro: float, rot: float, cor: Color, sem: int) -> void:
	var pts := PackedVector2Array()
	for i in range(n * 2):
		var raio := r if i % 2 == 0 else dentro
		if sem >= 0 and i % 2 == 0:
			raio *= 0.62 + 0.55 * FxKit.acaso(sem, i)
		pts.append(c + Vector2.from_angle(rot + i * PI / n) * raio)
	kit.leque(c, pts, cor, cor)

## Estrela de impacto com n pontas. gordo = quanto do raio é miolo (afina para sumir). sem >= 0 deixa as pontas desiguais.
func estrela(c: Vector2, n: int, r: float, gordo: float, rot: float, t: Dictionary, sem: int = -1) -> void:
	if r < 0.8:
		return
	_estrela(c, n, r + 2.2, r * gordo + 1.8, rot, t["borda"], sem)
	_estrela(c, n, r, r * gordo, rot, t["corpo"], sem)
	_estrela(c, n, r * 0.62, r * gordo * 0.62, rot, t["nucleo"], sem)

## Risco pontudo de a até b, mais largo perto de a.
func risco(a: Vector2, b: Vector2, larg: float, t: Dictionary) -> void:
	var d := (b - a).normalized()
	for p in [[larg + 2.4, 1.6, t["borda"]], [larg, 0.0, t["corpo"]], [larg * 0.45, -2.0, t["nucleo"]]]:
		var l := Vector2(-d.y, d.x) * float(p[0]) * 0.5
		var m := a.lerp(b, 0.3)
		var a2 := a - d * float(p[1])
		var b2 := b + d * float(p[1]) * 1.5
		kit.tri(a2, m + l, m - l, p[2], p[2], p[2])
		kit.tri(m + l, b2, m - l, p[2], p[2], p[2])

## Gota (ou chama, com a ponta para cima): miolo redondo em c e ponta na direção dir. curva entorta a ponta para o lado.
func gota(c: Vector2, dir: Vector2, r: float, t: Dictionary, comp: float = 2.4, curva: float = 0.0) -> void:
	if r < 0.6:
		return
	var a := dir.angle()
	var l := Vector2(-dir.y, dir.x)
	for p in [[r + 1.3, t["borda"], 0.0], [r, t["corpo"], 0.0], [r * 0.5, t["nucleo"], -0.25]]:
		var rr: float = p[0]
		var o: Vector2 = c + dir * r * float(p[2])
		var ombro := o + dir * (rr * comp * 0.5) + l * rr * curva * 0.2
		var pts := PackedVector2Array([ombro - l * rr * 0.68, o + dir * (rr * comp) + l * rr * curva, ombro + l * rr * 0.68])
		for i in range(7):
			pts.append(o + Vector2.from_angle(a + PI * 0.36 + i * PI * 1.28 / 6.0) * rr)
		kit.leque(o, pts, p[1], p[1])

## Nuvem baixa de poeira ou fumaça, com contorno; ao envelhecer (u) as bolhas encolhem em tempos diferentes.
func nuvem(c: Vector2, r: float, u: float, t: Dictionary, sem: int) -> void:
	var bolhas: Array = []
	for i in range(4):
		var x := (i - 1.5) * 0.62 + (FxKit.acaso(sem, i) - 0.5) * 0.3
		var fim := 0.65 + 0.35 * FxKit.acaso(sem, i + 9)
		var raio := r * (0.72 - 0.16 * absf(i - 1.5)) * sqrt(maxf(0.0, 1.0 - pow(u / fim, 2.5)))
		if raio > 0.6:
			bolhas.append([c + Vector2(x * r, -raio * 0.55 - (r * 0.25 if i == 1 else 0.0)), raio])
	for b in bolhas:
		kit.disco(b[0], b[1] + 1.4, b[1] * 0.85 + 1.4, 9, t["borda"], t["borda"])
	for b in bolhas:
		kit.disco(b[0], b[1], b[1] * 0.85, 9, t["corpo"], t["corpo"])
	for b in bolhas:
		kit.disco(b[0] + Vector2(-0.15, -0.28) * b[1], b[1] * 0.55, b[1] * 0.42, 7, t["nucleo"], t["nucleo"])

func folha(c: Vector2, rot: float, r: float, t: Dictionary) -> void:
	if r < 0.8:
		return
	var d := Vector2.from_angle(rot)
	var l := Vector2(-d.y, d.x)
	for p in [[r + 1.5, t["borda"]], [r, t["corpo"]]]:
		var q: float = p[0]
		kit.leque(c, PackedVector2Array([c + d * q * 1.25, c + d * q * 0.4 + l * q * 0.62, c - d * q * 0.6 + l * q * 0.45,
			c - d * q * 1.1, c - d * q * 0.6 - l * q * 0.45, c + d * q * 0.4 - l * q * 0.62]), p[1], p[1])
	kit.tri(c - d * r * 0.8, c + d * r, c + d * r * 0.35 + l * r * 0.5, t["nucleo"], t["nucleo"], t["nucleo"])

func cruz(c: Vector2, r: float, t: Dictionary) -> void:
	if r < 0.8:
		return
	for p in [[r + 1.4, 0.38 * r + 1.4, t["borda"]], [r, 0.38 * r, t["corpo"]], [r * 0.62, 0.17 * r, t["nucleo"]]]:
		var g: float = p[0]
		var f: float = p[1]
		kit.quad(c + Vector2(-g, -f), c + Vector2(g, -f), c + Vector2(g, f), c + Vector2(-g, f), p[2], p[2], p[2], p[2])
		kit.quad(c + Vector2(-f, -g), c + Vector2(f, -g), c + Vector2(f, g), c + Vector2(-f, g), p[2], p[2], p[2], p[2])

## Caco irregular com uma face clara.
func caco(c: Vector2, rot: float, r: float, t: Dictionary, sem: int) -> void:
	if r < 0.7:
		return
	var fora := PackedVector2Array()
	var pts := PackedVector2Array()
	for i in range(5):
		var d := Vector2.from_angle(rot + i * TAU / 5.0) * (0.6 + 0.6 * FxKit.acaso(sem, i))
		pts.append(c + d * r)
		fora.append(c + d * (r + 1.8))
	kit.leque(c, fora, t["borda"], t["borda"])
	kit.leque(c, pts, t["corpo"], t["corpo"])
	kit.tri(c, pts[0], pts[1], t["nucleo"], t["nucleo"], t["nucleo"])

## Brilho de 4 pontas, sem contorno (é luz).
func brilho(c: Vector2, r: float, t: Dictionary) -> void:
	if r < 0.6:
		return
	_estrela(c, 4, r, r * 0.26, -PI / 2.0, t["corpo"], -1)
	_estrela(c, 4, r * 0.6, r * 0.24, -PI / 2.0, t["nucleo"], -1)

## Luz suave: cheia no centro e transparente na borda.
func luz(c: Vector2, rx: float, ry: float, cor: Color) -> void:
	kit.disco(c, rx, ry, 18, cor, Color(cor, 0.0))

## Anel no chão (raios no mundo), com contorno escuro por fora e fio claro por dentro.
func anel(centro: Vector2, r: float, larg: float, t: Dictionary, contorno: float = 1.6, lados: int = 36) -> void:
	if larg <= 0.2 or r <= larg:
		return
	var b := larg * 0.5
	for p in [[b + contorno, -b - contorno, t["borda"]], [b, -b, t["corpo"]], [b * 0.35, -b * 0.35, t["nucleo"]]]:
		kit.faixa(kit.arco(r + float(p[0]), 0.0, TAU, lados, 0.0, centro), kit.arco(r + float(p[1]), 0.0, TAU, lados, 0.0, centro), p[2], p[2])
