class_name EfeitoGiro
extends Efeito
## Giro (kind "sweep"): lâmina reta do centro à borda. No aviso fica parada em h["start"]; depois gira no sentido
## h["dir"] a GameConfig.SWEEP_SPEED rad/s (ângulo atual em h["angle"]) por 1,4 s. Acerta a até SWEEP_HIT_ANGLE (0,12 rad)
## do arqueiro e se pula (altura JUMP_CLEAR = 14).
## A cunha desenhada tem exatamente essa largura; o rastro atrás é escuro e quebrado, porque não fere.

const R := GameConfig.ARENA_RADIUS
const MEIA := GameConfig.SWEEP_HIT_ANGLE
const DURA := 1.4
const ALTURA := 10.0   # menor que JUMP_CLEAR: lê como "pule"
const FANTASMA := 0.8  # rad de arco no aviso, sumindo aos poucos
const RASTRO := 0.35   # ~20 graus atrás da lâmina
const RAIOS := [10.0, 35.0, 60.0, 82.0, 104.0, 126.0, 146.0, 166.0, 184.0, 200.0, 210.0, 218.0, 225.0, 230.0, 233.5, R]
const SOBRA := 0.25    # s para a lâmina se desfazer no fim

var _ativos: Array = []  # {"h", "fim": -1 ou s desde o fim, "conta": partículas a soltar}

func limpar() -> void:
	_ativos = []

func bateu(h: Dictionary) -> void:
	_ativos.append({"h": h, "fim": -1.0, "conta": 0.0})

func tick(dt: float) -> void:
	for q in _ativos:
		if q["fim"] >= 0.0:
			q["fim"] += dt
			continue
		var h: Dictionary = q["h"]
		if not fx.view.battle.hazards.any(func(o): return is_same(o, h)):
			q["fim"] = 0.0
			continue
		q["conta"] += dt * 38.0
		while q["conta"] >= 1.0:
			q["conta"] -= 1.0
			_soltar(h)
	_ativos = _ativos.filter(func(q): return q["fim"] < SOBRA)

## Lascas saindo do fio, para a frente e para fora, mais perto da ponta.
func _soltar(h: Dictionary) -> void:
	var a: float = h["angle"] + h["dir"] * MEIA * 0.7
	var r := R * sqrt(randf_range(0.2, 0.95))
	var fora := Vector2(cos(a), sin(a))
	var lado := Vector2(-fora.y, fora.x) * float(h["dir"])
	fx.part.soltar(fx.tema()["forma"], kit.polar(a, r), 3.0, lado * randf_range(-30.0, 90.0) + fora * randf_range(20.0, 90.0),
		randf_range(35.0, 90.0), {"vida": randf_range(0.25, 0.5), "tam": randf_range(1.6, 3.2)})

# ---------- aviso ----------
func _cunha(a: float, r0: float, r1: float, c0: Color, c1: Color) -> void:
	kit.faixa(kit.arco(r0, a - MEIA, a + MEIA, 4), kit.arco(r1, a - MEIA, a + MEIA, 4), c0, c1)

func _aviso(h: Dictionary, m: Dictionary) -> void:
	var a: float = h["start"]
	var d := float(h["dir"])
	var u: float = m["u"]
	var clarao := clampf(1.0 + m["depois"] / EfeitosConfig.CLARAO_FINAL, 0.0, 1.0)
	var verm := EfeitosConfig.PERIGO
	# arco fantasma: por onde a lâmina vai passar, some no sentido do giro
	var ini := a + d * MEIA
	for i in range(4):
		var c0 := Color(verm, 0.6 * (1.0 - i / 4.0))
		var c1 := Color(verm, 0.6 * (1.0 - (i + 1) / 4.0))
		kit.quad(kit.tela(kit.polar(ini + d * FANTASMA * i / 4.0, 20.0)), kit.tela(kit.polar(ini + d * FANTASMA * i / 4.0, R)),
			kit.tela(kit.polar(ini + d * FANTASMA * (i + 1) / 4.0, R)), kit.tela(kit.polar(ini + d * FANTASMA * (i + 1) / 4.0, 20.0)), c0, c0, c1, c1)
	# setas em pé sobre o chão, no sentido do giro: acendem uma a uma até o golpe
	for i in range(3):
		var acesa := clampf(u * 3.6 - i, 0.0, 1.0)
		var cor := Color(verm, 0.75).lerp(EfeitosConfig.PERIGO_BORDA.lerp(EfeitosConfig.PERIGO_CLARAO, clarao), acesa)
		_seta(ini + d * (0.16 + 0.27 * i), 125.0, d, cor, 1.0 + 0.25 * sin(acesa * PI))
	# a lâmina carregando, do inimigo para fora
	_cunha(a, 0.0, R, Color(verm, 0.2), Color(verm, 0.25))
	_cunha(a, 0.0, R * u, Color(verm, 0.75), Color(verm.lerp(EfeitosConfig.PERIGO_BORDA, 0.4), 0.95))
	var pts := PackedVector2Array([kit.tela(kit.polar(a, 0.0))])
	pts.append_array(kit.arco(R, a - MEIA, a + MEIA, 4))
	kit.linha(pts, 5.0, Color(EfeitosConfig.PERIGO_FORA, 0.85), true)
	# altura da lâmina: baixa, dá para pular
	var chao_l := PackedVector2Array(); var topo := PackedVector2Array()
	for q in [0.0, 0.3, 0.6, 0.85, 1.0]:
		var pr := kit.polar(a, lerpf(14.0, R, u * q))
		chao_l.append(kit.tela(pr))
		topo.append(kit.tela(pr, ALTURA * sqrt(1.0 - q * q) * 0.9))
	kit.faixa(chao_l, topo, verm, verm.lerp(EfeitosConfig.PERIGO_BORDA, 0.45))
	kit.linha(topo, 1.6, EfeitosConfig.PERIGO_BORDA.lerp(EfeitosConfig.PERIGO_CLARAO, clarao))
	kit.linha(pts, lerpf(1.8, 2.8, clarao), EfeitosConfig.PERIGO_BORDA.lerp(EfeitosConfig.PERIGO_CLARAO, clarao), true)

