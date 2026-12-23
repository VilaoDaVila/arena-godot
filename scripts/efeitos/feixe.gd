class_name EfeitoFeixe
extends Efeito
## Feixe (kind "beam"): setor no chão, de h["angle"] - h["width"] a h["angle"] + h["width"], do centro à borda da arena.
## Dano durante GameConfig.ACTIVE_BEAM (0,18 s); a regra tira o golpe da lista 0,3 s depois de sair.
## Aviso igual para todos; no golpe, uma rajada do inimigo para fora com a forma do material (FeixeFormas).

const R := GameConfig.ARENA_RADIUS
const CHEGA := 0.075   # s para a rajada ir do inimigo à borda (a área toda já aparece no primeiro quadro)
const SOME := 0.3      # s desde o golpe em que a rajada acaba de se desfazer
const MARCA := 0.6     # s desde o golpe em que a marca escura some
const FILEIRAS := [80.0, 130.0, 178.0, 222.0]  # onde nascem os dentes de pé

var _marcas: Array = []  # {"ang", "larg", "a": idade, "sem"}

func limpar() -> void:
	_marcas = []

func tick(dt: float) -> void:
	for q in _marcas:
		q["a"] += dt
	_marcas = _marcas.filter(func(q): return q["a"] < MARCA)

func bateu(h: Dictionary) -> void:
	var a: float = h["angle"]
	var w: float = h["width"]
	_marcas.append({"ang": a, "larg": w, "a": 0.0, "sem": hash(a) & 0xffff})
	var tema := fx.tema()
	for i in range(clampi(roundi(w * 40.0), 6, 14)):
		var t := a + randf_range(-w, w) * 0.9
		var v := Vector2(cos(t), sin(t)) * randf_range(110.0, 260.0)
		fx.part.soltar(tema["forma"], kit.polar(t, randf_range(70.0, 215.0)), 3.0, v, randf_range(40.0, 110.0),
			{"vida": randf_range(0.25, 0.45), "tam": randf_range(2.0, 4.0)})
	if EfeitosConfig.material(fx.id_inimigo()) in ["areia", "cinza"]:  # nuvem rasteira que a rajada levanta
		for i in range(7):
			var t := a + w * (2.0 * (i + randf()) / 7.0 - 1.0)
			fx.part.soltar("fumaca", kit.polar(t, randf_range(120.0, 218.0)), 3.0, Vector2(cos(t), sin(t)) * 60.0, 12.0,
				{"vida": randf_range(0.3, 0.45), "tam": randf_range(8.0, 13.0), "peso": 20.0})

# ---------- medidas ----------
## Fora da tela? (com 3 a 6 feixes ao mesmo tempo, vários ficam de lado)
func _fora(a: float, w: float) -> bool:
	var esq := true
	var dire := true
	for p in [kit.tela(kit.polar(a, 0.0)), kit.tela(kit.polar(a - w, R)), kit.tela(kit.polar(a + w, R)), kit.tela(kit.polar(a, R))]:
		esq = esq and p.x < -30.0
		dire = dire and p.x > FakeCam.W + 30.0
	return esq or dire

func _lados(a: float, w: float) -> int:
	return maxi(4, ceili(w * (15.0 if _longe(a) else 32.0)))

## Feixe do lado ou atrás do inimigo: pequeno na tela, então desenho simples (não polui e pesa pouco).
func _longe(a: float) -> bool:
	return kit.prof(kit.polar(a, R * 0.7)) > 210.0

## Borda real da área, fina quando está longe.
func _borda(a: float, w: float, fora: float, dentro: float, cor: Color) -> void:
	var e := 0.55 if _longe(a) else 1.0
	var pts := _contorno(a, w)
	kit.linha(pts, fora * e, EfeitosConfig.PERIGO_FORA, true)
	kit.linha(pts, dentro * e, cor, true)

func _frente(t: float) -> float:
	return R * clampf((t + 0.035) / CHEGA, 0.0, 1.0)

