class_name EfeitoOnda
extends Efeito
## Ondas que saem do centro. Raio atual em h["radius"] (de 50 a 255 em ~0,63 s); acerta quando passa pelo arqueiro
## (raio 200, tolerância RING_THICKNESS = 12).
## "ring": baixa, se pula: faixa âmbar com setas para cima, depois uma crista baixa.
## "gapring": alta, NÃO se pula: roxo com hastes, depois uma parede; é segura só na brecha, de h["gap"] - h["gap_width"]
## a + h["gap_width"], marcada por dois postes. As silhuetas de cada material estão em OndaCrista.

const SEG := 48             # divisões do anel
const ALT_BAIXA := 13.0     # ponta da onda baixa (o arqueiro passa a 14)
const ALT_PAREDE := 40.0
const FRENTE := 9.0         # do meio da onda até o pé da frente
const COSTAS := 11.0
const QUEBRA := 226.0       # daqui até 248 a onda se desfaz (a borda da arena é 235; a regra remove em 255)

var _ondas: Array = []  # [{h, orbita, borda, e: pontos do quadro}]

func limpar() -> void:
	_ondas.clear()

func _dados(h: Dictionary) -> Dictionary:
	for o in _ondas:
		if is_same(o["h"], h):
			return o
	var n := {"h": h, "orbita": false, "borda": false, "e": []}
	_ondas.append(n)
	return n

func _baixa(h: Dictionary) -> bool:
	return h["kind"] == "ring"

# ---------- partículas ----------
func tick(_dt: float) -> void:
	var golpes := fx.view.battle.hazards
	_ondas = _ondas.filter(func(o): return golpes.any(func(g): return is_same(g, o["h"])))
	for o in _ondas:
		var r: float = o["h"]["radius"]
		if not o["orbita"] and r >= 185.0:
			o["orbita"] = true
			_espirra(o["h"], r, 10, 0.55)
		if not o["borda"] and r >= QUEBRA + 4.0:
			o["borda"] = true
			_espirra(o["h"], r, 18, 0.9)

func bateu(h: Dictionary) -> void:
	_espirra(h, GameConfig.RING_START_RADIUS, 16, 1.0)

## Partículas em volta do anel. Perto da borda e da órbita, só no lado que aparece na tela.
func _espirra(h: Dictionary, r: float, n: int, forca: float) -> void:
	var tema := _tema(h)
	var ang: float = fx.view.battle.player["angle"]
	for i in range(n):
		var a := i * TAU / n + randf() * 0.3
		if r > 100.0:
			a = ang + (randf_range(-0.42, 0.42) if i % 2 == 0 else PI + randf_range(-0.9, 0.9))
		if not _baixa(h) and Battle.angle_distance(a, h["gap"]) < h["gap_width"] + 0.05:
			continue
		var dir := Vector2(cos(a), sin(a))
		fx.part.soltar(EfeitosConfig.MATERIAIS[_material()]["forma"], kit.polar(a, r), randf_range(2.0, 8.0), dir * randf_range(30.0, 90.0) * forca,
			randf_range(35.0, 85.0) * forca, {"vida": randf_range(0.3, 0.55), "tam": randf_range(1.6, 3.2), "tema": tema})

func _material() -> String:
	return EfeitosConfig.material(fx.id_inimigo())

## Cores do golpe: as do inimigo; na parede, puxadas para o roxo que o jogador já conhece.
func _tema(h: Dictionary) -> Dictionary:
	var t := fx.tema()
	if _baixa(h):
		return t
	return {"nucleo": (t["nucleo"] as Color).lerp(EfeitosConfig.PAREDE_BORDA, 0.75),
		"corpo": (t["corpo"] as Color).lerp(EfeitosConfig.PAREDE, 0.9),
		"borda": (t["borda"] as Color).lerp(Color("#32104f"), 0.7), "forma": t["forma"]}

