class_name EfeitoPedra
extends Efeito
## Pedra (kind "orb"): cai no ponto h["angle"] da órbita do arqueiro (raio 200). Área de dano: círculo de raio
## GameConfig.ORB_HIT_DISTANCE (40), por ACTIVE_ORB (0,2 s); a regra tira o golpe da lista 0,35 s depois de cair.
## Aviso: borda já no tamanho final e sombra que cresce até ela. Projétil: pedra_projetil.gd. Impacto: chão aceso na área
## toda, coroa de estilhaços atrás e nos lados (não esconde o arqueiro), estouro no meio e mancha que fica.

const R := GameConfig.ORB_HIT_DISTANCE
const RAIO_PROJETIL := 9.0
const VIDA_RESTO := 0.6   # s da mancha, desde o impacto
const ALTURA := 44.0

var _restos: Array = []   # {"p", "a", "tema", "sem"}
# projeção do golpe em desenho (contas em linha: bem mais barato que kit.tela por ponto)
var _d0 := 0.0
var _s0 := 0.0

func alvo(h: Dictionary) -> Vector2:
	return kit.polar(h["angle"], GameConfig.ORBIT_RADIUS)

func limpar() -> void:
	_restos.clear()

func tick(dt: float) -> void:
	for q in _restos:
		q["a"] += dt
	_restos = _restos.filter(func(q): return q["a"] < VIDA_RESTO)

func bateu(h: Dictionary) -> void:
	var p := alvo(h)
	var t := fx.tema()
	_restos.append({"p": p, "a": 0.0, "tema": t, "sem": randi() & 0xffff})
	if not _mira(p):
		return
	var juntas := 0  # pedras caindo no mesmo instante dividem as partículas
	for o in fx.view.battle.hazards:
		if o["kind"] == "orb" and absf(o["age"] - h["age"]) < 0.1:
			juntas += 1
	var longe := _d0 > 260.0
	var n := 3 if longe else clampi(24 / maxi(1, juntas), 6, 10)
	for i in range(n):  # lascas do material: saltam para cima e para fora
		var d := Vector2.from_angle(i * TAU / n + randf_range(-0.3, 0.3))
		fx.part.soltar(t["forma"], p + d * 14.0, randf_range(4.0, 14.0), d * randf_range(45.0, 105.0), randf_range(70.0, 150.0),
			{"vida": randf_range(0.4, 0.65), "tam": 1.6 if t["forma"] == "grao" else randf_range(2.4, 4.2), "peso": 330.0, "tema": t})
	if longe:
		return
	var fundo := Vector2(fx.view.cam._fx0, fx.view.cam._fy0)
	for i in range(4):  # poeira baixa pelos lados e pelo fundo: perto da câmera ela taparia a área
		var d2 := fundo.rotated(lerpf(-1.8, 1.8, i / 3.0) + randf_range(-0.25, 0.25))
		fx.part.soltar("fumaca", p + d2 * 30.0, 2.0, d2 * randf_range(22.0, 44.0), randf_range(6.0, 16.0),
			{"vida": randf_range(0.4, 0.6), "tam": randf_range(4.0, 6.0), "peso": 0.0, "arrasto": 3.0, "tema": Particulas.POEIRA})

# ---------- projeção ----------
## Aponta a projeção para um círculo no chão. false = fora da tela.
func _mira(p: Vector2) -> bool:
	var cam := fx.view.cam
	var d := p - Vector2(cam._cx0, cam._cy0)
	_d0 = d.x * cam._fx0 + d.y * cam._fy0
	_s0 = -d.x * cam._fy0 + d.y * cam._fx0
	if _d0 < 20.0:
		return false
	return absf(_s0) - R * 1.2 < 215.0 * maxf(20.0, _d0 + R) / FakeCam.FOC

## Ponto a r do centro, na direção "a" vista da câmera (0 = direita, PI/2 = fundo), à altura z.
func _pt(a: float, r: float, z: float = 0.0) -> Vector2:
	var k := FakeCam.FOC / maxf(12.0, _d0 + sin(a) * r)
	return Vector2(FakeCam.CX + (_s0 + cos(a) * r) * k, FakeCam.HOR + (FakeCam.CH - z) * k)

func _circulo(r: float, n: int) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in range(n + 1):
		o.append(_pt(i * TAU / n, r))
	return o

## Mancha dentada no chão: raio entre r*fundo e r.
func _dentes(r: float, fundo: float, n: int, s: int, fase: float = 0.0) -> PackedVector2Array:
	var o := PackedVector2Array()
	if _d0 > 260.0:
		n = 6
	for i in range(n * 2):
		var x := r * (0.86 + 0.14 * FxKit.acaso(s, i)) if i % 2 == 0 else r * fundo * (0.85 + 0.3 * FxKit.acaso(s, i))
		o.append(_pt(fase + (i + 0.5 * FxKit.acaso(s, i + 40)) * PI / n, x))
	return o

