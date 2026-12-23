class_name EstadoInimigo
extends RefCounted
## Estados do inimigo: acerto, atordoamento, fúria, cura e morte. Cada efeito é {"k", "a" idade, "vida", "sem", ...}.

## Altura do topo do corpo [de pé, atordoado], em unidades locais, medida nas folhas: labaredas da fúria e estrelinhas.
const TOPO := {
	"s1_mob1": [215, 160], "s1_mob2": [138, 85], "s1_mob3": [149, 105], "s1_mob4": [201, 150], "s1_mob5": [229, 225], "s1_boss": [300, 230],
	"s2_mob1": [223, 95], "s2_mob2": [214, 140], "s2_mob3": [172, 150], "s2_mob4": [194, 130], "s2_mob5": [160, 130], "s2_boss": [264, 195],
	"s3_mob1": [236, 215], "s3_mob2": [194, 125], "s3_mob3": [187, 150], "s3_mob4": [192, 125], "s3_mob5": [199, 185], "s3_boss": [299, 240],
}
const CENTRO := Vector2(FakeCam.CX, FakeCam.CY)
const VIDA := {"acerto": 0.12, "fraco": 0.17, "critico": 0.24, "regenera": 0.8, "recebe": 0.35, "furia": 0.75, "atordoa": 0.45, "morte": 1.4}

var fx: Efeitos
var kit: FxKit
var f: EstadoFormas
var lista: Array = []
var _descanso := 0.0  # duração do atordoamento atual; 0 = de pé

func _init(e: Efeitos, formas: EstadoFormas) -> void:
	fx = e
	kit = e.kit
	f = formas

func limpar() -> void:
	lista.clear()
	_descanso = 0.0

func novo(k: String, op: Dictionary = {}) -> Dictionary:
	var n := {"k": k, "a": 0.0, "vida": VIDA[k], "sem": randi() & 0xffff}
	n.merge(op)
	lista.append(n)
	return n

func chefe() -> bool:
	return fx.id_inimigo().ends_with("boss")

func tick(dt: float) -> void:
	for n in lista:
		var antes: float = n["a"]
		n["a"] += dt
		if n["k"] == "morte" and chefe() and antes < 0.62 and n["a"] >= 0.62:
			_cacos(16, 130.0)
	lista = lista.filter(func(n): return n["a"] < n["vida"])
	# modo "recover" = atordoado; o anel fecha em STUN_TIME (numa luta retomada ele já vem pela metade)
	_descanso = GameConfig.STUN_TIME if fx.view.battle.enemy["mode"] == "recover" else 0.0

# ---------- eventos ----------
func acerto(e: Dictionary) -> void:
	var crit: bool = e.get("crit", false)
	var fraco: bool = e.get("weak", false)
	novo("critico" if crit else ("fraco" if fraco else "acerto"))
	var ang: float = fx.view.battle.player["angle"]
	var lado := Vector2(-sin(ang), cos(ang))
	# um pouco à frente do corpo, para as lascas não sumirem atrás dele
	var p := CENTRO + Vector2.from_angle(ang) * 30.0
	for i in range(9 if crit else (8 if fraco else 5)):
		var s := randf_range(-1.0, 1.0)
		fx.part.soltar(fx.tema()["forma"], p + lado * signf(s) * (10.0 + 8.0 * absf(s)), BattleView.BOSS_Z + randf_range(-10.0, 14.0),
			lado * s * randf_range(90.0, 170.0), randf_range(30.0, 130.0), {"vida": randf_range(0.28, 0.45), "tam": randf_range(4.0, 6.5)})

func furia() -> void:
	novo("furia")
	for i in range(12):
		var a := randf() * TAU
		fx.part.soltar("brasa", CENTRO + Vector2.from_angle(a) * 34.0, randf_range(10.0, 80.0), Vector2.from_angle(a) * randf_range(20.0, 80.0),
			randf_range(90.0, 180.0), {"vida": randf_range(0.6, 1.0), "tam": randf_range(4.0, 6.5), "peso": 60.0, "tema": tema_furia()})

## Entrada do atordoamento: estouro dourado na cabeça e o golpe interrompido virando lascas.
func atordoa() -> void:
	novo("atordoa")
	for i in range(10):
		var v := Vector2.from_angle(randf() * TAU) * randf_range(60.0, 130.0)
		fx.part.soltar("lasca", CENTRO + v * 0.2, randf_range(60.0, 120.0), v, randf_range(60.0, 140.0),
			{"vida": randf_range(0.35, 0.55), "tam": randf_range(4.0, 6.5), "tema": EstadoFormas.OURO})

func morte() -> void:
	novo("morte")
	_cacos(12, 90.0)

