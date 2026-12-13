class_name MobShapes
extends RefCounted
## Desenho PROVISÓRIO dos inimigos, feito por código (2D, original). Só apresentação.
## Versão 2 (13/12/2026): sombreado com luz da lua vindo de cima/esquerda, contorno escuro,
## brilho nos olhos e mais detalhe. Silhuetas e cores de cada inimigo foram mantidas.
## Coordenadas locais: pés em (0, 0), para cima é -y, altura perto de 200 unidades.
## st: {"t": tempo, "cast": 0..1 preparando ataque, "strike": bool, "rec": bool (cansado),
##      "fury": bool, "flash": bool, "stage": 1..3}

const OUTLINE := Color(0.03, 0.02, 0.03, 0.92)
const BONE := Color(0.93, 0.89, 0.8)

static func draw(ci: CanvasItem, shape: String, base: Color, st: Dictionary) -> void:
	var t: float = st["t"]
	var col: Color = base
	if st["flash"]:
		col = Color(1.6, 1.6, 1.6)
	var eye: Color = Color(1.0, 0.25, 0.18) if st["fury"] else Color(1.0, 0.82, 0.42)
	var slump: float = 10.0 if st["rec"] else 0.0
	var lift: float = -st["cast"] * 10.0
	match shape:
		"sentinela": _sentinela(ci, col, eye, t, slump, lift, st)
		"musgo": _musgo(ci, col, eye, t, slump, lift, st)
		"anel": _anel(ci, col, eye, t, slump, lift, st)
		"morcego": _morcego(ci, col, eye, t, slump, lift, st)
		"totem": _totem(ci, col, eye, t, slump, lift, st)
		"laminas": _laminas(ci, col, eye, t, slump, lift, st)
		"enxame": _enxame(ci, col, eye, t, slump, lift, st)
		"olho": _olho(ci, col, eye, t, slump, lift, st)
		"serpente": _serpente(ci, col, eye, t, slump, lift, st)
		"gargula": _gargula(ci, col, eye, t, slump, lift, st)
		"cavaleiro": _cavaleiro(ci, col, eye, t, slump, lift, st)
		"flor": _flor(ci, col, eye, t, slump, lift, st)
		"espectro": _espectro(ci, col, eye, t, slump, lift, st)
		"sanguessuga": _sanguessuga(ci, col, eye, t, slump, lift, st)
		"colosso": _colosso(ci, col, eye, t, slump, lift, st)
		"arauto": _arauto(ci, col, eye, t, slump, lift, st)
		"rei": _rei(ci, col, eye, t, slump, lift, st)
		"guardiao": _guardiao(ci, col, eye, t, slump, lift, st)

# ---------- kit de desenho ----------
static func _shadow(ci: CanvasItem, w: float) -> void:
	for k in range(3):
		var r: float = w * (1.0 - k * 0.22)
		var pts := PackedVector2Array()
		for i in range(24):
			var a: float = i * TAU / 24.0
			pts.append(Vector2(cos(a) * r, sin(a) * r * 0.28))
		ci.draw_colored_polygon(pts, Color(0, 0, 0, 0.2))

## Tom de um ponto: mais claro em cima e à esquerda (lua), mais escuro embaixo.
static func _tone(c: Color, p: Vector2, r: Rect2) -> Color:
	var ty: float = clampf((p.y - r.position.y) / maxf(1.0, r.size.y), 0.0, 1.0)
	var tx: float = clampf((p.x - r.position.x) / maxf(1.0, r.size.x), 0.0, 1.0)
	var light: float = 0.28 * (1.0 - ty) + 0.14 * (1.0 - tx) - 0.1
	var shade: float = 0.35 * ty + 0.12 * tx
	var out: Color = c.lightened(maxf(0.0, light)).darkened(maxf(0.0, shade - 0.1))
	out.a = c.a
	return out

static func _bounds(pts: Array) -> Rect2:
	var r := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		r = r.expand(p)
	return r

## Forma preenchida com sombreado por vértice e contorno escuro.
static func _fill(ci: CanvasItem, pts: Array, c: Color, outline: float = 3.0) -> void:
	var r := _bounds(pts)
	var pv := PackedVector2Array(pts)
	var cols := PackedColorArray()
	for p in pts:
		cols.append(_tone(c, p, r))
	if outline > 0.0:
		var o := pv.duplicate()
		o.append(pv[0])
		var oc := OUTLINE
		oc.a *= c.a
		ci.draw_polyline(o, oc, outline * 2.0, true)
	ci.draw_polygon(pv, cols)

## Brilho suave (olhos, núcleos, brasas).
static func _glow(ci: CanvasItem, p: Vector2, r: float, c: Color) -> void:
	for k in range(4):
		var g := c
		g.a = c.a * (0.12 + 0.05 * k)
		ci.draw_circle(p, r * (2.6 - k * 0.45), g)
	ci.draw_circle(p, r, c)
	ci.draw_circle(p + Vector2(-r * 0.3, -r * 0.3), r * 0.35, Color(1, 1, 0.9, 0.85 * c.a))

## Membro/haste grossa com pontas arredondadas e contorno.
static func _limb(ci: CanvasItem, a: Vector2, b: Vector2, w: float, c: Color) -> void:
	ci.draw_line(a, b, OUTLINE, w + 5.0)
	ci.draw_circle(a, (w + 5.0) / 2.0, OUTLINE)
	ci.draw_circle(b, (w + 5.0) / 2.0, OUTLINE)
	ci.draw_line(a, b, c, w)
	ci.draw_circle(a, w / 2.0, c)
	ci.draw_circle(b, w / 2.0, c)
	var n := (b - a).normalized().orthogonal() * (w * 0.22)
	ci.draw_line(a - n, b - n, c.lightened(0.25), maxf(1.0, w * 0.25))

static func _circle_pts(c: Vector2, r: float, n: int = 18, sy: float = 1.0) -> Array:
	var pts: Array = []
	for i in range(n):
		var a: float = i * TAU / n
		pts.append(c + Vector2(cos(a) * r, sin(a) * r * sy))
	return pts

static func _ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color, outline: float = 3.0) -> void:
	var pts: Array = []
	for i in range(24):
		var a: float = i * TAU / 24.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	_fill(ci, pts, col, outline)

## Lâmina ou espinho: triângulo com fio claro.
static func _blade(ci: CanvasItem, base: Vector2, tip: Vector2, w: float, c: Color) -> void:
	var n := (tip - base).normalized().orthogonal() * w
	_fill(ci, [base + n, tip, base - n], c, 2.0)
	ci.draw_line(base + n * 0.2, tip, c.lightened(0.5), 1.5)