func _lados() -> int:
	return clampi(int(3800.0 / _d0), 10, 36)

# ---------- chão ----------
func restos() -> void:
	for q in _restos:
		var a: float = q["a"]
		if a < 0.05 or not _mira(q["p"]):
			continue
		var t: Dictionary = q["tema"]
		var v := clampf((VIDA_RESTO - a) / 0.3, 0.0, 1.0)  # encolhe do lado de fora para dentro
		v = 1.0 - (1.0 - v) * (1.0 - v)
		var c := _pt(0.0, 0.0)
		var esc := Particulas.contorno(t).darkened(0.3)
		kit.leque(c, _dentes(35.0 * v, 0.66, 12, q["sem"]), esc, esc)
		var cor: Color = t["borda"]
		kit.leque(c, _dentes(20.0 * v, 0.7, 7, q["sem"] + 5), cor.darkened(0.45), cor)

func chao(h: Dictionary, m: Dictionary) -> void:
	if not m["vivo"]:
		if _mira(alvo(h)):
			_aviso(h, m)
		_sombra(h)
	# as áreas que já batem vêm por cima dos avisos das outras pedras
	var pedras: Array = fx.view.battle.hazards.filter(func(o): return o["kind"] == "orb")
	if not is_same(pedras[-1], h):
		return
	for o in pedras:
		if o["age"] >= o["telegraph"] and _mira(alvo(o)):
			_chao_batendo(fx._momento(o, false))

func _sombra(h: Dictionary) -> void:
	var w := voo(h)
	if _mira(w["p"]):
		var r: float = RAIO_PROJETIL * (1.25 - 0.006 * w["z"])
		var pts := PackedVector2Array()
		for i in range(10):
			pts.append(_pt(i * TAU / 10.0, r))
		kit.leque(_pt(0.0, 0.0), pts, Color(0.03, 0.01, 0.03, 0.6), Color(0.03, 0.01, 0.03, 0.5))

func _aviso(h: Dictionary, m: Dictionary) -> void:
	var u: float = m["u"]
	var clarao := clampf(1.0 + m["depois"] / EfeitosConfig.CLARAO_FINAL, 0.0, 1.0)
	var n := _lados()
	var px := _d0 / FakeCam.FOC  # 1 ponto de tela, no mundo
	var borda := EfeitosConfig.PERIGO_BORDA.lerp(EfeitosConfig.PERIGO_CLARAO, clarao)
	var larg := px * (2.6 + 1.6 * clarao)
	if m["seguinte"]:
		larg += px * (0.8 + 0.8 * sin(h["age"] * 22.0))
	var linha0 := _circulo(R, n)
	var linha1 := _circulo(R - larg, n)
	var c := _pt(0.0, 0.0)
	var per := EfeitosConfig.PERIGO
	# área inteira, de leve, e a sombra que cresce e toca a borda no impacto
	kit.leque(c, linha1.slice(0, n), Color(per.darkened(0.45), 0.5), Color(per.darkened(0.3), 0.55))
	var rc := (R - larg) * (0.12 + 0.88 * u)
	var cheio := _circulo(rc, n)
	var cor := per.lerp(Color("#ff6a2c"), clarao * 0.8)
	kit.leque(c, cheio.slice(0, n), Color(cor.darkened(0.3), 0.8), Color(cor, 0.85))
	if u < 0.94:
		kit.faixa(cheio, _circulo(maxf(0.0, rc - px * 1.8), n), cor.lightened(0.3), Color(cor, 0.0))
	# borda real: escuro por fora, âmbar por dentro
	var fora := EfeitosConfig.PERIGO_FORA
	kit.faixa(_circulo(R + px * 2.6, n), _circulo(R + px * 1.6, n), Color(fora, 0.0), fora)
	kit.faixa(_circulo(R + px * 1.8, n), linha0, fora, fora)
	kit.faixa(linha0, linha1, borda, borda)
	kit.faixa(linha1, _circulo(R - larg - px * 1.2, n), Color(fora, 0.8), Color(fora, 0.0))
	# quatro marcas girando devagar, apontando para o meio
	for i in range(4):
		var a: float = h["age"] * 0.9 + i * PI / 2.0
		var p0 := _pt(a - 0.13, R - larg)
		var p1 := _pt(a + 0.13, R - larg)
		kit.tri(p0, p1, _pt(a, R * 0.76), borda, borda, borda)