## Seta em V de frente para a tela: no chão visto de lado ela ficaria achatada demais.
func _seta(a: float, r: float, d: float, cor: Color, tam: float) -> void:
	var p := kit.polar(a, r)
	var c := kit.tela(p, 6.0)
	var x := 8.5 * kit.escala(p) * tam
	var rumo := (kit.tela(kit.polar(a + d * 0.1, r), 6.0) - c).normalized()
	var nn := Vector2(-rumo.y, rumo.x)
	for passo in [1, 0]:  # contorno escuro e depois a seta
		var g: float = 1.6 * passo
		var e := PackedVector2Array([c - rumo * (x * 0.6 + g) - nn * (x + g), c + rumo * (x * 0.3 - g), c - rumo * (x * 0.6 + g) + nn * (x + g)])
		var f := PackedVector2Array([c + rumo * g - nn * (x + g), c + rumo * (x * 0.95 + g * 1.6), c + rumo * g + nn * (x + g)])
		var k := EfeitosConfig.PERIGO_FORA if passo == 1 else cor
		kit.faixa(e, f, k, k)

# ---------- golpe ----------
func chao(h: Dictionary, m: Dictionary) -> void:
	if not m["vivo"]:
		_aviso(h, m)
		return
	_rastro(h, minf(RASTRO, m["depois"] * GameConfig.SWEEP_SPEED), 1.0, m["sem"])
	# sombra baixa na frente do fio
	var a: float = h["angle"]
	var d := float(h["dir"])
	var s0 := PackedVector2Array(); var s1 := PackedVector2Array()
	for r in RAIOS:
		s0.append(kit.tela(kit.polar(a, r)))
		s1.append(kit.tela(kit.polar(a + d * MEIA, r) + Vector2(-sin(a), cos(a)) * d * 5.0))
	kit.faixa(s0, s1, Color(0.0, 0.0, 0.0, 0.7), Color(0.0, 0.0, 0.0, 0.45))

## Riscos curvos que seguem a lâmina, afinam e se quebram.
func _rastro(h: Dictionary, abre: float, forca: float, sem: int) -> void:
	if abre < 0.02 or forca <= 0.0:
		return
	var tema := fx.tema()
	var d := float(h["dir"])
	var ini: float = h["angle"] - d * MEIA * 0.6
	for i in range(6):
		var s := FxKit.acaso(sem, i)
		var r := 66.0 + i * 31.0
		var comp := (abre + MEIA * 0.6) * (0.55 + 0.45 * s) * (0.6 + 0.4 * i / 5.0)
		var g := (7.0 + 5.0 * s) * forca
		var fora := PackedVector2Array(); var dentro := PackedVector2Array(); var meio := PackedVector2Array()
		for k in range(6):
			var q := k / 5.0
			var t := ini - d * comp * q
			fora.append(kit.tela(kit.polar(t, r + g * (1.0 - q))))
			meio.append(kit.tela(kit.polar(t, r + g * 0.2 * (1.0 - q))))
			dentro.append(kit.tela(kit.polar(t, r - g * (1.0 - q))))
		var c := Color((tema["corpo"] as Color).lerp(tema["borda"], 0.35), 0.85 * forca)
		kit.faixa(fora, meio, c, c)
		kit.faixa(meio, dentro, Color(tema["borda"], 0.85 * forca), Color(tema["borda"], 0.85 * forca))

func restos() -> void:
	for q in _ativos:
		if q["fim"] >= 0.0:
			var f: float = 1.0 - q["fim"] / SOBRA
			_rastro(q["h"], RASTRO * f, f, 7)