# ---------- estágio 1 ----------
## Encapuzado alto, manto esfarrapado, um olho, lâmina longa na mão.
static func _sentinela(ci: CanvasItem, c: Color, eye: Color, t: float, slump: float, lift: float, st: Dictionary) -> void:
	_shadow(ci, 46)
	var b: float = sin(t * 2.2) * 3.0 + slump
	var robe: Array = [Vector2(-20, -150 + b)]
	for k in range(9):
		robe.append(Vector2(-44.0 + k * 11.0, (6.0 if k % 2 == 1 else 0.0) + sin(t * 3.0 + k) * 2.0))
	robe.append(Vector2(20, -150 + b))
	_fill(ci, robe, c)
	for x in [-18.0, 2.0, 20.0]:
		ci.draw_line(Vector2(x * 0.5, -130 + b), Vector2(x, -10), c.darkened(0.35), 2.0)
	_fill(ci, [Vector2(-30, -78 + b), Vector2(30, -78 + b), Vector2(32, -68 + b), Vector2(-32, -68 + b)], c.darkened(0.5), 2.0)
	var tip := Vector2(4, -208 + b + lift)
	_fill(ci, [Vector2(-30, -140 + b), Vector2(30, -140 + b), Vector2(20, -175 + b), tip, Vector2(-22, -172 + b)], c.darkened(0.15))
	_ellipse(ci, Vector2(0, -158 + b + lift * 0.5), 15.0, 18.0, Color(0.03, 0.02, 0.04), 0.0)
	_glow(ci, Vector2(0, -160 + b + lift * 0.5), 5.0, eye)
	var arm: float = -0.4 - st["cast"] * 1.6 + (0.6 if st["strike"] else 0.0)
	var hand := Vector2(34, -108 + b)
	_limb(ci, Vector2(22, -130 + b), hand, 9.0, c.darkened(0.2))
	var dir := Vector2(sin(arm), -cos(arm))
	_limb(ci, hand - dir * 12.0, hand + dir * 6.0, 5.0, Color(0.35, 0.25, 0.15))
	_blade(ci, hand + dir * 6.0, hand + dir * 96.0, 5.0, c.lightened(0.45))

## Monte de musgo com pedras, brotos que balançam e esporos.
static func _musgo(ci: CanvasItem, c: Color, eye: Color, t: float, slump: float, lift: float, st: Dictionary) -> void:
	_shadow(ci, 72)
	var p: float = 1.0 + sin(t * 3.0) * 0.04 + st["cast"] * 0.12
	var pts: Array = []
	for i in range(29):
		var a: float = PI + i * PI / 28.0
		var r: float = (70.0 + sin(a * 7.0 + t * 2.0) * 5.0 + sin(a * 13.0) * 3.0) * p
		pts.append(Vector2(cos(a) * r, sin(a) * r * (1.05 - slump / 60.0)))
	_fill(ci, pts, c)
	_ellipse(ci, Vector2(-38, -18), 14.0, 9.0, Color(0.45, 0.43, 0.4), 2.0)
	_ellipse(ci, Vector2(42, -26), 10.0, 7.0, Color(0.5, 0.48, 0.44), 2.0)
	for k in range(6):
		ci.draw_circle(Vector2(-50 + k * 20, -40 - (k % 3) * 12), 5.0, c.lightened(0.2))
	for k in range(5):
		var x: float = -44.0 + k * 22.0
		var h: float = -80.0 - 18.0 * sin(t * 2.5 + k) - st["cast"] * 14.0
		var top := Vector2(x + 6 + sin(t * 2.0 + k) * 4.0, h)
		_limb(ci, Vector2(x, -58), top, 4.0, c.lightened(0.15))
		_glow(ci, top, 4.5, Color(0.6, 1.0, 0.5))
	for k in range(6):
		var u: float = fmod(t * 0.6 + k * 0.37, 1.0)
		ci.draw_circle(Vector2(-50 + k * 20 + sin(t + k) * 8.0, -60 - u * 90.0), 2.5, Color(0.6, 1.0, 0.5, 0.7 * (1.0 - u)))
	_ellipse(ci, Vector2(0, -36 + slump), 32.0, 12.0, Color(0.05, 0.07, 0.04), 0.0)
	_glow(ci, Vector2(-14, -36 + slump), 4.5, eye)
	_glow(ci, Vector2(14, -36 + slump), 4.5, eye)

## Núcleo de pedra com runas e anel de rochas flutuantes.
static func _anel(ci: CanvasItem, c: Color, eye: Color, t: float, slump: float, lift: float, st: Dictionary) -> void:
	_shadow(ci, 42)
	var cy: float = -110.0 + sin(t * 1.8) * 8.0 + slump * 3.0 + lift
	var spin: float = t * (1.0 + st["cast"] * 4.0)
	var back: Array = []
	var front: Array = []
	for k in range(8):
		var a: float = spin + k * TAU / 8.0
		if sin(a) > 0.0:
			front.append(a)
		else:
			back.append(a)
	for a in back:
		_rock(ci, Vector2(cos(a) * 64.0, cy + sin(a) * 22.0), 11.0 + 3.0 * sin(a), c.darkened(0.25), a)
	_fill(ci, _circle_pts(Vector2(0, cy), 28.0, 10), c.darkened(0.2))
	for k in range(4):
		var ra: float = k * TAU / 4.0 + t * 0.5
		ci.draw_line(Vector2(0, cy) + Vector2(cos(ra), sin(ra)) * 12.0, Vector2(0, cy) + Vector2(cos(ra), sin(ra)) * 24.0,
			Color(eye, 0.7), 2.0)
	_glow(ci, Vector2(0, cy), 9.0 + st["cast"] * 6.0, eye)
	for a in front:
		_rock(ci, Vector2(cos(a) * 64.0, cy + sin(a) * 22.0), 13.0 + 3.0 * sin(a), c.lightened(0.05), a)
	for k in range(3):
		var u: float = fmod(t * 0.8 + k * 0.33, 1.0)
		ci.draw_circle(Vector2(-20 + k * 20, cy + 30 + u * 70), 2.0, Color(c, 0.6 * (1.0 - u)))

static func _rock(ci: CanvasItem, p: Vector2, s: float, c: Color, seed: float) -> void:
	var pts: Array = []
	for i in range(6):
		var a: float = i * TAU / 6.0 + seed
		pts.append(p + Vector2(cos(a), sin(a)) * s * (0.8 + 0.3 * sin(seed * 3.0 + i * 1.7)))
	_fill(ci, pts, c, 2.0)

## Criatura alada: corpo peludo, orelhas, asas com membrana e dedos.
static func _morcego(ci: CanvasItem, c: Color, eye: Color, t: float, slump: float, lift: float, st: Dictionary) -> void:
	_shadow(ci, 50)
	var cy: float = -120.0 + sin(t * 4.0) * 6.0 + slump * 3.0 + lift
	var flap: float = sin(t * 8.0) * 0.35 - st["cast"] * 0.5
	for side in [-1.0, 1.0]:
		var root := Vector2(side * 14.0, cy - 12.0)
		var elbow: Vector2 = root + Vector2(side * 48.0, -34.0 - 28.0 * flap)
		var tips: Array = [elbow + Vector2(side * 52.0, -18.0 - 20.0 * flap), elbow + Vector2(side * 58.0, 22.0 - 10.0 * flap),
			elbow + Vector2(side * 34.0, 48.0)]
		var mem: Array = [root, elbow, tips[0], elbow + Vector2(side * 40.0, 8.0), tips[1], elbow + Vector2(side * 22.0, 30.0), tips[2],
			root + Vector2(side * 8.0, 34.0)]
		_fill(ci, mem, c.darkened(0.3), 2.0)
		_limb(ci, root, elbow, 5.0, c.darkened(0.1))
		for tp in tips:
			ci.draw_line(elbow, tp, c.darkened(0.05), 2.5)
	_ellipse(ci, Vector2(0, cy + 6), 20.0, 34.0, c)
	_ellipse(ci, Vector2(0, cy - 26), 17.0, 15.0, c.lightened(0.05))
	for side in [-1.0, 1.0]:
		_fill(ci, [Vector2(side * 6, cy - 36), Vector2(side * 20, cy - 64), Vector2(side * 16, cy - 34)], c, 2.0)
		ci.draw_line(Vector2(side * 8, cy + 38), Vector2(side * 10, cy + 50), c.darkened(0.4), 3.0)
	_glow(ci, Vector2(-7, cy - 26), 3.5, eye)
	_glow(ci, Vector2(7, cy - 26), 3.5, eye)
	ci.draw_line(Vector2(-4, cy - 16), Vector2(-3, cy - 11), BONE, 2.0)
	ci.draw_line(Vector2(4, cy - 16), Vector2(3, cy - 11), BONE, 2.0)