func _cacos(n: int, forca: float) -> void:
	for i in range(n):
		var v := Vector2.from_angle(randf() * TAU) * randf_range(0.3, 1.0) * forca
		fx.part.soltar("lasca" if i % 2 == 0 else str(fx.tema()["forma"]), CENTRO + v * 0.2, randf_range(20.0, 130.0), v, randf_range(40.0, 160.0),
			{"vida": randf_range(0.6, 1.0), "tam": randf_range(4.0, 8.0)})

## Material do inimigo puxado para o fogo.
func tema_furia() -> Dictionary:
	var t := fx.tema()
	return {"nucleo": Color("#ffe9a0").lerp(t["nucleo"], 0.4), "corpo": Color("#ff5a1f").lerp(t["corpo"], 0.15), "borda": Color("#5c0f10").lerp(t["borda"], 0.4)}

# ---------- desenho ----------
func chao() -> void:
	var v := fx.view
	if _descanso > 0.0 and v.game_state == "play":
		var resta := clampf(v.battle.enemy["timer"] / _descanso, 0.0, 1.0)
		var r := lerpf(62.0, 118.0, resta)
		f.luz(kit.tela(CENTRO), 100.0, 26.0, Color(1.0, 0.75, 0.25, 0.3))
		kit.linha(kit.arco(62.0, 0.0, TAU, 32), 1.4, Color(1.0, 0.85, 0.45, 0.55), true)
		f.anel(CENTRO, r, 7.0, EstadoFormas.OURO)
		for i in range(8):  # pontas que empurram o anel para dentro
			var a := i * TAU / 8.0 + v.now * 0.4
			var q := kit.arco(r + 5.0, a - 0.07, a + 0.07, 1)
			kit.tri(q[0], q[1], kit.tela(kit.polar(a, r - 13.0)), EstadoFormas.OURO["corpo"], EstadoFormas.OURO["corpo"], EstadoFormas.OURO["nucleo"])
	for n in lista:
		var u: float = n["a"] / n["vida"]
		if n["k"] == "furia":
			var r2 := lerpf(45.0, 125.0, 1.0 - pow(1.0 - minf(1.0, u * 1.6), 3.0))
			f.anel(CENTRO, r2, 15.0 * (1.0 - smoothstep(0.25, 0.75, u)), tema_furia())
		elif n["k"] == "atordoa":
			f.anel(CENTRO, lerpf(40.0, 118.0, 1.0 - pow(1.0 - u, 3.0)), 13.0 * (1.0 - smoothstep(0.3, 1.0, u)), EstadoFormas.OURO)
		elif n["k"] == "morte" and chefe() and n["a"] > 0.6:
			var w: float = (n["a"] - 0.6) / 0.5
			f.anel(CENTRO, lerpf(40.0, 175.0, 1.0 - pow(1.0 - minf(1.0, w), 2.0)), 16.0 * (1.0 - smoothstep(0.2, 1.0, w)), fx.tema())

func atras(c: Vector2, k: float) -> void:
	var v := fx.view
	if _descanso > 0.0 and v.game_state == "play":
		_estrelinhas(c, k, true)
	if v.battle.enemy["fury"] and v.game_state == "play":
		f.luz(c + Vector2(0, -70.0) * k, 115.0 * k, 125.0 * k, Color(tema_furia()["corpo"], 0.2))
		_brasas(c, k, 0)
	for n in lista:
		var u: float = n["a"] / n["vida"]
		if n["k"] == "furia" and u < 0.55:  # labaredas em volta do corpo
			var w := u / 0.55
			var t := tema_furia()
			var tam: float = float(TOPO.get(fx.id_inimigo(), [200, 200])[0]) / 210.0
			for i in range(11, -1, -1):  # de cima para baixo, cada uma cobre a base da de trás
				var lado := -1.0 if i % 2 == 0 else 1.0
				var alto := (i / 2) / 5.0  # 0 = pé, 1 = ombro
				var acaso := FxKit.acaso(n["sem"], i)
				var d := Vector2(lado * lerpf(0.95, 0.5, alto), -1.0).normalized()
				var p := c + Vector2(lado * (62.0 - 22.0 * alto * alto) * maxf(1.0, tam), -18.0 - 120.0 * alto * tam) * k + d * 34.0 * w * k
				f.gota(p, d, (17.0 + 8.0 * acaso) * tam * k * EstadoFormas.pico(w), t, 3.0 + 1.6 * acaso, -lado * 0.7)
		elif n["k"] == "morte" and chefe():
			_feixes(c, k, n)