func em_pe(h: Dictionary, m: Dictionary, passe: int) -> void:
	if not m["vivo"]:
		return
	var a: float = h["angle"]
	var d := float(h["dir"])
	var t: float = m["depois"]
	var fam := FeixeFormas.familia(fx.id_inimigo())
	var tema := fx.tema()
	var alt := ALTURA * minf(1.0, 0.4 + t / 0.06) * clampf((DURA - t) / 0.12, 0.25, 1.0)
	var borda: Color = tema["borda"]
	var corpo: Color = tema["corpo"]
	# trechos desta profundidade
	var fio := PackedVector2Array(); var fio2 := PackedVector2Array()
	var crista := PackedVector2Array(); var costas := PackedVector2Array(); var base := PackedVector2Array()
	for i in range(RAIOS.size()):
		var r: float = RAIOS[i]
		var aqui := fx.passe_de(kit.polar(a, r)) == passe
		var antes := i > 0 and fx.passe_de(kit.polar(a, RAIOS[i - 1])) == passe
		if not aqui and not antes:
			continue
		var ponta := sqrt(clampf((R - r) / 30.0, 0.0, 1.0))  # fecha em bico só depois do arqueiro
		var viva := 0.0 if fam == "corte" else sin(i * 2.4 + t * 16.0)  # a frente e a crista ondulam
		var z := alt * minf(1.0, r / 60.0) * ponta * (1.0 + 0.22 * viva)
		var f := MEIA * (1.0 - 0.07 * (1.0 + viva)) if fam != "corte" else MEIA
		fio.append(kit.tela(kit.polar(a + d * f, r)))
		fio2.append(kit.tela(kit.polar(a + d * lerpf(f, f * 0.74, ponta), r), z * 0.22))
		crista.append(kit.tela(kit.polar(a + d * lerpf(f, MEIA * 0.15, ponta), r), z))
		costas.append(kit.tela(kit.polar(a + d * lerpf(f, -MEIA * 0.45, ponta), r), z * 0.5))
		base.append(kit.tela(kit.polar(a + d * lerpf(f, -MEIA, ponta), r)))
	if fio.size() > 1:
		kit.linha(fio, 5.0, EfeitosConfig.PERIGO_FORA)
		kit.linha(base, 3.0, EfeitosConfig.PERIGO_FORA)
		kit.faixa(costas, base, borda, borda)
		kit.faixa(crista, costas, corpo.lerp(borda, 0.6), corpo.lerp(borda, 0.75))
		kit.faixa(fio2, crista, corpo, corpo.lerp(borda, 0.15))
		kit.faixa(fio, fio2, tema["nucleo"], tema["nucleo"])
		kit.linha(crista, 1.4, tema["nucleo"])
		if fam == "corte":  # sulco da lâmina
			var sulco := PackedVector2Array()
			for i in range(fio2.size()):
				sulco.append(fio2[i].lerp(crista[i], 0.55))
			kit.linha(sulco, 1.6, borda)
	_detalhe(a, d, alt, t, passe, fam, m["sem"], tema)

## O que muda por material: brilho que corre no aço, crista de dentes nos outros.
func _detalhe(a: float, d: float, alt: float, t: float, passe: int, fam: String, sem: int, tema: Dictionary) -> void:
	if fam == "corte":
		var r := 40.0 + fposmod(t * 420.0, 230.0)
		if r < 200.0 and fx.passe_de(kit.polar(a, r)) == passe:
			kit.quad(kit.tela(kit.polar(a + d * MEIA * 0.74, r)), kit.tela(kit.polar(a + d * MEIA * 0.74, r + 5.0)),
				kit.tela(kit.polar(a + d * MEIA * 0.15, r + 24.0), alt), kit.tela(kit.polar(a + d * MEIA * 0.15, r + 14.0), alt),
				tema["nucleo"], tema["nucleo"], tema["nucleo"], tema["nucleo"])
		return
	for i in range(8):
		var s := FxKit.acaso(sem, i)
		var p := kit.polar(a + d * MEIA * 0.1, 46.0 + i * 23.0 + 6.0 * s)
		if fx.passe_de(p) != passe:
			continue
		var k := kit.escala(p)
		if fam == "jorro":  # bolhas na crista, sem dentes
			var c := kit.tela(p, alt * 0.8)
			var b := (2.0 + 2.6 * s) * k * alt / ALTURA
			kit.disco(c, b + 1.1, b * 0.8 + 1.1, 8, tema["borda"], tema["borda"])
			kit.disco(c, b, b * 0.8, 8, tema["corpo"], tema["corpo"])
			kit.disco(c - Vector2(b, b) * 0.3, b * 0.3, b * 0.24, 5, tema["nucleo"], tema["nucleo"])
			continue
		var frente := kit.tela(kit.polar(a + d * 0.1, 150.0)).x - kit.tela(kit.polar(a, 150.0)).x
		var cai := clampf(frente / 12.0, -1.0, 1.0)  # a ponta tomba para onde a lâmina vai
		FeixeFormas.dente(kit, fam, kit.tela(p, alt * 0.6), (7.0 + 5.0 * s) * k * alt / ALTURA, (4.0 + 2.0 * s) * k, cai * 8.0 * k, tema, s * TAU + t * 14.0)