## Totem de blocos de osso entalhados, com crânio de chifres no topo.
static func _totem(ci: CanvasItem, c: Color, eye: Color, t: float, slump: float, lift: float, st: Dictionary) -> void:
	_shadow(ci, 60)
	var y: float = 0.0
	for k in range(4):
		var w: float = 50.0 - k * 6.0
		var h: float = 42.0 - k * 2.0
		var sx: float = sin(t * 2.0 + k * 0.9) * (4.0 + st["cast"] * 10.0)
		var top: float = y - h + (slump * 0.5 if k > 0 else 0.0)
		_fill(ci, [Vector2(-w + sx, y), Vector2(w + sx, y), Vector2(w - 4 + sx, top + 3), Vector2(-w + 4 + sx, top + 3)], c.darkened(0.06 * k))
		ci.draw_line(Vector2(-w * 0.6 + sx, top + h * 0.5), Vector2(w * 0.6 + sx, top + h * 0.5), c.darkened(0.45), 2.0)
		for m in range(3):
			UIStyle.diamond(ci, Vector2(-w * 0.5 + m * w * 0.5 + sx, top + h * 0.5), 4.0, c.darkened(0.35))
		y = top
	var hx: float = sin(t * 2.0 + 3.6) * (4.0 + st["cast"] * 10.0)
	for side in [-1.0, 1.0]:
		var pts: Array = []
		for i in range(7):
			var u: float = i / 6.0
			pts.append(Vector2(side * (22.0 + 40.0 * u) + hx, y - 50.0 * u * u + lift * u - 6.0 * u))
		for i in range(6, -1, -1):
			var u2: float = i / 6.0
			pts.append(Vector2(side * (22.0 + 36.0 * u2) + hx, y + 10.0 - 48.0 * u2 * u2 + lift * u2 - 6.0 * u2))
		_fill(ci, pts, BONE.darkened(0.1), 2.0)
	_ellipse(ci, Vector2(hx, y + 10), 26.0, 22.0, BONE.darkened(0.05))
	_fill(ci, [Vector2(-14 + hx, y + 24), Vector2(14 + hx, y + 24), Vector2(10 + hx, y + 36), Vector2(-10 + hx, y + 36)], BONE.darkened(0.15), 2.0)
	for side in [-1.0, 1.0]:
		_ellipse(ci, Vector2(side * 10.0 + hx, y + 10), 7.0, 6.0, Color(0.05, 0.02, 0.02), 0.0)
		_glow(ci, Vector2(side * 10.0 + hx, y + 10), 3.0, eye)

# ---------- estágio 2 ----------
## Duas lâminas curvas presas a um núcleo com fitas; abrem em X ao atacar.
static func _laminas(ci: CanvasItem, c: Color, eye: Color, t: float, slump: float, lift: float, st: Dictionary) -> void:
	_shadow(ci, 40)
	var cy: float = -115.0 + sin(t * 2.0) * 6.0 + slump * 3.0 + lift
	var open: float = 0.35 + st["cast"] * 0.5
	var hub := Vector2(0, cy + 40)
	for side in [-1.0, 1.0]:
		var a: float = side * open + sin(t * 1.5) * 0.1
		var dir := Vector2(sin(a), -cos(a))
		var nrm := Vector2(dir.y, -dir.x)
		var pts: Array = [hub - nrm * 7.0]
		for i in range(1, 7):
			var u: float = i / 6.0
			pts.append(hub + dir * (140.0 * u) - nrm * (7.0 - 5.0 * u) + nrm * side * 18.0 * sin(u * PI))
		pts.append(hub + dir * 148.0 + nrm * side * 6.0)
		for i in range(6, 0, -1):
			var u2: float = i / 6.0
			pts.append(hub + dir * (140.0 * u2) + nrm * (9.0 - 3.0 * u2) + nrm * side * 22.0 * sin(u2 * PI))
		_fill(ci, pts, c.lightened(0.15), 2.0)
		ci.draw_line(hub + dir * 20.0, hub + dir * 135.0 + nrm * side * 6.0, Color(1, 1, 1, 0.5), 1.5)
	for k in range(3):
		var pts2 := PackedVector2Array()
		for i in range(8):
			var u3: float = i / 7.0
			pts2.append(hub + Vector2(-20.0 + k * 20.0 + sin(t * 4.0 + u3 * 5.0 + k) * 8.0 * u3, u3 * 60.0))
		ci.draw_polyline(pts2, Color(0.7, 0.15, 0.15, 0.8), 3.0, true)
	_fill(ci, _circle_pts(hub, 16.0, 8), c.darkened(0.35))
	_glow(ci, hub, 6.0, eye)

## Enxame de brasas em volta de um coração de fogo, com faíscas.
static func _enxame(ci: CanvasItem, c: Color, eye: Color, t: float, slump: float, lift: float, st: Dictionary) -> void:
	_shadow(ci, 45)
	var cy: float = -100.0 + slump * 3.0 + lift
	_glow(ci, Vector2(0, cy), 18.0 + sin(t * 6.0) * 2.0, Color(1.0, 0.55, 0.15, 0.9))
	_glow(ci, Vector2(0, cy), 9.0, eye)
	for k in range(16):
		var a: float = t * (1.2 + 0.1 * k) + k * 2.3
		var r: float = 32.0 + 22.0 * sin(t * 0.7 + k) + st["cast"] * 25.0
		var pos := Vector2(cos(a) * r, cy + sin(a * 1.3) * r * 0.7)
		var prev := Vector2(cos(a - 0.25) * r, cy + sin((a - 0.25) * 1.3) * r * 0.7)
		ci.draw_line(prev, pos, Color(1.0, 0.5, 0.1, 0.35), 4.0)
		var s: float = 4.5 + 2.0 * sin(t * 5.0 + k)
		_fill(ci, [pos + Vector2(0, -s * 1.4), pos + Vector2(s, 0), pos + Vector2(0, s), pos + Vector2(-s, 0)], c.lightened(0.15 + 0.1 * sin(k)), 1.0)
	for k in range(5):
		var u: float = fmod(t * 1.2 + k * 0.2, 1.0)
		ci.draw_circle(Vector2(sin(k * 7.0) * 30.0, cy - 20.0 - u * 80.0), 1.8, Color(1.0, 0.8, 0.3, 1.0 - u))