func _contorno(a: float, w: float) -> PackedVector2Array:
	var pts := PackedVector2Array([kit.tela(kit.polar(a, 0.0))])
	pts.append_array(kit.arco(R, a - w, a + w, _lados(a, w)))
	return pts

## Pedaço do setor entre dois raios.
func _setor(a: float, w: float, r0: float, r1: float, c0: Color, c1: Color) -> void:
	kit.faixa(kit.arco(r0, a - w, a + w, _lados(a, w)), kit.arco(r1, a - w, a + w, _lados(a, w)), c0, c1)

# ---------- chão ----------
func restos() -> void:
	for q in _marcas:
		var t: float = q["a"]
		if t < GameConfig.ACTIVE_BEAM or _fora(q["ang"], q["larg"]):
			continue
		var f := 1.0 - (t - GameConfig.ACTIVE_BEAM) / (MARCA - GameConfig.ACTIVE_BEAM)
		var cor := Color(EfeitosConfig.PERIGO_FORA, 0.55 * minf(1.0, f * 1.6))
		var n := clampi(roundi(q["larg"] * 16.0), 3, 7)
		for i in range(n):  # sulcos que afinam
			var s1 := FxKit.acaso(q["sem"], i)
			var ang: float = q["ang"] + q["larg"] * 0.8 * (2.0 * (i + 0.5) / n - 1.0)
			var lw: float = q["larg"] / n * 0.6 * f
			var r0 := 60.0 + 60.0 * s1
			var r1 := 175.0 + 50.0 * FxKit.acaso(q["sem"], i + 20)
			var rm := lerpf(r0, r1, 0.6)
			var p0 := kit.tela(kit.polar(ang, r0))
			var p1 := kit.tela(kit.polar(ang, r1))
			var m0 := kit.tela(kit.polar(ang - lw, rm))
			var m1 := kit.tela(kit.polar(ang + lw, rm))
			kit.tri(p0, m0, m1, cor, cor, cor)
			kit.tri(m0, p1, m1, cor, cor, cor)

func chao(h: Dictionary, m: Dictionary) -> void:
	if _fora(h["angle"], h["width"]):
		return
	if m["vivo"]:
		_golpe(h, m)
	else:
		_aviso(h, m)

func _aviso(h: Dictionary, m: Dictionary) -> void:
	var a: float = h["angle"]
	var w: float = h["width"]
	var u: float = m["u"]
	var verm := EfeitosConfig.PERIGO
	var clarao := clampf(1.0 + m["depois"] / EfeitosConfig.CLARAO_FINAL, 0.0, 1.0)
	_setor(a, w, 0.0, R, Color(verm, 0.12), Color(verm, 0.2))
	var rf := R * u
	var viva := Color(verm.lerp(EfeitosConfig.PERIGO_BORDA, 0.35), 0.9)
	_setor(a, w, 0.0, rf, Color(verm.darkened(0.25), 0.5), Color(verm, 0.62))
	_setor(a, w, maxf(0.0, rf - 16.0), rf, Color(verm, 0.0), viva)
	# setas discretas correndo para fora, mais fortes onde já encheu
	for i in range(0 if _longe(a) else 3):
		var s := fposmod(i / 3.0 + h["age"] * 0.9, 1.0)
		var r := 50.0 + s * (R - 60.0)
		_seta(a, w * 0.6, r, Color(EfeitosConfig.PERIGO_BORDA, (0.5 if r < rf else 0.2) * sin(s * PI)))
	_borda(a, w, 5.0, lerpf(1.9, 3.0, clarao), EfeitosConfig.PERIGO_BORDA.lerp(EfeitosConfig.PERIGO_CLARAO, clarao))

func _seta(a: float, w: float, r: float, cor: Color) -> void:
	var e := PackedVector2Array(); var d := PackedVector2Array()
	for k in [-1.0, 0.0, 1.0]:
		var bico: float = 22.0 * (1.0 - absf(k))
		e.append(kit.tela(kit.polar(a + w * k, r + bico - 9.0)))
		d.append(kit.tela(kit.polar(a + w * k, r + bico)))
	kit.faixa(e, d, cor, cor)