# ---------- no chão ----------
func chao(h: Dictionary, m: Dictionary) -> void:
	if not m["vivo"]:
		if _baixa(h):
			_aviso_faixa(h, m, EfeitosConfig.PERIGO, EfeitosConfig.PERIGO_BORDA, 0.0, TAU)
		else:
			var gw: float = h["gap_width"]
			_corredor(h, 50.0, 1.0 if not _parede_antes(h) else 0.35)
			_aviso_faixa(h, m, Color("#6d2a9e"), EfeitosConfig.PAREDE_BORDA, h["gap"] + gw, h["gap"] + TAU - gw)
		return
	var r: float = h["radius"]
	if r <= 0.0:
		return
	if not _baixa(h) and r < 215.0:
		_corredor(h, r, 1.0 - smoothstep(195.0, 215.0, r))
	_rastro(h, m, r)

## Outra parede ainda não passou do arqueiro? Então a brecha DELA é a que vale agora.
func _parede_antes(h: Dictionary) -> bool:
	for g in fx.view.battle.hazards:
		if g["kind"] == "gapring" and not is_same(g, h) and g["age"] >= g["telegraph"] and g["radius"] < 212.0:
			return true
	return false

## Faixa onde a onda acerta (raio 200, 12 para cada lado) e a energia que se junta no centro.
func _aviso_faixa(h: Dictionary, m: Dictionary, cheio: Color, borda: Color, a0: float, a1: float) -> void:
	var u: float = m["u"]
	var r := GameConfig.ORBIT_RADIUS
	var g := GameConfig.RING_THICKNESS
	var fecha: bool = h["telegraph"] - h["age"] < EfeitosConfig.CLARAO_FINAL
	var cb := EfeitosConfig.PERIGO_CLARAO if fecha else borda
	if m["seguinte"] and not fecha:
		cb = borda.lerp(EfeitosConfig.PERIGO_CLARAO, 0.5 + 0.5 * sin(h["age"] * 12.0))
	var fora := kit.arco(r + g, a0, a1, SEG)
	var dentro := kit.arco(r - g, a0, a1, SEG)
	var escuro := Color(EfeitosConfig.PERIGO_FORA, 0.8)  # passa 2,5 da borda: é o contorno escuro
	_fita(kit.arco(r + g + 2.5, a0, a1, SEG), kit.arco(r - g - 2.5, a0, a1, SEG), escuro, escuro)
	# o preenchimento cresce do meio para as duas bordas e as toca quando a onda sai
	var c2 := Color(cheio, 0.9)
	_fita(kit.arco(r + g * u, a0, a1, SEG), kit.arco(r - g * u, a0, a1, SEG), c2, c2)
	for linha: PackedVector2Array in [fora, dentro]:
		_fio(linha, 2.6 if fecha else 1.9, cb)
	# riscos que correm para o centro
	var n := 18
	for i in range(n):
		var a := i * TAU / n + 0.4 * FxKit.acaso(m["sem"], i)
		if not _baixa(h) and Battle.angle_distance(a, h["gap"]) < h["gap_width"]:
			continue
		var f := fposmod(u * 1.7 + FxKit.acaso(m["sem"], i + 50), 1.0)
		var r1 := lerpf(130.0, 48.0, f)
		var r2 := r1 + 26.0 * (1.0 - f * 0.5)
		var w := 0.045 * u
		var p1 := kit.tela(kit.polar(a, r2))
		kit.tri(kit.tela(kit.polar(a - w, r1)), kit.tela(kit.polar(a + w, r1)), p1, Color(cb, 0.85 * f), Color(cb, 0.85 * f), Color(cb, 0.0))
	var nasce := kit.arco(GameConfig.RING_START_RADIUS, a0, a1, 28)
	_fio(nasce, 4.5, Color(EfeitosConfig.PERIGO_FORA, u))
	_fio(nasce, 1.0 + 1.6 * u, Color(cb, u))

## Linha leve de borda macia (4 triângulos por trecho, só o que aparece na tela).
func _fio(pts: PackedVector2Array, larg: float, cor: Color) -> void:
	var w := larg * 0.5 + 0.4
	var z := Color(cor, 0.0)
	var c2 := Color(cor, minf(1.0, cor.a))
	var n := PackedVector2Array()
	for i in range(pts.size()):
		var d := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		n.append(Vector2(-d.y, d.x) * w)
	for i in range(pts.size() - 1):
		if _na_tela(pts[i]) or _na_tela(pts[i + 1]):
			kit.quad(pts[i] + n[i], pts[i + 1] + n[i + 1], pts[i + 1], pts[i], z, z, c2, c2)
			kit.quad(pts[i], pts[i + 1], pts[i + 1] - n[i + 1], pts[i] - n[i], c2, c2, z, z)