## Olho gigante com pálpebras carnudas, íris, veias e tentáculos.
static func _olho(ci: CanvasItem, c: Color, eye: Color, t: float, slump: float, lift: float, st: Dictionary) -> void:
	_shadow(ci, 40)
	var cy: float = -120.0 + sin(t * 1.6) * 8.0 + slump * 3.0 + lift
	for k in range(5):
		var pts := PackedVector2Array()
		var a0: float = PI * 0.15 + k * PI * 0.175
		for i in range(10):
			var u: float = i / 9.0
			var a: float = a0 + sin(t * 2.0 + k + u * 3.0) * 0.25 * u
			pts.append(Vector2(0, cy) + Vector2(cos(a), sin(a)) * (44.0 + 60.0 * u))
		ci.draw_polyline(pts, OUTLINE, 9.0, true)
		ci.draw_polyline(pts, c.darkened(0.15), 5.0, true)
	_ellipse(ci, Vector2(0, cy), 54.0, 44.0, c.darkened(0.2))
	var open: float = (0.25 + 0.55 * (1.0 - st["cast"] * 0.7)) if not st["rec"] else 0.15
	var white: Color = Color(0.92, 0.88, 0.8) if not st["flash"] else c
	_ellipse(ci, Vector2(0, cy), 42.0, 42.0 * open, white, 2.0)
	for k in range(5):
		var a2: float = k * TAU / 5.0 + 0.3
		var p0 := Vector2(0, cy) + Vector2(cos(a2) * 40.0, sin(a2) * 40.0 * open)
		ci.draw_line(p0, p0.lerp(Vector2(0, cy), 0.35), Color(0.7, 0.15, 0.2, 0.7), 1.5)
	var look := Vector2(sin(t * 0.8) * 10.0, 0)
	var k2: float = minf(1.0, open * 2.0)
	ci.draw_circle(Vector2(0, cy) + look, 18.0 * k2, eye.darkened(0.3))
	ci.draw_circle(Vector2(0, cy) + look, 14.0 * k2, eye)
	ci.draw_circle(Vector2(0, cy) + look, 7.0 * k2, Color(0.05, 0.02, 0.02))
	ci.draw_circle(Vector2(-6, cy - 6) + look, 3.0 * k2, Color(1, 1, 1, 0.9))
	_fill(ci, [Vector2(-52, cy), Vector2(-30, cy - 44), Vector2(30, cy - 44), Vector2(52, cy), Vector2(30, cy - 42 * open - 2), Vector2(-30, cy - 42 * open - 2)], c, 2.0)
	_fill(ci, [Vector2(-52, cy), Vector2(-30, cy + 42 * open + 2), Vector2(30, cy + 42 * open + 2), Vector2(52, cy), Vector2(30, cy + 42), Vector2(-30, cy + 42)], c.darkened(0.15), 2.0)

## Serpente erguida, escamas em faixas, capuz aberto e língua.
static func _serpente(ci: CanvasItem, c: Color, eye: Color, t: float, slump: float, lift: float, st: Dictionary) -> void:
	_shadow(ci, 58)
	_ellipse(ci, Vector2(-10, -8), 54.0, 14.0, c.darkened(0.2))
	var pts: Array = []
	for k in range(15):
		var u: float = k / 14.0
		pts.append(Vector2(-40.0 + 50.0 * u + sin(t * 3.0 + u * 6.0) * 18.0 * (1.0 - u), -10.0 - u * (150.0 - slump * 2.0) + lift * u))
	for k in range(pts.size() - 1):
		var u2: float = float(k) / (pts.size() - 1)
		var w: float = 24.0 - 10.0 * u2
		_limb(ci, pts[k], pts[k + 1], w, c if k % 2 == 0 else c.darkened(0.12))
		var n: Vector2 = (pts[k + 1] - pts[k]).normalized().orthogonal()
		ci.draw_line(pts[k] + n * w * 0.25, pts[k + 1] + n * w * 0.25, BONE.darkened(0.25), w * 0.3)
	var head: Vector2 = pts[pts.size() - 1]
	var hood: float = 1.0 + st["cast"] * 0.5
	_fill(ci, [head + Vector2(0, 16), head + Vector2(-26 * hood, 4), head + Vector2(-22 * hood, -16), head + Vector2(0, -10),
		head + Vector2(22 * hood, -16), head + Vector2(26 * hood, 4)], c.darkened(0.1), 2.0)
	ci.draw_line(head + Vector2(-14 * hood, -4), head + Vector2(-8, 8), Color(0.75, 0.25, 0.15), 3.0)
	ci.draw_line(head + Vector2(14 * hood, -4), head + Vector2(8, 8), Color(0.75, 0.25, 0.15), 3.0)
	_fill(ci, [head + Vector2(-14, -2), head + Vector2(-8, -16), head + Vector2(10, -18), head + Vector2(26, -8), head + Vector2(22, 2), head + Vector2(-6, 6)], c.lightened(0.05), 2.0)
	_glow(ci, head + Vector2(6, -10), 3.0, eye)
	if int(t * 3.0) % 3 == 0 or st["cast"] > 0.3:
		ci.draw_line(head + Vector2(26, -4), head + Vector2(38, -2), Color(0.85, 0.15, 0.2), 2.0)
		ci.draw_line(head + Vector2(38, -2), head + Vector2(42, -6), Color(0.85, 0.15, 0.2), 1.5)
		ci.draw_line(head + Vector2(38, -2), head + Vector2(42, 2), Color(0.85, 0.15, 0.2), 1.5)

## Gárgula agachada: asas de pedra, garras, chifres e rachaduras.
static func _gargula(ci: CanvasItem, c: Color, eye: Color, t: float, slump: float, lift: float, st: Dictionary) -> void:
	_shadow(ci, 58)
	var b: float = slump + lift * 0.5
	var w: float = 1.0 + st["cast"] * 0.4
	for side in [-1.0, 1.0]:
		_fill(ci, [Vector2(side * 18, -100 + b), Vector2(side * 60 * w, -160 + b), Vector2(side * 92 * w, -150 + b), Vector2(side * 80 * w, -120 + b),
			Vector2(side * 86 * w, -96 + b), Vector2(side * 66 * w, -100 + b), Vector2(side * 60 * w, -74 + b), Vector2(side * 30, -64 + b)], c.darkened(0.25))
		ci.draw_line(Vector2(side * 22, -98 + b), Vector2(side * 88 * w, -148 + b), c.darkened(0.5), 2.0)
	for side in [-1.0, 1.0]:
		_ellipse(ci, Vector2(side * 30, -24 + b * 0.3), 18.0, 24.0, c.darkened(0.1))
		for k in range(3):
			_blade(ci, Vector2(side * (24 + k * 7), -2), Vector2(side * (22 + k * 8), 6), 3.0, BONE.darkened(0.3))
	_fill(ci, [Vector2(-34, -20 + b), Vector2(34, -20 + b), Vector2(30, -78 + b), Vector2(-30, -78 + b)], c)
	for side in [-1.0, 1.0]:
		_limb(ci, Vector2(side * 30, -70 + b), Vector2(side * 44, -10), 10.0, c.darkened(0.05))
	_ellipse(ci, Vector2(0, -96 + b), 24.0, 22.0, c.lightened(0.05))
	for side in [-1.0, 1.0]:
		_blade(ci, Vector2(side * 12, -112 + b), Vector2(side * 30, -142 + b), 5.0, c.lightened(0.15))
	_fill(ci, [Vector2(-12, -86 + b), Vector2(12, -86 + b), Vector2(8, -76 + b), Vector2(-8, -76 + b)], Color(0.08, 0.05, 0.05), 1.0)
	ci.draw_line(Vector2(-6, -86 + b), Vector2(-5, -80 + b), BONE, 2.0)
	ci.draw_line(Vector2(6, -86 + b), Vector2(5, -80 + b), BONE, 2.0)
	ci.draw_polyline(PackedVector2Array([Vector2(-12, -70 + b), Vector2(-2, -52 + b), Vector2(-8, -38 + b), Vector2(4, -24 + b)]), Color(0.1, 0.08, 0.08), 2.0)
	ci.draw_polyline(PackedVector2Array([Vector2(14, -104 + b), Vector2(8, -96 + b)]), Color(0.1, 0.08, 0.08), 2.0)
	_glow(ci, Vector2(-9, -98 + b), 3.5, eye)
	_glow(ci, Vector2(9, -98 + b), 3.5, eye)