func _golpe(h: Dictionary, m: Dictionary) -> void:
	var a: float = h["angle"]
	var w: float = h["width"]
	var t: float = m["depois"]
	var fam := FeixeFormas.familia(fx.id_inimigo())
	var tema := fx.tema()
	var some := clampf((t - GameConfig.ACTIVE_BEAM) / (SOME - GameConfig.ACTIVE_BEAM), 0.0, 1.0)
	var rf := _frente(t)
	var longe := _longe(a)
	if some <= 0.0:  # área inteira acesa enquanto fere
		var fundo := EfeitosConfig.PERIGO.lerp(tema["borda"], 0.55 if fam == "jorro" else 0.35)
		_setor(a, w, 0.0, R, fundo, fundo.lerp(EfeitosConfig.PERIGO, 0.6))
		if not longe:
			_veios(a, w, t, m["sem"], fundo.darkened(0.35))
		_borda(a, w, 6.0, 2.6, EfeitosConfig.PERIGO_CLARAO)
	else:  # já passou: escurece enquanto se desfaz
		tema = {"nucleo": (tema["nucleo"] as Color).lerp(tema["corpo"], some), "corpo": (tema["corpo"] as Color).lerp(tema["borda"], some * 0.8), "borda": tema["borda"]}
	var solta := maxf(0.0, t - 0.06) / (SOME - 0.06)  # a parte de trás se solta do inimigo
	if fam == "corte":
		for i in range(0 if longe else 4):  # riscos de velocidade atrás dos cortes
			var x := (i - 1.5) / 1.5 * 0.8
			FeixeFormas.risco(kit, fam, a + w * x, lerpf(20.0, rf, solta), rf * 0.9, w * 0.05 * (1.0 - some), tema, 0.0)
		for i in ([1, 0] if longe else [2, 1, 0]):
			_crescente(a, w * 0.94, minf(R - 3.0 - 38.0 * i, _frente(t - 0.03 * i)), (27.0 - 6.0 * i) * (1.0 - some), tema)
		return
	var n := clampi(roundi(w * (8.0 if longe else 15.0)), 2, 7)
	for i in range(n):
		var s := FxKit.acaso(m["sem"], i)
		var ang := a + w * 0.86 * (2.0 * (i + 0.5) / n - 1.0)
		var r1 := minf(R - 4.0, rf * (0.86 + 0.14 * s))
		var r0 := lerpf(14.0 + 26.0 * s, r1, solta)
		FeixeFormas.risco(kit, fam, ang, r0, r1, w / n * 0.98 * (1.0 - some), tema, s * TAU + t * 20.0)
		if fam == "jorro" and not longe and some < 0.7:
			FeixeFormas.pingo(kit, ang + (s - 0.5) * w / n, minf(R - 8.0, r1 * 0.72 + 50.0 * s), (3.5 + 2.5 * s) * (1.0 - some), tema)

## Riscos escuros do setor aceso, correndo para fora: tira a cara de triângulo liso.
func _veios(a: float, w: float, t: float, sem: int, cor: Color) -> void:
	var n := clampi(roundi(w * 26.0), 4, 9)
	for i in range(n):
		var s := FxKit.acaso(sem, 40 + i)
		var ang := a + w * 0.92 * (2.0 * (i + s) / n - 1.0)
		var r1 := minf(R - 6.0, 120.0 + 90.0 * s + t * 500.0)
		var r0 := 30.0 + t * 400.0 * s
		var lw := w / n * 0.28
		var c := kit.tela(kit.polar(ang, r1))
		kit.tri(kit.tela(kit.polar(ang, r0)), kit.tela(kit.polar(ang - lw, r1 - 22.0)), c, cor, cor, cor)
		kit.tri(kit.tela(kit.polar(ang, r0)), c, kit.tela(kit.polar(ang + lw, r1 - 22.0)), cor, cor, cor)