## Faixa lisa, só o que aparece na tela.
func _fita(a: PackedVector2Array, b: PackedVector2Array, ca: Color, cb: Color) -> void:
	for i in range(a.size() - 1):
		if _na_tela(a[i]) or _na_tela(a[i + 1]):
			kit.quad(a[i], a[i + 1], b[i + 1], b[i], ca, ca, cb, cb)

## Caminho seguro da brecha: as duas laterais exatas e um piso bem discreto.
func _corredor(h: Dictionary, r0: float, forca: float) -> void:
	var a: float = h["gap"]
	var gw: float = h["gap_width"]
	var s := EfeitosConfig.SEGURO
	var r1 := GameConfig.ARENA_RADIUS - 4.0
	kit.faixa(kit.arco(r1, a - gw, a + gw, 10), kit.arco(r0, a - gw, a + gw, 10), Color(s, 0.15 * forca), Color(s, 0.07 * forca))
	for lado in [-1.0, 1.0]:
		var l := PackedVector2Array([kit.tela(kit.polar(a + gw * lado, r0)), kit.tela(kit.polar(a + gw * lado, r1))])
		kit.linha(l, 1.6, Color(EfeitosConfig.PERIGO_FORA, forca), false, 5.0)
		kit.linha(l, 0.8, Color(s, 0.9 * forca), false, 2.6)

## Sombra na frente da onda, fio claro no pé e rastro escuro rasgado atrás.
func _rastro(h: Dictionary, m: Dictionary, r: float) -> void:
	var q := _quebra(r)
	var a0 := 0.0
	var a1 := TAU
	if not _baixa(h):
		a0 = h["gap"] + h["gap_width"]
		a1 = h["gap"] + TAU - h["gap_width"]
	var f := 1.0 - q
	var t := _tema(h)
	var pe := kit.arco(r + FRENTE, a0, a1, SEG)
	_fita(pe, kit.arco(r + FRENTE + (13.0 if _baixa(h) else 20.0), a0, a1, SEG), Color(0, 0, 0, 0.55 * f), Color(0, 0, 0, 0.0))
	var atras := kit.arco(r - 6.0, a0, a1, SEG)
	var esc := Color(t["borda"], 0.85 * f)
	for i in range(SEG):
		if not (_na_tela(atras[i]) or _na_tela(atras[i + 1])):
			continue
		var l := minf(r - COSTAS - 40.0, 14.0 + 34.0 * FxKit.acaso(m["sem"], i)) * f
		if l <= 0.0:
			continue
		var a := a0 + (a1 - a0) * (i + 0.2 + 0.6 * FxKit.acaso(m["sem"], i + 99)) / SEG
		kit.tri(atras[i], atras[i + 1], kit.tela(kit.polar(a, r - COSTAS - l)), esc, esc, Color(esc, 0.0))
		if i % 3 == 0:  # lasca solta, já descolada
			var c := kit.tela(kit.polar(a, r - COSTAS - l - 5.0))
			var e := absf(atras[i + 1].x - atras[i].x) * 0.16 + 0.6
			kit.disco(c, e, e * 0.45, 4, Color(t["corpo"], 0.7 * f), esc)

func _na_tela(p: Vector2) -> bool:
	return p.x > -30.0 and p.x < 390.0

# ---------- de pé ----------
func em_pe(h: Dictionary, m: Dictionary, passe: int) -> void:
	if not m["vivo"]:
		if _baixa(h):
			_setas(h, m, passe)
		else:
			_hastes(h, m, passe)
			_postes(h, GameConfig.ORBIT_RADIUS, lerpf(0.55, 1.0, minf(1.0, m["u"] * 5.0)), 30.0, passe)
	elif h["radius"] > 0.0:
		_golpe(h, m, passe)