# ---------- estágio 3 ----------
## Armadura vazia: elmo com fenda, ombreiras, saia de placas e lança.
static func _cavaleiro(ci: CanvasItem, c: Color, eye: Color, t: float, slump: float, lift: float, st: Dictionary) -> void:
	_shadow(ci, 46)
	var b: float = sin(t * 2.0) * 2.0 + slump
	for side in [-1.0, 1.0]:
		_fill(ci, [Vector2(side * 6, -62 + b), Vector2(side * 24, -62 + b), Vector2(side * 22, 0), Vector2(side * 6, 0)], c.darkened(0.2), 2.5)
		_ellipse(ci, Vector2(side * 15, -32 + b * 0.5), 9.0, 7.0, c.lightened(0.1), 2.0)
	for k in range(4):
		var x: float = -36.0 + k * 18.0
		_fill(ci, [Vector2(x, -70 + b), Vector2(x + 18, -70 + b), Vector2(x + 16, -48 + b), Vector2(x + 2, -48 + b)], c.darkened(0.1), 2.0)
	_fill(ci, [Vector2(-38, -70 + b), Vector2(38, -70 + b), Vector2(32, -142 + b), Vector2(-32, -142 + b)], c)
	ci.draw_line(Vector2(0, -136 + b), Vector2(0, -78 + b), c.lightened(0.3), 2.0)
	ci.draw_arc(Vector2(0, -120 + b), 18.0, 0.2, PI - 0.2, 12, c.darkened(0.35), 2.0)
	for side in [-1.0, 1.0]:
		_ellipse(ci, Vector2(side * 38, -136 + b), 17.0, 12.0, c.lightened(0.1))
	var hy: float = -142.0 + b + lift
	_fill(ci, [Vector2(-22, hy), Vector2(22, hy), Vector2(24, hy - 30), Vector2(12, hy - 46), Vector2(-12, hy - 46), Vector2(-24, hy - 30)], c.lightened(0.12))
	_fill(ci, [Vector2(-3, hy - 46), Vector2(3, hy - 46), Vector2(2, hy - 64 + sin(t * 3.0) * 2.0), Vector2(-6, hy - 60)], Color(0.6, 0.12, 0.12), 2.0)
	ci.draw_rect(Rect2(-16, hy - 30, 32, 6), Color(0.02, 0.02, 0.03))
	_glow(ci, Vector2(-6, hy - 27), 2.5, eye)
	_glow(ci, Vector2(6, hy - 27), 2.5, eye)
	var ang: float = -0.2 - st["cast"] * 1.2 + (0.9 if st["strike"] else 0.0)
	var hand := Vector2(44, -102 + b)
	var dir := Vector2(sin(ang), -cos(ang))
	_limb(ci, Vector2(36, -132 + b), hand, 10.0, c.darkened(0.1))
	_limb(ci, hand - dir * 40.0, hand + dir * 104.0, 4.0, Color(0.4, 0.3, 0.2))
	_blade(ci, hand + dir * 100.0, hand + dir * 130.0, 6.0, c.lightened(0.5))

## Flor carnívora: caule com espinhos, folhas, pétalas em camadas e boca com dentes.
static func _flor(ci: CanvasItem, c: Color, eye: Color, t: float, slump: float, lift: float, st: Dictionary) -> void:
	_shadow(ci, 42)
	var top := Vector2(sin(t * 1.5) * 10.0, -130.0 + slump * 2.0 + lift)
	var stem_c := Color(0.25, 0.45, 0.2)
	var mid := Vector2(sin(t * 1.5 + 1.0) * 14.0, -60)
	_limb(ci, Vector2(0, 0), mid, 9.0, stem_c)
	_limb(ci, mid, top + Vector2(0, 20), 8.0, stem_c)
	for k in range(4):
		var sp: Vector2 = Vector2(0, 0).lerp(mid, 0.3 + k * 0.2) if k < 2 else mid.lerp(top, (k - 1) * 0.3)
		_blade(ci, sp, sp + Vector2(10.0 if k % 2 == 0 else -10.0, -4), 2.0, stem_c.lightened(0.3))
	for side in [-1.0, 1.0]:
		var lp := Vector2(0, -34)
		_fill(ci, [lp, lp + Vector2(side * 30, -26 + sin(t * 2.0) * 4.0), lp + Vector2(side * 62, -20), lp + Vector2(side * 34, -4)], Color(0.3, 0.55, 0.25))
		ci.draw_line(lp, lp + Vector2(side * 56, -18), Color(0.2, 0.38, 0.16), 1.5)
	var open: float = 0.4 + st["cast"] * 0.6
	for layer in range(2):
		for k in range(6):
			var a: float = k * TAU / 6.0 + t * 0.3 + layer * 0.5
			var ln: float = (44.0 + 22.0 * open) * (1.0 - layer * 0.25)
			var tip := top + Vector2(cos(a), sin(a) * 0.8) * ln
			var n := Vector2(sin(a), -cos(a))
			_fill(ci, [top + n * 6.0, tip + n * 14.0, tip, tip - n * 14.0, top - n * 6.0], c.darkened(0.2 * (1 - layer)).lightened(0.08 * (k % 2)), 2.0)
			ci.draw_line(top, tip, c.lightened(0.3), 1.0)
	_ellipse(ci, top, 22.0, 20.0 * (0.7 + 0.3 * open), Color(0.15, 0.02, 0.05))
	_glow(ci, top, 6.0, Color(0.9, 0.3, 0.4, 0.8))
	for k in range(8):
		var a2: float = k * TAU / 8.0
		var tp := top + Vector2(cos(a2), sin(a2)) * 20.0
		_blade(ci, tp, tp.lerp(top, 0.4), 3.0, BONE)
	var u: float = fmod(t * 0.7, 1.0)
	ci.draw_circle(top + Vector2(8, 18 + u * 50.0), 3.0, Color(0.6, 0.9, 0.3, 1.0 - u))

