class_name EstadoJogador
extends RefCounted
## Estados do arqueiro: dano, PERFEITO, poção, escudo, reviver, roubo de vida e poeira. Efeitos: {"k", "a", "vida", "sem"}.

const VIDA := {"dano": 0.36, "perfeito": 0.5, "cura": 0.9, "gole": 0.45, "escudo": 0.5, "revive": 0.95, "roubo": 0.5}

var fx: Efeitos
var kit: FxKit
var f: EstadoFormas
var lista: Array = []

func _init(e: Efeitos, formas: EstadoFormas) -> void:
	fx = e
	kit = e.kit
	f = formas

func limpar() -> void:
	lista.clear()

func novo(k: String) -> void:
	lista.append({"k": k, "a": 0.0, "vida": VIDA[k], "sem": randi() & 0xffff})

func tick(dt: float) -> void:
	for n in lista:
		n["a"] += dt
	lista = lista.filter(func(n): return n["a"] < n["vida"])

func chao_dele() -> Vector2:
	return kit.polar(fx.view.battle.player["angle"], GameConfig.ORBIT_RADIUS)

## Meio do corpo na tela (acompanha o pulo).
func meio() -> Vector2:
	return kit.tela(chao_dele(), fx.view.battle.player["z"] * 0.8) + Vector2(0, -62)

# ---------- eventos ----------
func perfeito() -> void:
	novo("perfeito")
	fx.view.juice.rolagem_perfeita()
	var p := chao_dele()
	for i in range(8):
		var d := Vector2.from_angle(i * TAU / 8.0 + randf() * 0.5)
		fx.part.soltar("faisca", p + d * 8.0, randf_range(6.0, 30.0), d * randf_range(35.0, 75.0), randf_range(20.0, 80.0),
			{"vida": randf_range(0.3, 0.5), "tam": randf_range(1.6, 2.6), "tema": EstadoFormas.AZUL, "peso": 120.0})

func escudo() -> void:
	novo("escudo")

func revive() -> void:
	novo("revive")
	var p := chao_dele()
	for i in range(12):
		fx.part.soltar("brasa", p + Vector2.from_angle(randf() * TAU) * 12.0, randf_range(0.0, 20.0), Vector2.from_angle(randf() * TAU) * 14.0,
			randf_range(40.0, 90.0), {"vida": randf_range(0.6, 1.0), "tam": randf_range(1.8, 3.0), "peso": -10.0, "tema": EstadoFormas.FOGO})

# ---------- desenho ----------
func chao() -> void:
	var p := chao_dele()
	if imune():
		f.luz(kit.tela(p), 62.0, 24.0, Color(0.5, 0.8, 1.0, 0.35))
	for n in lista:
		var u: float = n["a"] / n["vida"]
		var abre := 1.0 - pow(1.0 - minf(1.0, u * 1.5), 3.0)
		match n["k"]:
			"perfeito":
				f.anel(p, 8.0 + 14.0 * abre, 1.5 * (1.0 - smoothstep(0.4, 1.0, u)), EstadoFormas.AZUL, 0.6)
			"revive":
				f.anel(p, 8.0 + 18.0 * abre, 3.4 * (1.0 - smoothstep(0.35, 0.9, u)), EstadoFormas.FOGO, 0.8)
			"cura":
				f.luz(kit.tela(p), 66.0, 26.0, Color(1.0, 0.66, 0.2, 0.6 * EstadoFormas.pico(u)))

func imune() -> bool:
	return fx.view.battle.player["perfect_guard"] > 0.0 and fx.view.game_state == "play"

func atras() -> void:
	_poeira()
	var m := meio()
	if imune():
		var g: float = minf(1.0, fx.view.battle.player["perfect_guard"] / 0.12)
		f.luz(m, 50.0, 84.0, Color(0.55, 0.85, 1.0, 0.5 * g))
	for n in lista:
		var u: float = n["a"] / n["vida"]
		match n["k"]:
			"dano":  # estouro atrás do corpo: aparece em volta da silhueta sem cobri-la
				if n["a"] < 0.2:
					var w: float = n["a"] / 0.2
					var q := 1.0 - smoothstep(0.35, 1.0, w)
					f.estrela(m, 12, 82.0 * (0.6 + 0.4 * minf(1.0, w * 4.0)) * (0.5 + 0.5 * q), 0.1 + 0.28 * q, 0.3, EstadoFormas.CARMIM, n["sem"])
			"perfeito":
				_arcos(m, u)
			"cura":
				f.luz(m, 66.0, 100.0, Color(1.0, 0.72, 0.25, 0.8 * EstadoFormas.pico(u)))
			"escudo":
				_escudo(m, n)
			"revive":
				_revive(m, n)