func _chao_batendo(m: Dictionary) -> void:
	var t := fx.tema()
	var d: float = m["depois"]
	var c := _pt(0.0, 0.0)
	var s: int = m["sem"]
	var some := clampf((d - GameConfig.ACTIVE_ORB) / 0.12, 0.0, 1.0)  # erosão depois do dano
	var corpo := _quente(t)
	var nu: Color = t["nucleo"]
	if some <= 0.0:
		var n := _lados()
		var px := _d0 / FakeCam.FOC
		var dentro := _circulo(R - px * 3.5, n)
		var fora := EfeitosConfig.PERIGO_FORA
		var beira := EfeitosConfig.PERIGO_CLARAO.lerp(EfeitosConfig.PERIGO_BORDA, clampf(d / 0.12, 0.0, 1.0))
		kit.faixa(_circulo(R + px * 2.0, n), _circulo(R, n), fora, fora)
		kit.faixa(_circulo(R, n), dentro, beira, beira)
		kit.leque(c, dentro.slice(0, n), corpo, corpo.darkened(0.12))
	elif some < 1.0:
		kit.leque(c, _dentes(R * 0.95 * (1.0 - some), 0.55, 10, s), corpo, corpo.darkened(0.2))
	if d < 0.05:  # clarão curto
		kit.leque(c, _dentes(R * 0.97, 0.8, 10, s + 3), Color.WHITE, EfeitosConfig.PERIGO_CLARAO)
		return
	if some < 0.7:
		var x := (1.0 - 0.35 * clampf((d - 0.05) / 0.15, 0.0, 1.0)) * (1.0 - some / 0.7)
		kit.leque(c, _dentes(R * 0.8 * x, 0.55, 10, s + 1), nu, nu)
	# anel de choque baixo, que corre do meio até a borda
	var o := clampf((d - 0.05) / 0.13, 0.0, 1.0)
	if o < 1.0:
		var ro := R * (0.35 + 0.6 * o)
		kit.faixa(_circulo(ro, 20), _circulo(ro - 5.0 * (1.0 - o), 20), Color.WHITE, EfeitosConfig.PERIGO_CLARAO)

## Corpo do material puxado para o quente, para o chão sempre ler como perigo (pedra e cinza são cinzentas).
func _quente(t: Dictionary) -> Color:
	var c: Color = t["corpo"]
	return c.lerp(Color("#f0601c"), 0.8 if c.s < 0.4 else 0.15)

# ---------- impacto em pé ----------
func em_pe(h: Dictionary, m: Dictionary, passe: int) -> void:
	if not m["vivo"] or m["depois"] > 0.34:
		return
	var p := alvo(h)
	if not _mira(p):
		return
	var d: float = m["depois"]
	var dj := fx._d_jogador
	var di := fx._d_inimigo
	var perto := p.distance_to(kit.polar(fx.view.battle.player["angle"], GameConfig.ORBIT_RADIUS)) < R + 8.0
	var t := fx.tema()
	var pc := 0 if _d0 > di else (1 if _d0 > dj - 1.0 or perto else 2)  # em cima do arqueiro, o estouro fica atrás dele
	if pc == passe:
		_estouro(d, m["sem"], t)
	_coroa(d, m["sem"], t, passe, dj, di)

## Estouro estrelado no meio, em 3 tons: some antes do fim do dano.
func _estouro(d: float, s: int, t: Dictionary) -> void:
	var v := clampf(d / 0.05, 0.0, 1.0)
	var q := clampf((d - 0.1) / 0.13, 0.0, 1.0)
	if q >= 1.0:
		return
	var k := FakeCam.FOC / _d0
	var r := (16.0 + 14.0 * v) * k * (1.0 - q)
	var c := _pt(0.0, 0.0, 15.0 + 12.0 * v)
	var fora := Particulas.contorno(t)
	var w := clampf(0.9 * k, 1.0, 2.4)
	var cores: Array[Color] = [fora, _quente(t), t["nucleo"], Color.WHITE]
	var raios: Array[float] = [r + w, r, r * 0.7, r * 0.38]
	var n := 18 if _d0 < 260.0 else 10
	for j in range(4):
		var pts := PackedVector2Array()
		for i in range(n):
			var a := i * TAU / n + s
			var x := raios[j] * (0.82 + 0.3 * FxKit.acaso(s, i) if i % 2 == 0 else 0.56)
			if j == 0 and i % 2 == 0:
				x += w * 1.2
			pts.append(c + Vector2(cos(a) * x, sin(a) * x * 0.92))
		kit.leque(c, pts, cores[j], cores[j])