## Espectro: capuz translúcido, mãos longas, cauda em fiapos e brilho frio.
static func _espectro(ci: CanvasItem, c: Color, eye: Color, t: float, slump: float, lift: float, st: Dictionary) -> void:
	var a: float = 0.45 + 0.3 * sin(t * 2.5) + st["cast"] * 0.25
	var cc := Color(c.r, c.g, c.b, a)
	var cy: float = -130.0 + sin(t * 1.3) * 10.0 + slump * 3.0 + lift
	_glow(ci, Vector2(0, cy + 20), 40.0, Color(c.r, c.g, c.b, 0.12))
	var pts: Array = [Vector2(-36, cy)]
	for k in range(9):
		var x: float = -36.0 + k * 9.0
		pts.append(Vector2(x + sin(t * 3.0 + k) * 4.0, cy + 96.0 + sin(t * 4.0 + k) * 12.0 + (k % 2) * 18.0))
	pts.append(Vector2(36, cy))
	_fill(ci, pts, cc, 2.0)
	_fill(ci, [Vector2(-34, cy + 4), Vector2(-28, cy - 30), Vector2(0, cy - 46), Vector2(28, cy - 30), Vector2(34, cy + 4)], Color(cc.r, cc.g, cc.b, minf(1.0, a + 0.15)), 2.0)
	_ellipse(ci, Vector2(0, cy - 8), 18.0, 20.0, Color(0.02, 0.03, 0.06, 0.85), 0.0)
	_glow(ci, Vector2(-7, cy - 10), 4.0, Color(eye.r, eye.g, eye.b, minf(1.0, a + 0.4)))
	_glow(ci, Vector2(7, cy - 10), 4.0, Color(eye.r, eye.g, eye.b, minf(1.0, a + 0.4)))
	var reach: float = 20.0 + st["cast"] * 30.0
	for side in [-1.0, 1.0]:
		var hand := Vector2(side * (40.0 + reach), cy + 30.0 + sin(t * 2.0 + side) * 6.0)
		ci.draw_line(Vector2(side * 26, cy + 10), hand, Color(cc, a * 0.9), 5.0)
		for f in range(3):
			ci.draw_line(hand, hand + Vector2(side * 12.0, -6.0 + f * 6.0), Color(1, 1, 1, a), 2.0)

## Sanguessuga rainha: corpo segmentado com anéis, coroa de espinhos e boca circular.
static func _sanguessuga(ci: CanvasItem, c: Color, eye: Color, t: float, slump: float, lift: float, st: Dictionary) -> void:
	_shadow(ci, 52)
	var prev := Vector2(-40, -10)
	for k in range(9):
		var u: float = k / 8.0
		var p := Vector2(-40.0 + 40.0 * u + sin(t * 2.5 + u * 4.0) * 10.0, -10.0 - u * (124.0 - slump * 2.0) + lift * u)
		var r: float = 27.0 - 7.0 * u + sin(t * 4.0 - k) * 1.5
		_ellipse(ci, p, r, r * 0.8, c.darkened(0.1 * (k % 2)), 2.5)
		ci.draw_arc(p, r * 0.75, PI * 1.1, PI * 1.9, 10, c.lightened(0.25), 2.0)
		prev = p
	var mouth: float = 11.0 + st["cast"] * 8.0
	var mp := prev + Vector2(0, -16)
	for k in range(6):
		var a: float = k * TAU / 6.0 + t * 0.5
		_blade(ci, mp + Vector2(cos(a), sin(a) * 0.6) * (mouth + 6.0), mp + Vector2(cos(a), sin(a) * 0.6) * (mouth + 18.0), 3.0, c.lightened(0.2))
	_ellipse(ci, mp, mouth + 4.0, (mouth + 4.0) * 0.8, c.lightened(0.1), 2.0)
	ci.draw_circle(mp, mouth, Color(0.25, 0.0, 0.04))
	for k in range(10):
		var a2: float = k * TAU / 10.0
		_blade(ci, mp + Vector2(cos(a2), sin(a2)) * mouth, mp + Vector2(cos(a2), sin(a2)) * mouth * 0.55, 2.0, BONE)
	_glow(ci, mp, 3.0, eye)

## Colosso de cinzas: blocos de rocha com rachaduras em brasa e brasas caindo.
static func _colosso(ci: CanvasItem, c: Color, eye: Color, t: float, slump: float, lift: float, st: Dictionary) -> void:
	_shadow(ci, 72)
	var b: float = slump + sin(t * 1.2) * 2.0
	var glow := Color(1.0, 0.45 + 0.2 * sin(t * 4.0), 0.1)
	for side in [-1.0, 1.0]:
		_fill(ci, [Vector2(side * 18, -54 + b), Vector2(side * 54, -54 + b), Vector2(side * 56, 0), Vector2(side * 16, 0)], c.darkened(0.2))
	_fill(ci, [Vector2(-64, -52 + b), Vector2(64, -52 + b), Vector2(70, -130 + b), Vector2(50, -156 + b), Vector2(-50, -156 + b), Vector2(-70, -130 + b)], c)
	var arm: float = st["cast"] * 40.0
	for side in [-1.0, 1.0]:
		var sh := Vector2(side * 72, -140 + b)
		_ellipse(ci, sh, 26.0, 20.0, c.lightened(0.08))
		_fill(ci, [sh + Vector2(-18, 10), sh + Vector2(18, 10), sh + Vector2(16, 70 - arm), sh + Vector2(-16, 70 - arm)], c.darkened(0.1))
		_fill(ci, _circle_pts(sh + Vector2(0, 82 - arm), 20.0, 7), c.darkened(0.05))
	for crack in [[Vector2(-30, -140), Vector2(-5, -100), Vector2(18, -118), Vector2(30, -80)], [Vector2(-50, -90), Vector2(-30, -70)], [Vector2(62, -150), Vector2(80, -110)]]:
		var pv := PackedVector2Array()
		for q in crack:
			pv.append(q + Vector2(0, b))
		ci.draw_polyline(pv, Color(glow, 0.35), 7.0)
		ci.draw_polyline(pv, glow, 3.0)
	var hy: float = -156.0 + b + lift
	_fill(ci, [Vector2(-26, hy + 6), Vector2(26, hy + 6), Vector2(22, hy - 36), Vector2(-22, hy - 36)], c.lightened(0.05))
	ci.draw_rect(Rect2(-18, hy - 22, 36, 8), Color(0.05, 0.02, 0.02))
	_glow(ci, Vector2(-9, hy - 18), 3.5, eye)
	_glow(ci, Vector2(9, hy - 18), 3.5, eye)
	for k in range(4):
		var u: float = fmod(t * 0.9 + k * 0.25, 1.0)
		ci.draw_circle(Vector2(-40 + k * 26, -60 + b + u * 60.0), 2.5, Color(1.0, 0.6, 0.2, 1.0 - u))