## Corte: meia-lua com a barriga para fora. O fio claro toca o chão na frente e a crista levanta um pouco atrás.
func _crescente(a: float, w: float, r: float, grossa: float, tema: Dictionary) -> void:
	if grossa < 1.0 or r < 20.0:
		return
	var n := _lados(a, w) + (1 if _longe(a) else 11)
	var centro := kit.tela(Vector2(FakeCam.CX, FakeCam.CY))
	var fora := PackedVector2Array()
	var fio := PackedVector2Array(); var fio2 := PackedVector2Array(); var crista := PackedVector2Array(); var cauda := PackedVector2Array()
	for k in range(n + 1):
		var x := 2.0 * k / n - 1.0
		var f := 1.0 - x * x
		var g := grossa * f
		var re := r * (1.0 - 0.2 * x * x)
		var t := a + w * x
		fio.append(kit.tela(kit.polar(t, re)))
		fio2.append(kit.tela(kit.polar(t, maxf(4.0, re - g * 0.16)), 1.5 * f))
		crista.append(kit.tela(kit.polar(t, maxf(4.0, re - g * 0.5)), 5.5 * f * grossa / 27.0))
		fora.append(fio[k] + (fio[k] - centro).normalized() * 2.0)
		cauda.append(kit.tela(kit.polar(t, maxf(4.0, re - g))))
	kit.faixa(crista, cauda, tema["borda"], Color(tema["borda"], 0.0))  # rastro que se apaga, não uma borda de tigela
	kit.faixa(fio2, crista, tema["corpo"], (tema["corpo"] as Color).lerp(tema["borda"], 0.25))
	kit.faixa(fio, fio2, tema["nucleo"], tema["nucleo"])
	kit.faixa(fora, fio, EfeitosConfig.PERIGO_FORA, EfeitosConfig.PERIGO_FORA)

# ---------- de pé ----------
## Dentes baixos que brotam quando a rajada passa. Perto do arqueiro ficam na altura da bota, para não cobri-lo.
func em_pe(h: Dictionary, m: Dictionary, passe: int) -> void:
	var t: float = m["depois"]
	if not m["vivo"] or t > SOME or _fora(h["angle"], h["width"]):
		return
	var a: float = h["angle"]
	var w: float = h["width"]
	var fam := FeixeFormas.familia(fx.id_inimigo())
	if fam == "corte":
		return  # o corte já tem volume e não tem dentes
	var tema := fx.tema()
	var pa: float = fx.view.battle.player["angle"]
	for j in ([1, 3] if _longe(a) else range(FILEIRAS.size())):
		var r: float = FILEIRAS[j]
		var idade := t + 0.035 - r / R * CHEGA
		if idade <= 0.0:
			continue
		var alt := minf(1.0, idade / 0.03) * (1.0 - clampf((t - 0.12) / (SOME - 0.12), 0.0, 1.0))
		var n := maxi(1, roundi(w * r / (20.0 if fam == "jorro" else 15.0)))
		if _longe(a):
			n = mini(n, 2)
		for i in range(n):
			var s := FxKit.acaso(m["sem"] + j * 31, i)
			var x := 2.0 * (i + 0.5 + (s - 0.5) * 0.4) / n - 1.0
			var ang := a + w * 0.92 * x
			var p := kit.polar(ang, r + (s - 0.5) * 14.0)
			if fx.passe_de(p) != passe:
				continue
			var teto := 10.0 if absf(angle_difference(ang, pa)) < 0.13 else 24.0
			var k := kit.escala(p)
			var b := kit.tela(p)
			var lado := signf(b.x - kit.tela(Vector2(FakeCam.CX, FakeCam.CY)).x)
			FeixeFormas.dente(kit, fam, b, teto * (0.6 + 0.4 * s) * alt * k, (3.0 + 2.0 * s) * k, lado * 6.0 * k * absf(x), tema, s * TAU + t * 25.0)