## Coroa de estilhaços em volta da área: silhueta dentada em 3 tons. Só no fundo e nos lados:
## a frente fica aberta para mostrar a área e não esconder o arqueiro.
func _coroa(d: float, s: int, t: Dictionary, passe: int, dj: float, di: float) -> void:
	var sobe := 1.0 - pow(1.0 - clampf(d / 0.07, 0.0, 1.0), 3.0)
	var some := clampf((d - 0.17) / 0.16, 0.0, 1.0)
	var n := (11 if _d0 < 260.0 else 7) * 2  # longe: menos pontas
	var px := _d0 / FakeCam.FOC
	var alt := PackedFloat32Array()
	var ang := PackedFloat32Array()
	for i in range(n + 1):
		var j := i % n
		var a := (i + (0.7 * FxKit.acaso(s, j + 60) - 0.35 if j % 2 == 0 else 0.0)) * TAU / n
		var fundo := smoothstep(-0.3, 0.45, sin(a))
		var x: float = ALTURA * fundo * (0.66 + 0.4 * FxKit.acaso(s, j) if j % 2 == 0 else 0.3)
		# erosão: cada ponta some no seu tempo e a coroa vira ilhas
		alt.append(maxf(0.0, x * sobe * (1.0 - some) - some * (4.0 + 16.0 * FxKit.acaso(s, j + 20))))
		ang.append(a)
	var fora := Particulas.contorno(t)
	var cores: Array[Color] = [fora, _quente(t), t["nucleo"]]
	for c in range(3):
		var cor := cores[c]
		for i in range(n):
			var meio := _d0 + sin((ang[i] + ang[i + 1]) * 0.5) * 35.0
			if (0 if meio > di else (1 if meio > dj else 2)) != passe:
				continue
			var h0 := alt[i]
			var h1 := alt[i + 1]
			if h0 <= 0.5 and h1 <= 0.5:
				continue
			var ra0 := 36.0 + (4.0 if i % 2 == 0 else 0.0)  # as pontas abrem para fora
			var ra1 := 40.0 if i % 2 == 1 else 36.0
			var z0 := h0
			var z1 := h1
			if c == 0:
				z0 += minf(h0, px * (3.6 if i % 2 == 0 else 1.6))
				z1 += minf(h1, px * (3.6 if i % 2 == 1 else 1.6))
			elif c == 2:
				z0 *= 0.55
				z1 *= 0.55
			var b0 := _pt(ang[i], 35.0)
			var b1 := _pt(ang[i + 1], 35.0)
			kit.quad(b0, _pt(ang[i], ra0, z0), _pt(ang[i + 1], ra1, z1), b1, cor, cor, cor, cor)

# ---------- voo ----------
## Onde a pedra está no ar: {"p": chão, "z": altura}.
func voo(h: Dictionary) -> Dictionary:
	var u: float = h["age"] / h["telegraph"]
	var c := Vector2(FakeCam.CX, FakeCam.CY)
	return {"p": c + (alvo(h) - c) * pow(u, 1.4), "z": 70.0 * (1.0 - u * u) + 8.0}

func caindo(h: Dictionary, m: Dictionary) -> void:
	var w := voo(h)
	var esc := kit.escala(w["p"])
	var c := kit.tela(w["p"], w["z"])
	if esc <= 0.0 or c.x < -60.0 or c.x > 420.0:
		return
	var r: float = RAIO_PROJETIL * esc * minf(1.0, 0.4 + h["age"] * 6.0)
	var t := fx.tema()
	# rastro curto: fita que afina pelo caminho já feito
	var cam: Array[Vector2] = [c]
	for i in range(1, 5):
		var ha := {"age": maxf(0.0, h["age"] - 0.035 * i), "telegraph": h["telegraph"], "angle": h["angle"]}
		var wa := voo(ha)
		cam.append(kit.tela(wa["p"], wa["z"]))
	var dir := (cam[0] - cam[1]).angle() if cam[0].distance_to(cam[1]) > 0.05 else PI / 2.0
	var mat := EfeitosConfig.material(fx.id_inimigo())
	if cam[0].distance_to(cam[4]) > r * 0.5:
		var cores: Array[Color] = [Particulas.contorno(t), t["borda"].lerp(t["corpo"], 0.6), t["nucleo"]]
		for j in range(3):
			var e := PackedVector2Array()
			var f := PackedVector2Array()
			var fim := 5 if j < 2 else 4
			for i in range(fim):
				var dd := cam[maxi(0, i - 1)] - cam[mini(4, i + 1)]
				var nn := Vector2(-dd.y, dd.x).normalized()
				var l: float = r * [0.86, 0.6, 0.3][j] * (1.0 - float(i) / (fim - 1))
				e.append(cam[i] + nn * l)
				f.append(cam[i] - nn * l)
			kit.faixa(e, f, cores[j], cores[j])
	var s: int = m["sem"]
	PedraProjetil.desenhar(kit, mat, c, r, h["age"] * (7.0 if s % 2 == 0 else -7.0) + s, dir, t, s, h["age"])