# ---------- chefes 2 e 3 ----------
## Arauto do Eclipse: manto longo, disco escuro com coroa de luz, braços abertos.
static func _arauto(ci: CanvasItem, c: Color, eye: Color, t: float, slump: float, lift: float, st: Dictionary) -> void:
	_shadow(ci, 82)
	var cy: float = -190.0 + sin(t * 1.4) * 8.0 + slump * 3.0 + lift
	var robe: Array = [Vector2(-36, cy + 44), Vector2(36, cy + 44)]
	for k in range(11):
		robe.append(Vector2(70.0 - k * 14.0, sin(t * 2.0 + k) * 4.0 + (8.0 if k % 2 == 1 else 0.0)))
	_fill(ci, robe, c.darkened(0.25))
	for x in [-30.0, 0.0, 30.0]:
		ci.draw_line(Vector2(x * 0.4, cy + 60), Vector2(x, -6), c.darkened(0.5), 2.0)
	ci.draw_line(Vector2(-40, cy + 110), Vector2(40, cy + 110), Color(1.0, 0.85, 0.5, 0.6), 2.0)
	var spread: float = 0.3 + st["cast"] * 0.7
	for side in [-1.0, 1.0]:
		var sh := Vector2(side * 30, cy + 54)
		var hand: Vector2 = sh + Vector2(side * (40.0 + 30.0 * spread), 20.0 - 50.0 * spread)
		_limb(ci, sh, hand, 12.0, c.darkened(0.15))
		_glow(ci, hand, 5.0, Color(1.0, 0.85, 0.5, 0.9))
	var halo: float = 72.0 + st["cast"] * 25.0 + sin(t * 3.0) * 4.0
	for k in range(18):
		var a: float = k * TAU / 18.0 + t * 0.4
		var l: float = halo + (10.0 if k % 2 == 0 else 0.0)
		ci.draw_line(Vector2(0, cy) + Vector2(cos(a), sin(a)) * 56.0, Vector2(0, cy) + Vector2(cos(a), sin(a)) * l, Color(1.0, 0.85, 0.5, 0.35), 7.0)
		ci.draw_line(Vector2(0, cy) + Vector2(cos(a), sin(a)) * 56.0, Vector2(0, cy) + Vector2(cos(a), sin(a)) * l, Color(1.0, 0.9, 0.6, 0.9), 2.5)
	ci.draw_circle(Vector2(0, cy), 58.0, Color(1.0, 0.85, 0.5, 0.25))
	ci.draw_circle(Vector2(0, cy), 55.0, Color(0.04, 0.03, 0.06) if not st["flash"] else c)
	ci.draw_arc(Vector2(0, cy), 55.0, 0, TAU, 48, Color(1.0, 0.92, 0.65), 3.0, true)
	ci.draw_arc(Vector2(0, cy), 46.0, -2.4, -0.7, 20, Color(1.0, 0.92, 0.65, 0.25), 2.0, true)
	_glow(ci, Vector2(-16, cy - 4), 5.0, eye)
	_glow(ci, Vector2(16, cy - 4), 5.0, eye)

## Último Rei da Arena: gigante coroado, capa, armadura, barba e cetro.
static func _rei(ci: CanvasItem, c: Color, eye: Color, t: float, slump: float, lift: float, st: Dictionary) -> void:
	_shadow(ci, 88)
	var b: float = slump + sin(t * 1.6) * 3.0
	var gold := Color(0.95, 0.78, 0.3)
	var cape: Array = [Vector2(-56, -200 + b)]
	for k in range(9):
		cape.append(Vector2(-96.0 + k * 24.0, sin(t * 1.8 + k) * 4.0))
	cape.append(Vector2(56, -200 + b))
	_fill(ci, cape, c.darkened(0.4))
	for side in [-1.0, 1.0]:
		_fill(ci, [Vector2(side * 8, -64 + b), Vector2(side * 38, -64 + b), Vector2(side * 36, 0), Vector2(side * 10, 0)], Color(0.25, 0.22, 0.24))
	_fill(ci, [Vector2(-52, -60 + b), Vector2(52, -60 + b), Vector2(46, -212 + b), Vector2(-46, -212 + b)], c)
	_fill(ci, [Vector2(-34, -120 + b), Vector2(34, -120 + b), Vector2(30, -196 + b), Vector2(-30, -196 + b)], Color(0.45, 0.42, 0.45))
	ci.draw_line(Vector2(0, -192 + b), Vector2(0, -124 + b), Color(0.7, 0.68, 0.7), 2.0)
	_fill(ci, [Vector2(-52, -66 + b), Vector2(52, -66 + b), Vector2(52, -78 + b), Vector2(-52, -78 + b)], gold.darkened(0.3), 2.0)
	for side in [-1.0, 1.0]:
		_ellipse(ci, Vector2(side * 52, -204 + b), 22.0, 15.0, Color(0.5, 0.46, 0.48))
		_ellipse(ci, Vector2(side * 52, -204 + b), 10.0, 6.0, gold, 0.0)
	var hy: float = -238.0 + b + lift
	_ellipse(ci, Vector2(0, hy), 28.0, 30.0, c.lightened(0.15))
	_fill(ci, [Vector2(-24, hy + 6), Vector2(24, hy + 6), Vector2(14, hy + 42), Vector2(0, hy + 52), Vector2(-14, hy + 42)], Color(0.82, 0.8, 0.76))
	for k in range(3):
		ci.draw_line(Vector2(-10 + k * 10, hy + 14), Vector2(-6 + k * 6, hy + 44), Color(0.6, 0.58, 0.55), 1.5)
	_glow(ci, Vector2(-11, hy - 4), 4.5, eye)
	_glow(ci, Vector2(11, hy - 4), 4.5, eye)
	_fill(ci, [Vector2(-30, hy - 20), Vector2(30, hy - 20), Vector2(32, hy - 52), Vector2(16, hy - 34), Vector2(0, hy - 60), Vector2(-16, hy - 34), Vector2(-32, hy - 52)], gold, 2.5)
	for x in [-16.0, 0.0, 16.0]:
		ci.draw_circle(Vector2(x, hy - 26), 3.5, Color(0.8, 0.1, 0.1))
	var ang: float = 0.2 - st["cast"] * 0.9 + (0.7 if st["strike"] else 0.0)
	var hand := Vector2(62, -150 + b)
	var dir := Vector2(sin(ang), -cos(ang))
	_limb(ci, Vector2(50, -196 + b), hand, 14.0, c.darkened(0.1))
	_limb(ci, hand - dir * 60.0, hand + dir * 118.0, 6.0, gold.darkened(0.2))
	_fill(ci, _circle_pts(hand + dir * 128.0, 12.0, 6), gold, 2.0)
	_glow(ci, hand + dir * 128.0, 7.0, eye)