## "Pule": setas para cima ao longo da faixa, subindo.
func _setas(h: Dictionary, m: Dictionary, passe: int) -> void:
	var n := 22
	var sobe := fposmod(h["age"] * 2.4, 1.0)
	var fecha: bool = h["telegraph"] - h["age"] < EfeitosConfig.CLARAO_FINAL
	var cor := EfeitosConfig.PERIGO_CLARAO if fecha else EfeitosConfig.PERIGO_BORDA
	var nasce := minf(1.0, m["u"] * 6.0)
	for i in range(n):
		var p := kit.polar((i + 0.5) * TAU / n, GameConfig.ORBIT_RADIUS)
		if fx.passe_de(p) != passe:
			continue
		var c := kit.tela(p)
		if not _na_tela(c):
			continue
		var k := kit.escala(p) * nasce * (1.0 if passe > 0 else 1.5)
		for j in range(2):
			var z := 3.0 + 7.0 * j + 3.0 * sobe
			var s := (4.6 - 0.8 * j) * k
			var v := PackedVector2Array([c + Vector2(-s, -z * k + s * 0.62), c + Vector2(0.0, -z * k), c + Vector2(s, -z * k + s * 0.62)])
			_seta(v, 1.0 * k + 1.1, 1.0, EfeitosConfig.PERIGO_FORA)
			_seta(v, 1.0 * k, 0.0, cor)

## Seta "^" cheia: v = [esquerda, ponta, direita], meia = metade da espessura, sobra = quanto passa nas pontas.
func _seta(v: PackedVector2Array, meia: float, sobra: float, cor: Color) -> void:
	var x := Vector2(sobra, sobra * 0.6)
	var y := Vector2(0.0, meia)
	kit.faixa(PackedVector2Array([v[0] + Vector2(-x.x, x.y) - y, v[1] - y, v[2] + x - y]),
		PackedVector2Array([v[0] + Vector2(-x.x, x.y) + y, v[1] + y, v[2] + x + y]), cor, cor)

## "Parede": estacas que crescem do chão, fora da brecha.
func _hastes(h: Dictionary, m: Dictionary, passe: int) -> void:
	var n := 40
	var gw: float = h["gap_width"]
	var fecha: bool = h["telegraph"] - h["age"] < EfeitosConfig.CLARAO_FINAL
	var alt := lerpf(7.0, 17.0, m["u"]) * (1.25 if fecha else 1.0)
	if _parede_antes(h):  # não confundir com a brecha da parede que ainda vem
		alt *= 0.35
	var claro := EfeitosConfig.PERIGO_CLARAO if fecha else EfeitosConfig.PAREDE_BORDA
	for i in range(n):
		var p := kit.polar(h["gap"] + gw + (TAU - 2.0 * gw) * (i + 0.7) / (n + 0.4), GameConfig.ORBIT_RADIUS)
		if fx.passe_de(p) != passe:
			continue
		var c := kit.tela(p)
		if not _na_tela(c):
			continue
		var k := kit.escala(p)
		_estaca(c, 1.5 * k, alt * k * (1.0 if i % 2 == 0 else 0.72), EfeitosConfig.PAREDE, claro)

func _estaca(c: Vector2, w: float, alt: float, cor: Color, claro: Color) -> void:
	var o := 1.1
	var e := EfeitosConfig.PERIGO_FORA
	var y := c.y - alt
	kit.leque(c - Vector2(0, alt * 0.5), PackedVector2Array([c + Vector2(-w - o, o), Vector2(c.x - w - o, y + w), Vector2(c.x, y - w - o * 1.6), Vector2(c.x + w + o, y + w), c + Vector2(w + o, o)]), e, e)
	kit.leque(c - Vector2(0, alt * 0.5), PackedVector2Array([c + Vector2(-w, 0), Vector2(c.x - w, y + w), Vector2(c.x, y - w), Vector2(c.x + w, y + w), c + Vector2(w, 0)]), cor, cor)
	kit.quad(c + Vector2(-w, 0), Vector2(c.x - w, y + w), Vector2(c.x, y - w), c, claro, claro, claro, cor)