func frente(c: Vector2, k: float) -> void:
	var v := fx.view
	if v.battle.enemy["fury"] and v.game_state == "play":
		_brasas(c, k, 1)
	if _descanso > 0.0 and v.game_state == "play":
		_estrelinhas(c, k, false)
	for n in lista:
		var u: float = n["a"] / n["vida"]
		match n["k"]:
			"acerto", "fraco", "critico":
				_impacto(n, u)
			"regenera":
				_regenera(c, k, n)
			"recebe":
				var alvo := c + Vector2(0, -108.0) * k
				f.luz(alvo, 46.0 * k, 46.0 * k, Color(EstadoFormas.VERDE["corpo"], 0.5 * EstadoFormas.pico(u)))
				for i in range(6):
					var d := Vector2.from_angle(i * TAU / 6.0 + float(n["sem"]))
					f.brilho(alvo + d * (14.0 + 42.0 * u) * k, 9.0 * (1.0 - u), EstadoFormas.VERDE)
			"furia":
				for lado in [-1.0, 1.0]:  # baforada baixa, saindo pelos lados
					f.nuvem(c + Vector2(lado * (45.0 + 60.0 * sqrt(u)), 4.0 - 14.0 * u) * k, 27.0 * k * (0.6 + 0.5 * minf(1.0, u * 4.0)), u,
						EstadoFormas.FUMACA, n["sem"] + int(lado))
			"atordoa":
				var q := 1.0 - smoothstep(0.35, 1.0, u)
				var alto: float = TOPO.get(fx.id_inimigo(), [200, 200])[1]
				f.estrela(c + Vector2(0, -alto) * k, 8, 44.0 * k * (0.5 + 0.5 * minf(1.0, u * 5.0)) * (0.3 + 0.7 * q), 0.12 + 0.34 * q, 0.2, EstadoFormas.OURO, n["sem"])
			"morte":
				_morte(c, k, n)

func _impacto(n: Dictionary, u: float) -> void:
	var p := kit.tela(CENTRO, BattleView.BOSS_Z)
	var s: int = n["sem"]
	p += Vector2(FxKit.acaso(s, 1) - 0.5, FxKit.acaso(s, 2) - 0.5) * 8.0
	var cresce := 0.55 + 0.45 * minf(1.0, u * 4.0)
	var some := 1.0 - smoothstep(0.4, 1.0, u)
	var rot := FxKit.acaso(s, 3) * 0.7 - 0.35
	match n["k"]:
		"acerto":
			f.estrela(p, 4, 15.0 * cresce * (0.4 + 0.6 * some), 0.12 + 0.2 * some, rot, EstadoFormas.ACERTO)
		"fraco":
			f.estrela(p, 4, 20.0 * cresce * (0.4 + 0.6 * some), 0.1 + 0.2 * some, rot + PI / 4.0, EstadoFormas.LARANJA)
			f.estrela(p, 4, 28.0 * cresce * (0.4 + 0.6 * some), 0.08 + 0.2 * some, rot, EstadoFormas.OURO)
		"critico":
			for i in range(6):
				var d := Vector2.from_angle(rot + i * TAU / 6.0 + 0.4 * FxKit.acaso(s, i + 30))
				f.risco(p + d * lerpf(26.0, 48.0, u), p + d * lerpf(36.0, 62.0, u), 5.0 * some, EstadoFormas.LARANJA)
			f.estrela(p, 9, 36.0 * cresce * (0.3 + 0.7 * some), 0.12 + 0.34 * some, rot, EstadoFormas.LARANJA, s)

func _estrelinhas(c: Vector2, k: float, atras_dele: bool) -> void:
	var v := fx.view
	var alto: float = TOPO.get(fx.id_inimigo(), [200, 200])[1] + 14.0
	for i in range(3):
		var a := v.now * 3.0 + i * TAU / 3.0
		if (sin(a) < 0.0) != atras_dele:
			continue
		var r := 8.5 + 1.8 * sin(a)
		f.estrela(c + Vector2(cos(a) * 42.0, -alto + sin(a) * 11.0) * k, 5, r, 0.48, -PI / 2.0 + 0.25 * sin(v.now * 2.0 + i), EstadoFormas.OURO)

## Fúria contínua: poucas chamas pequenas subindo rente ao corpo (posição só pelo relógio, sem estado).
func _brasas(c: Vector2, k: float, camada: int) -> void:
	var t := tema_furia()
	for i in range(camada, 12, 2):
		var fase := fx.view.now * (0.55 + 0.2 * FxKit.acaso(7, i)) + FxKit.acaso(3, i)
		var u := fposmod(fase, 1.0)
		var x := (FxKit.acaso(int(fase) * 31 + i, 5) - 0.5) * 170.0 + sin(u * 6.0 + i) * 7.0
		f.gota(c + Vector2(x, -5.0 - 165.0 * u) * k, Vector2(sin(u * 9.0 + i) * 0.35, -1.0).normalized(), 5.4 * sin(PI * sqrt(u)), t)