## Chefe 1, o Guardião Sem Nome: cavaleiro escuro de chifres, anel no peito, espadão.
## Mesma silhueta do sprite do protótipo (chifres, olhos vermelhos, anel, espada).
static func _guardiao(ci: CanvasItem, c: Color, eye: Color, t: float, slump: float, lift: float, st: Dictionary) -> void:
	_shadow(ci, 90)
	var b: float = slump * 2.0 + sin(t * 1.8) * 3.0
	var eye_r := Color(1.0, 0.2, 0.15)
	var steel := c.lightened(0.18)
	# capa rasgada atrás
	var cape: Array = [Vector2(-58, -230 + b)]
	for k in range(8):
		cape.append(Vector2(-84.0 + k * 24.0, -4.0 + sin(t * 2.0 + k) * 5.0 + (10.0 if k % 2 == 1 else 0.0)))
	cape.append(Vector2(58, -230 + b))
	_fill(ci, cape, Color(0.16, 0.05, 0.06))
	# pernas e grevas
	for side in [-1.0, 1.0]:
		_fill(ci, [Vector2(side * 10, -86 + b), Vector2(side * 46, -86 + b), Vector2(side * 44, -4), Vector2(side * 12, -4)], c.darkened(0.15))
		_fill(ci, [Vector2(side * 6, -4), Vector2(side * 50, -4), Vector2(side * 48, 0), Vector2(side * 4, 0)], steel.darkened(0.2), 2.0)
		_ellipse(ci, Vector2(side * 28, -46 + b * 0.5), 14.0, 11.0, steel, 2.0)
	# saia de malha
	_fill(ci, [Vector2(-56, -100 + b), Vector2(56, -100 + b), Vector2(62, -64 + b), Vector2(-62, -64 + b)], c.darkened(0.3))
	for k in range(7):
		ci.draw_line(Vector2(-50 + k * 16, -96 + b), Vector2(-54 + k * 18, -66 + b), c.darkened(0.5), 1.5)
	# tronco
	_fill(ci, [Vector2(-40, -100 + b), Vector2(40, -100 + b), Vector2(50, -150 + b), Vector2(64, -206 + b), Vector2(50, -226 + b),
		Vector2(-50, -226 + b), Vector2(-64, -206 + b), Vector2(-50, -150 + b)], c)
	var plate: Array = []
	for i in range(13):
		var a: float = PI + i * PI / 12.0
		plate.append(Vector2(cos(a) * 44.0, -150.0 + b + sin(a) * 58.0))
	plate.append(Vector2(30, -128 + b))
	plate.append(Vector2(0, -116 + b))
	plate.append(Vector2(-30, -128 + b))
	_fill(ci, plate, steel.darkened(0.1), 2.0)
	ci.draw_line(Vector2(0, -204 + b), Vector2(0, -120 + b), steel.lightened(0.25), 1.5)
	# tabardo vermelho-escuro pendurado na frente
	_fill(ci, [Vector2(-18, -106 + b), Vector2(18, -106 + b), Vector2(16, -40 + b * 0.5 + sin(t * 2.0) * 2.0), Vector2(0, -32 + b * 0.5), Vector2(-16, -40 + b * 0.5)], Color(0.35, 0.07, 0.08), 2.0)
	_fill(ci, [Vector2(-44, -96 + b), Vector2(44, -96 + b), Vector2(44, -106 + b), Vector2(-44, -106 + b)], Color(0.25, 0.18, 0.12), 2.0)
	_fill(ci, _circle_pts(Vector2(0, -101 + b), 7.0, 6), Color(0.85, 0.7, 0.35), 1.5)
	# anel no peito (brilha na fúria)
	var ring_c: Color = Color(0.95, 0.75, 0.35) if not st["fury"] else Color(1.0, 0.35, 0.2)
	ci.draw_arc(Vector2(0, -164 + b), 18.0, 0, TAU, 32, OUTLINE, 8.0, true)
	ci.draw_arc(Vector2(0, -164 + b), 18.0, 0, TAU, 32, ring_c, 4.0, true)
	if st["fury"]:
		_glow(ci, Vector2(0, -164 + b), 6.0, Color(1.0, 0.35, 0.2, 0.8))
	# ombreiras com espinhos
	for side in [-1.0, 1.0]:
		_ellipse(ci, Vector2(side * 70, -214 + b), 30.0, 20.0, steel)
		_blade(ci, Vector2(side * 72, -228 + b), Vector2(side * 96, -250 + b), 6.0, steel.lightened(0.1))
	# braço esquerdo (escudo de antebraço)
	_limb(ci, Vector2(-74, -206 + b), Vector2(-86, -130 + b), 20.0, c.darkened(0.05))
	_fill(ci, [Vector2(-98, -170 + b), Vector2(-74, -170 + b), Vector2(-72, -120 + b), Vector2(-100, -120 + b)], steel.darkened(0.15), 2.5)
	# elmo com chifres
	var hy: float = -232.0 + b + lift
	for side in [-1.0, 1.0]:
		var horn: Array = []
		for i in range(7):
			var u: float = i / 6.0
			horn.append(Vector2(side * (24.0 + 34.0 * u), hy - 26.0 - 56.0 * u + 26.0 * u * u))
		for i in range(6, -1, -1):
			var u2: float = i / 6.0
			horn.append(Vector2(side * (20.0 + 30.0 * u2), hy - 12.0 - 52.0 * u2 + 24.0 * u2 * u2 + 4.0 * u2))
		_fill(ci, horn, Color(0.22, 0.2, 0.22), 2.5)
	var helm: Array = [Vector2(-22, hy + 10), Vector2(22, hy + 10)]
	for i in range(11):
		var a2: float = i * PI / 10.0
		helm.append(Vector2(cos(a2) * 32.0, hy - 24.0 - sin(a2) * 28.0))
	_fill(ci, helm, c.lightened(0.05))
	_fill(ci, [Vector2(-30, hy - 4), Vector2(30, hy - 4), Vector2(24, hy + 12), Vector2(-24, hy + 12)], steel.darkened(0.15), 2.0)
	_fill(ci, [Vector2(-24, hy - 24), Vector2(24, hy - 24), Vector2(20, hy - 10), Vector2(-20, hy - 10)], Color(0.02, 0.01, 0.02), 1.0)
	_glow(ci, Vector2(-10, hy - 17), 4.0, eye_r if not st["flash"] else c)
	_glow(ci, Vector2(10, hy - 17), 4.0, eye_r if not st["flash"] else c)
	ci.draw_line(Vector2(0, hy - 48), Vector2(0, hy - 28), steel.lightened(0.2), 2.0)
	# espadão no braço direito
	var ang: float = 0.15 - st["cast"] * 1.9 + (1.6 if st["strike"] else 0.0)
	if st["rec"]:
		ang = 2.7
	var sh := Vector2(74, -206 + b)
	var hand := sh + Vector2(sin(ang * 0.5) * 30.0 + 8.0, 70.0 - st["cast"] * 60.0)
	_limb(ci, sh, hand, 20.0, c.darkened(0.05))
	var dir := Vector2(sin(ang), -cos(ang))
	var n := dir.orthogonal()
	_limb(ci, hand - dir * 26.0, hand + dir * 4.0, 7.0, Color(0.3, 0.2, 0.15))
	_fill(ci, [hand + dir * 4.0 + n * 18.0, hand + dir * 12.0 + n * 18.0, hand + dir * 12.0 - n * 18.0, hand + dir * 4.0 - n * 18.0], steel.darkened(0.2), 2.0)
	_fill(ci, [hand + dir * 12.0 + n * 9.0, hand + dir * 176.0 + n * 7.0, hand + dir * 196.0, hand + dir * 176.0 - n * 7.0, hand + dir * 12.0 - n * 9.0], Color(0.72, 0.72, 0.76), 2.5)
	ci.draw_line(hand + dir * 16.0, hand + dir * 186.0, Color(1, 1, 1, 0.55), 1.5)
	if st["fury"]:
		ci.draw_line(hand + dir * 16.0, hand + dir * 186.0, Color(1.0, 0.35, 0.2, 0.5), 6.0)