## Os dois postes nas pontas da brecha (no aviso e andando com a parede).
func _postes(h: Dictionary, r: float, forca: float, alt: float, passe: int) -> void:
	if forca <= 0.02:
		return
	for lado in [-1.0, 1.0]:
		var p := kit.polar(h["gap"] + h["gap_width"] * lado, r)
		if fx.passe_de(p) != passe:
			continue
		var c := kit.tela(p)
		if not _na_tela(c):
			continue
		var k := kit.escala(p)
		var a := alt * k * forca
		_estaca(c, maxf(1.6, 1.9 * k), a, EfeitosConfig.SEGURO.darkened(0.3), EfeitosConfig.SEGURO)
		# losango no topo: a forma diz "poste da brecha" mesmo sem a cor
		var topo := c - Vector2(0, a + 2.0 * k)
		var s := maxf(3.0, 4.2 * k)
		kit.disco(topo, s + 1.6, s * 1.3 + 1.8, 4, EfeitosConfig.PERIGO_FORA, EfeitosConfig.PERIGO_FORA)
		kit.disco(topo, s, s * 1.3, 4, Color.WHITE, EfeitosConfig.SEGURO)

func _quebra(r: float) -> float:
	return clampf((r - QUEBRA) / 22.0, 0.0, 1.0)