func _poeira() -> void:
	for d in fx.view.juice.dust:
		var u: float = d["a"] / AnimJuice.DUST_LIFE
		var p := kit.polar(d["ang"], GameConfig.ORBIT_RADIUS)
		var c := kit.tela(p) + Vector2(0, 3)
		var s := int(d["ang"] * 997.0) & 0xffff
		var anda := 1.0 - pow(1.0 - u, 2.0)
		if d["big"]:
			for lado in [-1.0, 1.0]:
				f.nuvem(c + Vector2(lado * (16.0 + 32.0 * anda), 0), 20.0 * (0.65 + 0.35 * minf(1.0, u * 5.0)), u, EstadoFormas.POEIRA, s + int(lado))
		else:
			f.nuvem(c + Vector2(0, -5.0 * anda), 17.0 * (0.65 + 0.35 * minf(1.0, u * 5.0)), u, EstadoFormas.POEIRA, s)

## Dois arcos finos nas laterais, abrindo.
func _arcos(m: Vector2, u: float) -> void:
	var g := EstadoFormas.pico(u)
	for lado in [0.0, PI]:
		var fora := PackedVector2Array()
		var dentro := PackedVector2Array()
		for i in range(9):
			var w := i / 8.0
			var d := Vector2.from_angle(lado + (w - 0.5) * 1.5)
			var base := m + Vector2(d.x * (40.0 + 16.0 * sqrt(u)), d.y * (62.0 + 10.0 * u))
			var e := d * 4.2 * sin(w * PI) * g
			fora.append(base + e)
			dentro.append(base - e * 0.6)
		kit.faixa(fora, dentro, Color(EstadoFormas.AZUL["corpo"], 0.9), Color(EstadoFormas.AZUL["nucleo"], 0.95))

## Escudo de Cinzas: um escudo surge atrás do arqueiro, racha e se desfaz em cacos.
const ESCUDO := [Vector2(0, -74), Vector2(56, -60), Vector2(58, -4), Vector2(40, 42), Vector2(0, 80), Vector2(-40, 42), Vector2(-58, -4), Vector2(-56, -60)]

func _escudo(m: Vector2, n: Dictionary) -> void:
	var a: float = n["a"]
	var t: Dictionary = EfeitosConfig.MATERIAIS["cinza"]
	var abre := AnimJuice.ease_out_back(a / 0.09)
	var solto := clampf((a - 0.16) / 0.34, 0.0, 1.0)
	var enc := (1.0 - solto * solto) * abre
	for i in range(ESCUDO.size()):
		var p0: Vector2 = ESCUDO[i]
		var p1: Vector2 = ESCUDO[(i + 1) % ESCUDO.size()]
		var meio_ := (p0 + p1) / 3.0
		var c := m + meio_ * abre + meio_.normalized() * solto * (26.0 + 30.0 * FxKit.acaso(n["sem"], i)) + Vector2(0, 45.0 * solto * solto)
		var o := c - meio_ * enc
		var a0 := c + (p0 - meio_) * enc
		var a1 := c + (p1 - meio_) * enc
		var fora := (a0 + a1) * 0.5 - o
		var esc: Color = t["borda"]
		kit.leque(c, PackedVector2Array([o - fora.normalized() * 2.0, a0 + (a0 - c).normalized() * 3.0, a1 + (a1 - c).normalized() * 3.0]), esc, esc)
		var corpo: Color = Color(t["corpo"]).darkened(0.22) if p0.x + p1.x > 0.0 else t["corpo"]
		kit.tri(o, a0, a1, corpo, corpo, corpo)
		kit.quad(a0, a1, a1.lerp(o, 0.16), a0.lerp(o, 0.16), t["nucleo"], t["nucleo"], t["nucleo"], t["nucleo"])

## A Brasa que Não Apaga: chamas sobem atrás do arqueiro.
func _revive(m: Vector2, n: Dictionary) -> void:
	var u: float = n["a"] / n["vida"]
	f.luz(m, 70.0, 100.0, Color(1.0, 0.5, 0.12, 0.6 * EstadoFormas.pico(u)))
	for i in [0, 6, 1, 5, 2, 4, 3]:
		var x: float = (i - 3) * 19.0
		var w := clampf((u - 0.03 * absf(i - 3)) / 0.85, 0.0, 1.0)
		var alto: float = (105.0 - 14.0 * absf(i - 3)) * (0.4 + 0.7 * minf(1.0, w * 3.5))
		var r: float = (17.0 - 1.5 * absf(i - 3)) * minf(1.0, w * 6.0) * (1.0 - smoothstep(0.45, 1.0, w))
		f.gota(m + Vector2(x, 48.0 - 45.0 * w * w), Vector2(sin(n["a"] * 14.0 + i) * 0.16, -1.0).normalized(), r, EstadoFormas.FOGO, 1.0 + alto / 17.0, sin(n["a"] * 11.0 + i * 2.0) * 0.8)