func _regenera(c: Vector2, k: float, n: Dictionary) -> void:
	var folha: bool = fx.tema()["forma"] == "folha"
	for i in range(8):
		var u: float = (n["a"] - i * 0.035) / 0.55
		if u <= 0.0 or u >= 1.0:
			continue
		var x := (float((i * 5) % 8) - 3.5) * 21.0 + sin(u * 5.0 + i) * 6.0
		var p := c + Vector2(x, -15.0 - (70.0 + 60.0 * FxKit.acaso(n["sem"], i)) * (1.0 - pow(1.0 - u, 2.0)) - 35.0 * FxKit.acaso(n["sem"], i + 9)) * k
		var r := 8.0 * minf(1.0, u * 5.0) * (1.0 - smoothstep(0.55, 1.0, u))
		if folha and i % 2 == 0:
			f.folha(p, -PI / 2.0 + sin(u * 7.0 + i) * 0.7, r * 1.15, EstadoFormas.VERDE)
		else:
			f.cruz(p, r, EstadoFormas.VERDE)

## Pedaços que se soltam de cima para baixo e sobem virando cinza; poeira quando o corpo assenta.
func _morte(c: Vector2, k: float, n: Dictionary) -> void:
	var t := fx.tema()
	var queimado := {"nucleo": t["corpo"], "corpo": Color(t["borda"]).lightened(0.22), "borda": Color(t["borda"]).darkened(0.6)}
	var grande := 1.35 if chefe() else 1.0
	var s: int = n["sem"]
	for i in range(16):
		var u: float = (n["a"] - 0.05 - 0.035 * i) / 0.75
		if u <= 0.0 or u >= 1.0:
			continue
		var x := (FxKit.acaso(s, i) - 0.5) * 120.0 * grande
		var y := -160.0 * grande * (1.0 - i / 16.0) - 15.0
		var p := c + Vector2(x * (1.0 + 0.4 * u) + sin(u * 5.0 + i) * 8.0, y - 75.0 * u * u - 12.0 * u) * k
		var r := (6.0 + 5.0 * FxKit.acaso(s, i + 40)) * grande * k * (1.0 - u * u)
		f.caco(p, i + u * 4.0, r, t if i % 2 == 0 else queimado, s + i)
	for i in range(3):
		var w: float = (n["a"] - 0.42 - 0.05 * i) / 0.55
		if w > 0.0 and w < 1.0:
			var lado := i - 1.0
			f.nuvem(c + Vector2(lado * (45.0 + 40.0 * w), 5.0) * k * grande, 24.0 * k * grande * (0.7 + 0.3 * minf(1.0, w * 4.0)), w, EstadoFormas.POEIRA, s + i)
	if chefe() and n["a"] > 0.6 and n["a"] < 0.92:  # explosão
		var e: float = (n["a"] - 0.6) / 0.32
		var q := 1.0 - smoothstep(0.3, 1.0, e)
		f.estrela(c + Vector2(0, -80.0) * k, 11, 85.0 * (0.5 + 0.5 * minf(1.0, e * 4.0)) * (0.35 + 0.65 * q), 0.1 + 0.4 * q, 0.2, t, s)

## Chefe: feixes de luz saem do corpo em 3 passos, antes da explosão.
func _feixes(c: Vector2, k: float, n: Dictionary) -> void:
	var a: float = n["a"]
	if a > 0.85:
		return
	var t := fx.tema()
	var o := c + Vector2(0, -90.0) * k
	for i in range(9):
		var nasce := 0.1 + 0.17 * (i % 3)
		if a < nasce:
			continue
		var d := Vector2.from_angle(-PI / 2.0 + (i - 4) * 0.42 + 0.2 * (FxKit.acaso(n["sem"], i) - 0.5))
		var g := minf(1.0, (a - nasce) / 0.08) * (1.0 - smoothstep(0.6, 0.85, a))
		var l := Vector2(-d.y, d.x) * 13.0 * g
		var fim := o + d * (125.0 + 45.0 * FxKit.acaso(n["sem"], i + 5)) * (0.6 + 0.4 * g)
		for p in [[1.0, t["corpo"], 0.75], [0.45, t["nucleo"], 0.95]]:
			var cor := Color(p[1], p[2])
			kit.quad(o, fim + l * p[0], fim + d * 8.0, fim - l * p[0], cor, Color(cor, 0.0), Color(cor, 0.0), Color(cor, 0.0))