func _golpe(h: Dictionary, m: Dictionary, passe: int) -> void:
	var baixa := _baixa(h)
	var r: float = h["radius"]
	var q := _quebra(r)
	var a0 := 0.0
	var a1 := TAU
	if not baixa:
		a0 = h["gap"] + h["gap_width"]
		a1 = h["gap"] + TAU - h["gap_width"]
	var o := _dados(h)
	if passe == 0:  # os pontos do quadro servem para os três passes
		o["e"] = _pontos(r, a0, a1)
	if o["e"].is_empty():
		return
	var meio: PackedVector2Array = o["e"][0]
	var pe: PackedVector2Array = o["e"][1]  # pé do lado que se vê da câmera
	var esc: PackedFloat32Array = o["e"][2]
	var prof: PackedFloat32Array = o["e"][3]
	var t := _tema(h)
	var sem: int = m["sem"]
	var forma := OndaCrista.forma(_material())
	var nasce := lerpf(0.45, 1.0, smoothstep(0.0, 0.09, m["depois"]))
	var alt := (ALT_BAIXA if baixa else ALT_PAREDE) * nasce
	var d0 := fx.prof_do_passe(0) - 0.01
	var d1 := fx.prof_do_passe(1) - 0.01
	var contorno: Color = (t["borda"] as Color).darkened(0.55)
	var fio := EfeitosConfig.PERIGO_CLARAO.lerp(EfeitosConfig.PERIGO_BORDA, 0.5) if baixa else EfeitosConfig.PAREDE_BORDA
	var medio: Color = (t["corpo"] as Color).lerp(t["borda"], 0.45)
	var mat := _material()
	var largo: bool = OndaCrista.FORMA_DO_MATERIAL.get(mat, "placa") in ["placa", "nuvem", "duna", "lingua"]
	var cor2: Color = Color("#6b5a55") if mat == "lava" and baixa else (t["corpo"] as Color).lerp(medio, 0.45)  # lava: pedra e fogo alternados
	for i in range(SEG):
		var d := (prof[i] + prof[i + 1]) * 0.5
		if (0 if d > d0 else (1 if d > d1 else 2)) != passe:
			continue
		if not (_na_tela(meio[i]) or _na_tela(meio[i + 1])):
			continue
		var vivo := 1.0 - q * (0.95 + 1.6 * FxKit.acaso(sem, i))
		if vivo <= 0.25:
			continue
		var k := (esc[i] + esc[i + 1]) * 0.5
		var lado := meio[i + 1] - meio[i]
		var dobra := smoothstep(1.3, 2.0, k)  # dentes extras onde a onda está perto da câmera
		var n := 1 if passe == 0 or dobra <= 0.0 or (largo and not baixa) else 2
		for j in range(n):
			var s := i * 2 + j
			var sorte := FxKit.acaso(sem, s + 200)
			var tam := dobra if j == 1 else 1.0
			var larg := lado / lerpf(1.0, 2.0, dobra if n == 2 else 0.0) * (1.12 if passe < 2 or baixa else 0.58)
			larg *= (0.85 + 0.3 * sorte) * lerpf(1.0, vivo, 0.5)
			var ff := 0.5 if n == 1 else lerpf(0.5, 0.25, dobra) + 0.5 * j
			var alto := alt * k * vivo * tam * (0.72 + 0.28 * FxKit.acaso(sem, s + 400) if baixa else 0.8 + 0.24 * sorte)
			alto *= 1.0 + 0.07 * sin(h["age"] * 26.0 + s * 2.1)
			var torto := (sorte - 0.5) * 0.35
			if not baixa and (i == 0 or i == SEG - 1):  # nada da parede invade a brecha
				larg *= 0.72
				torto = 0.0
			OndaCrista.dente(kit, forma, meio[i].lerp(meio[i + 1], ff), larg, alto, torto,
				clampf(0.7 * k, 0.8, 1.7), t["corpo"] if s % 2 == 0 else cor2, t["nucleo"], contorno)
		# pé contínuo da onda: 2 tons e o fio claro na frente
		var za := (5.0 if baixa else 7.0) * vivo
		var c0 := meio[i] - Vector2(0, za * esc[i])
		var c1 := meio[i + 1] - Vector2(0, za * esc[i + 1])
		var p0 := pe[i].lerp(pe[i + 1], (1.0 - vivo) * 0.35)
		var p1 := pe[i + 1].lerp(pe[i], (1.0 - vivo) * 0.35)
		if vivo < 1.0:  # pedaço solto: vira um caco menor
			c0 = c0.lerp(c1, (1.0 - vivo) * 0.45)
			c1 = c1.lerp(c0, (1.0 - vivo) * 0.25)
			p0 = p0.lerp(c0, (1.0 - vivo) * 0.6)
			p1 = p1.lerp(c1, (1.0 - vivo) * 0.45)
		var x0 := p0.lerp(c0, 0.28 + 0.5 * FxKit.acaso(sem, i + 600))
		var x1 := p1.lerp(c1, 0.28 + 0.5 * FxKit.acaso(sem, i + 601))
		if passe == 0:  # ao fundo basta um pedaço simples
			kit.quad(c0, c1, x1, x0, t["corpo"], t["corpo"], medio, medio)
			kit.quad(x0, x1, p1, p0, t["borda"], t["borda"], t["borda"], t["borda"])
			kit.quad(p0 - Vector2(0, 1), p1 - Vector2(0, 1), p1, p0, fio, fio, fio, fio)
			continue
		var xm := (p0 + p1).lerp(c0 + c1, 0.1 + 0.7 * FxKit.acaso(sem, i + 700)) * 0.5
		kit.quad(c0, c1, p1, p0, t["borda"], t["borda"], t["borda"], t["borda"])
		var cm := (c0 + c1) * 0.5
		kit.quad(c0, cm, xm, x0, t["corpo"], t["corpo"], medio, medio)  # recorte irregular: cacos, não uma fita lisa
		kit.quad(cm, c1, x1, xm, t["corpo"], t["corpo"], medio, medio)
		var gr := Vector2(0, clampf(1.1 * k, 1.0, 3.2) * vivo)
		kit.quad(p0 - gr, p1 - gr, p1, p0, fio, fio, fio, fio)
	if not baixa:
		_postes(h, r, nasce * maxf(0.0, 1.0 - q * 1.5), ALT_PAREDE + 6.0, passe)

func _pontos(r: float, a0: float, a1: float) -> Array:
	var meio := PackedVector2Array()
	var pe := PackedVector2Array()
	var esc := PackedFloat32Array()
	var prof := PackedFloat32Array()
	var cam := fx.view.cam
	var d0 := fx.prof_do_passe(0)
	for i in range(SEG + 1):
		var a := a0 + (a1 - a0) * i / SEG
		var p := kit.polar(a, r)
		var s: Array = cam.project(p.x, p.y, 0.0)
		meio.append(Vector2(s[0], s[1]))
		esc.append(s[2])
		prof.append(s[3])
		pe.append(kit.tela(kit.polar(a, r - COSTAS if s[3] > d0 else r + FRENTE)))
	return [meio, pe, esc, prof]