## Por cima de tudo: vinheta, riscos curtos, brilhos subindo e gotas do roubo de vida.
func tela() -> void:
	var m := meio()
	for n in lista:
		var u: float = n["a"] / n["vida"]
		match n["k"]:
			"dano":
				_vinheta(0.35 * minf(1.0, n["a"] / 0.06) * clampf(1.0 - (n["a"] - 0.06) / 0.3, 0.0, 1.0))
				if n["a"] < 0.1:
					var w: float = n["a"] / 0.1
					for i in range(2):
						var o := m + Vector2(-20 + i * 14, -18 + i * 20)
						f.risco(o + Vector2(38, -26) * (0.4 + 0.6 * w), o + Vector2(-20, 14) * (0.6 + 0.4 * w), 5.0 * (1.0 - w * 0.6), EstadoFormas.CARMIM)
			"cura":
				_subindo(m, n, 12, 1.0)
			"gole":
				_subindo(m, n, 3, 0.6)
			"roubo":
				_roubo(m, n)

func _subindo(m: Vector2, n: Dictionary, quantos: int, forca: float) -> void:
	var s: int = n["sem"]
	for i in range(quantos):
		var u: float = (n["a"] - 0.04 * i * forca) / (0.55 * maxf(0.7, forca))
		if u <= 0.0 or u >= 1.0:
			continue
		var x := (float((i * 5) % 12) - 5.5) * 9.5 if quantos > 3 else (i - 1) * 32.0
		var p := m + Vector2(x + sin(u * 5.0 + i) * 4.0, 52.0 - (85.0 + 40.0 * FxKit.acaso(s, i)) * (1.0 - pow(1.0 - u, 1.8)))
		var g := minf(1.0, u * 5.0) * (1.0 - smoothstep(0.5, 1.0, u))
		kit.linha(PackedVector2Array([p, p + Vector2(0, 20.0 * (1.0 - u))]), 3.0 * g, Color(EstadoFormas.OURO["corpo"], 0.8), false, 0.3)
		f.brilho(p, (7.0 + 4.0 * FxKit.acaso(s, i + 20)) * g * maxf(0.75, forca), EstadoFormas.OURO)

## Gotas em arco do arqueiro até o peito do inimigo; cada uma leva 0,35 s.
func _roubo(m: Vector2, n: Dictionary) -> void:
	var alvo := kit.tela(EstadoInimigo.CENTRO, 92.0)
	for i in range(6):
		var u: float = (n["a"] - 0.028 * i) / 0.35
		if u <= 0.0 or u >= 1.0:
			continue
		var lado := (1.0 if i % 2 == 0 else -1.0) * (45.0 + 35.0 * FxKit.acaso(n["sem"], i))
		var e := u * u * (3.0 - 2.0 * u)
		var p := _arco_roubo(m, alvo, lado, e)
		var ant := _arco_roubo(m, alvo, lado, maxf(0.0, e - 0.05))
		f.gota(p, (ant - p).normalized(), lerpf(6.5, 3.6, u) * minf(1.0, u * 8.0), EstadoFormas.CARMIM, 3.0)

func _arco_roubo(a: Vector2, b: Vector2, lado: float, u: float) -> Vector2:
	return a.lerp(b, u) + Vector2(lado, -18.0) * sin(u * PI)

## Moldura carmim: some antes do meio da tela e passa da borda, por causa da inclinação e do tremor.
func _vinheta(forca: float) -> void:
	if forca <= 0.0:
		return
	var c := Vector2(BattleView.W, BattleView.H) / 2.0
	var fora := PackedVector2Array(); var meio_ := PackedVector2Array(); var dentro := PackedVector2Array()
	for i in range(33):
		var d := Vector2.from_angle(i * TAU / 32.0)
		var caixa := d / maxf(absf(d.x), absf(d.y))
		fora.append(c + caixa * (c + Vector2(60, 60)))
		meio_.append(c + d.lerp(caixa, 0.35) * c)
		dentro.append(c + d * c * Vector2(0.7, 0.8))
	var cor := Color(0.62, 0.02, 0.1, forca)
	kit.faixa(fora, meio_, cor, cor)
	kit.faixa(meio_, dentro, cor, Color(cor, 0.0))
