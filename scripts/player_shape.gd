class_name PlayerShape
extends RefCounted
## Arqueiro desenhado por código (2D, PROVISÓRIO), visto de costas como na câmera do jogo.
## Mantém as cores e a silhueta do sprite do protótipo: capuz claro com faixa vermelha, túnica
## vermelha, arco na mão esquerda. Para voltar ao sprite: EnemyVisuals.PLAYER_SHAPE = "sheet".
##
## Versão 2 (13/12/2026): esqueleto simples. Cada pose define só onde ficam mãos, pés, quadril,
## inclinação e cabeça ("alvos"); cotovelos e joelhos saem de cinemática inversa de 2 ossos.
## A cena suaviza os alvos de um quadro para o outro (smooth_rig), então as poses se emendam.
## Coordenadas locais: pés em (0, 0), para cima é -y, altura perto de 100 unidades.

const OUT := Color(0.04, 0.03, 0.04, 0.95)
const HOOD := Color("#e6dccb")
const STRIPE := Color("#b3261e")
const TUNIC := Color("#8e1d18")
const SLEEVE := Color("#7a1914")
const PANTS := Color("#2c2326")
const BOOT := Color("#3b2a1e")
const LEATHER := Color("#6b4a2b")
const WOOD := Color("#8a5a2b")
const GLOVE := Color("#4a3322")
const STRING := Color(0.92, 0.9, 0.84)

const UPPER_ARM := 15.0
const FOREARM := 14.0
const THIGH := 23.5
const SHIN := 23.0
const SHOULDER_W := 13.0

static var _a := 1.0
static var _tint := Color.WHITE

# ---------- alvos de cada pose ----------
## Alvos da pose (antes da suavização). kind: idle|shoot|jump|hurt|drink|roll|dead. u: 0..1 da ação.
static func target(kind: String, u: float, t: float) -> Dictionary:
	var br: float = sin(t * 2.6)
	var ws: float = sin(t * 1.1)  # troca de apoio lenta
	var r := {
		"hip": Vector2(ws * 1.2, -43.0 + br * 0.5), "lean": ws * 0.02, "head": 0.0,
		"lh": Vector2(-19, -46.5 + br * 0.6), "rh": Vector2(19, -46.5 - br * 0.6),
		"lf": Vector2(-10, 0), "rf": Vector2(10, 0),
		"bow": 0.12, "pull": 0.0, "arrow": 0.0, "flask": 0.0, "tuck": 0.0,
	}
	match kind:
		"shoot":
			_shoot_pose(r, u)
		"jump":
			var k: float = sin(clampf(u, 0.0, 1.0) * PI)
			r["tuck"] = k
			r["hip"] = Vector2(0, -40.0)
			r["lf"] = Vector2(-12, -4.0 - 16.0 * k)
			r["rf"] = Vector2(12, -2.0 - 12.0 * k)
			r["lh"] = Vector2(-30, -70.0 - 6.0 * k)
			r["rh"] = Vector2(29, -66.0 - 4.0 * k)
			r["bow"] = -0.7
			r["lean"] = -0.04 * k
		"hurt":
			r["hip"] = Vector2(-2, -41)
			r["lh"] = Vector2(-28, -80)
			r["rh"] = Vector2(27, -76)
			r["lf"] = Vector2(-13, 0)
			r["rf"] = Vector2(9, 0)
			r["bow"] = -0.9
			r["lean"] = 0.12
			r["head"] = 0.25
		"drink":
			var k2: float = smoothstep(0.0, 0.25, u) * (1.0 - smoothstep(0.8, 1.0, u))
			r["rh"] = Vector2(19, -46.5).lerp(Vector2(3, -86), k2)
			r["lh"] = Vector2(-19, -46.5)
			r["head"] = -0.22 * k2
			r["flask"] = 1.0
		"roll":
			r["tuck"] = 1.0
			r["lh"] = Vector2(-10, -56)
			r["rh"] = Vector2(10, -56)
			r["lf"] = Vector2(-8, -16)
			r["rf"] = Vector2(8, -16)
		"dead":
			r["lh"] = Vector2(-20, -46)
			r["rh"] = Vector2(19, -46)
	return r

## Tiro (u de 0 a 1 em SHOOT_DURATION; a flecha sai em u = 0,5):
## pega a flecha na aljava, ergue o arco, puxa a corda até o rosto, solta e acompanha.
static func _shoot_pose(r: Dictionary, u: float) -> void:
	# O arqueiro fica de lado para o alvo: de costas, o braço do arco estica para a esquerda na
	# altura do ombro e a mão direita puxa a corda até a bochecha, com o cotovelo alto à direita.
	var lh_rest := Vector2(-19, -46.5)
	var lh_aim := Vector2(-40, -80)
	var rh_rest := Vector2(19, -46.5)
	var quiver := Vector2(10, -96)
	var nock := Vector2(-22, -80)
	var cheek := Vector2(2, -84)
	var after := Vector2(14, -86)
	r["lean"] = -0.04
	if u < 0.16:
		var k: float = smoothstep(0.0, 0.16, u)
		r["rh"] = rh_rest.lerp(quiver, k)
		r["lh"] = lh_rest.lerp(lh_aim, k * 0.5)
		r["arrow"] = 0.0
	elif u < 0.3:
		var k2: float = smoothstep(0.16, 0.3, u)
		r["rh"] = quiver.lerp(nock, k2)
		r["lh"] = lh_rest.lerp(lh_aim, 0.5 + 0.5 * k2)
		r["arrow"] = 1.0
	elif u < 0.5:
		var k3: float = smoothstep(0.3, 0.5, u)
		r["rh"] = nock.lerp(cheek, k3)
		r["lh"] = lh_aim
		r["pull"] = k3
		r["arrow"] = 1.0
		r["lean"] = -0.06
	elif u < 0.62:
		var k4: float = smoothstep(0.5, 0.62, u)
		r["rh"] = cheek.lerp(after, k4)
		r["lh"] = lh_aim + Vector2(0, 2.0 * k4)
		r["pull"] = 0.0
	else:
		var k5: float = smoothstep(0.62, 1.0, u)
		r["rh"] = after.lerp(rh_rest, k5)
		r["lh"] = lh_aim.lerp(lh_rest, k5)
	r["bow"] = lerpf(0.12, 0.0, clampf(u * 4.0, 0.0, 1.0)) if u < 0.62 else lerpf(0.0, 0.12, smoothstep(0.62, 1.0, u))

## Aproxima o rig atual dos alvos. Taxas maiores = mais rápido. Chamado a cada quadro pela cena.
static func smooth_rig(cur: Dictionary, tgt: Dictionary, dt: float, rate: float = 22.0) -> Dictionary:
	if cur.is_empty():
		return tgt.duplicate()
	var k: float = 1.0 - exp(-dt * rate)
	var out := {}
	for key in tgt:
		var a = cur.get(key, tgt[key])
		var b = tgt[key]
		if key == "arrow" or key == "pull" or key == "flask":
			out[key] = b  # liga/desliga na hora (sincronizado com a regra do tiro)
		elif a is Vector2:
			out[key] = (a as Vector2).lerp(b, k)
		else:
			out[key] = lerpf(a, b, k)
	for key in cur:
		if not out.has(key):
			out[key] = cur[key]
	return out

# ---------- desenho ----------
static func _c(c: Color) -> Color:
	return Color(c.r * _tint.r, c.g * _tint.g, c.b * _tint.b, c.a * _a)

static func _fill(ci: CanvasItem, pts: Array, c: Color, ow: float = 2.5) -> void:
	var pv := PackedVector2Array(pts)
	var r := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		r = r.expand(p)
	var cols := PackedColorArray()
	for p in pts:
		var ty: float = clampf((p.y - r.position.y) / maxf(1.0, r.size.y), 0.0, 1.0)
		var tx: float = clampf((p.x - r.position.x) / maxf(1.0, r.size.x), 0.0, 1.0)
		cols.append(_c(c.lightened(maxf(0.0, 0.2 * (1.0 - ty) + 0.1 * (1.0 - tx) - 0.08)).darkened(maxf(0.0, 0.3 * ty + 0.1 * tx - 0.1))))
	if ow > 0.0:
		var o := pv.duplicate()
		o.append(pv[0])
		ci.draw_polyline(o, _c(OUT), ow * 2.0, true)
	ci.draw_polygon(pv, cols)

## Segmento afinado (ombro grosso, punho fino) com contorno e brilho de um lado.
static func _seg(ci: CanvasItem, a: Vector2, b: Vector2, wa: float, wb: float, c: Color) -> void:
	var n := (b - a).normalized().orthogonal()
	var pts := [a + n * wa * 0.5, b + n * wb * 0.5, b - n * wb * 0.5, a - n * wa * 0.5]
	var o := PackedVector2Array(pts)
	o.append(pts[0])
	ci.draw_polyline(o, _c(OUT), 4.0, true)
	ci.draw_circle(a, wa * 0.5 + 2.0, _c(OUT))
	ci.draw_circle(b, wb * 0.5 + 2.0, _c(OUT))
	ci.draw_colored_polygon(PackedVector2Array(pts), _c(c))
	ci.draw_circle(a, wa * 0.5, _c(c))
	ci.draw_circle(b, wb * 0.5, _c(c))
	ci.draw_line(a - n * wa * 0.22, b - n * wb * 0.22, _c(c.lightened(0.22)), maxf(1.0, wb * 0.3))

## Cinemática inversa de 2 ossos: devolve o cotovelo/joelho. bend = +1 ou -1 escolhe o lado da dobra.
static func _ik(root: Vector2, tip: Vector2, l1: float, l2: float, bend: float) -> Vector2:
	var d: Vector2 = tip - root
	var dist: float = clampf(d.length(), 0.01, l1 + l2 - 0.01)
	var cos_a: float = clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0)
	var a: float = acos(cos_a) * bend
	return root + d.normalized().rotated(a) * l1

## Ponta efetiva do membro (se o alvo está longe demais, o braço estica até onde alcança).
static func _reach(root: Vector2, tip: Vector2, l: float) -> Vector2:
	var d: Vector2 = tip - root
	return root + d.limit_length(l - 0.02)

static func draw(ci: CanvasItem, rig: Dictionary, kind: String, u: float, t: float, alpha: float = 1.0,
		tint: Color = Color.WHITE, roll_dir: float = 1.0, cape: float = 0.0) -> void:
	_a = alpha
	_tint = tint
	if kind == "roll":
		_roll(ci, rig, u, roll_dir)
		return
	if kind == "dead":
		var k: float = smoothstep(0.0, 1.0, u)
		var xf := Transform2D(-PI * 0.5 * k, Vector2(-4.0 * k, -3.0 * k))
		_body(ci, rig, t, cape, xf)
		return
	_body(ci, rig, t, cape, Transform2D.IDENTITY)

static func _body(ci: CanvasItem, r: Dictionary, t: float, cape: float, xf: Transform2D) -> void:
	var hip: Vector2 = r["hip"]
	var lean: float = r["lean"]
	var tuck: float = r["tuck"]
	# tronco: do quadril ao pescoço, inclinado
	var up := Vector2(sin(lean), -cos(lean))
	var side := Vector2(cos(lean), sin(lean))
	var neck: Vector2 = hip + up * (34.0 - tuck * 4.0)
	var sl: Vector2 = neck + up * -3.0 - side * SHOULDER_W
	var sr: Vector2 = neck + up * -3.0 + side * SHOULDER_W
	var hl: Vector2 = hip - side * 6.0
	var hr: Vector2 = hip + side * 6.0
	var lh: Vector2 = r["lh"]
	var rh: Vector2 = r["rh"]
	var lf: Vector2 = r["lf"]
	var rf: Vector2 = r["rf"]
	# ---- camada de baixo: braços, arco e flecha (vemos as costas, o corpo cobre os braços) ----
	var lh_r := _reach(sl, lh, UPPER_ARM + FOREARM)
	var le := _ik(sl, lh_r, UPPER_ARM, FOREARM, 1.0)
	var rh_r := _reach(sr, rh, UPPER_ARM + FOREARM)
	var re := _ik(sr, rh_r, UPPER_ARM, FOREARM, -1.0)
	if r["pull"] > 0.05:  # cotovelo alto e para fora ao puxar a corda
		re = re.lerp(sr + Vector2(14, -3), 0.7 * r["pull"])
	_bow(ci, xf, r, lh_r, rh)
	_arm(ci, xf, sl, le, lh_r)
	_arm(ci, xf, sr, re, rh_r)
	if r["arrow"] > 0.5:  # flecha na mão / encaixada
		var tip: Vector2 = lh_r + (lh_r - rh_r).normalized() * 9.0 if r["pull"] > 0.0 or rh_r.distance_to(lh_r) < 26.0 else rh_r + Vector2(-8, -14)
		ci.draw_line(xf * rh_r, xf * tip, _c(Color(0.75, 0.6, 0.4)), 2.0)
		ci.draw_line(xf * tip, xf * (tip + (tip - rh_r).normalized() * 4.0), _c(Color(0.8, 0.82, 0.86)), 3.0)
	if r["flask"] > 0.5:
		var g: float = 0.5 + 0.5 * sin(t * 10.0)
		ci.draw_circle(xf * rh_r, 8.0, _c(Color(1.0, 0.7, 0.25, 0.25 + 0.2 * g)))
		_fill(ci, [xf * (rh_r + Vector2(-4, -6)), xf * (rh_r + Vector2(4, -6)), xf * (rh_r + Vector2(5, 4)), xf * (rh_r + Vector2(-5, 4))], Color(0.95, 0.65, 0.2), 1.5)
	# ---- pernas ----
	for leg in [[hl, lf, 1.0], [hr, rf, -1.0]]:
		var h: Vector2 = leg[0]
		var f: Vector2 = _reach(h, leg[1], THIGH + SHIN)
		var knee := _ik(h, f, THIGH, SHIN, leg[2] * 0.6)
		knee.x += (knee.x - h.x) * 0.3 * tuck  # joelhos abrem quando encolhe
		_seg(ci, xf * h, xf * knee, 10.0, 8.5, PANTS)
		_seg(ci, xf * knee, xf * f, 8.5, 7.0, PANTS)
		var toe: Vector2 = f + Vector2(0, 1)
		_fill(ci, [xf * (toe + Vector2(-5, -6)), xf * (toe + Vector2(5, -6)), xf * (toe + Vector2(6, 2)), xf * (toe + Vector2(-6, 2))], BOOT, 2.0)
	# ---- túnica (saia abre um pouco com as pernas) ----
	var spread: float = clampf((rf.x - lf.x - 20.0) * 0.3, -3.0, 6.0) + tuck * 4.0
	var skirt_y: float = 10.0
	var tunic := [hip - side * (17.0 + spread) + up * -skirt_y, hip + side * (17.0 + spread) + up * -skirt_y,
		neck + side * 14.0 + up * -2.0, neck - side * 14.0 + up * -2.0]
	_fill(ci, _xfa(xf, tunic), TUNIC)
	var belt := [hip - side * 16.0 + up * 3.0, hip + side * 16.0 + up * 3.0, hip + side * 16.0 + up * 8.0, hip - side * 16.0 + up * 8.0]
	_fill(ci, _xfa(xf, belt), LEATHER, 1.5)
	# ---- aljava nas costas, com penas ----
	var q0: Vector2 = hip + up * 10.0 - side * 9.0
	var q1: Vector2 = neck + up * 6.0 + side * 9.0
	_seg(ci, xf * q0, xf * q1, 9.0, 10.0, LEATHER)
	var n_arrows: int = 3 if r["arrow"] < 0.5 else 2
	for k in range(n_arrows):
		var f2: Vector2 = q1 + side * (-3.0 + k * 3.0)
		var ft: Vector2 = f2 + up * 9.0 + side * (1.0 + k)
		ci.draw_line(xf * f2, xf * ft, _c(Color(0.9, 0.88, 0.82)), 2.5)
		ci.draw_line(xf * ft, xf * (ft + up * 2.5), _c(STRIPE), 2.5)
	# ---- capa curta (balança atrasada com o movimento) ----
	var sway := side * cape
	var capa := [sl + up * 2.0 - side * 4.0, sr + up * 2.0 + side * 4.0, sr + up * -7.0 + side * 1.0 + sway * 0.6,
		neck + up * -12.0 + sway, sl + up * -7.0 - side * 1.0 + sway * 0.6]
	_fill(ci, _xfa(xf, capa), HOOD, 2.0)
	ci.draw_line(xf * (neck + up * -1.0), xf * (neck + up * -11.0 + sway), _c(STRIPE), 2.5)
	# ---- cabeça (capuz visto de trás, com a faixa vermelha) ----
	var head_tilt: float = r["head"]
	var hc: Vector2 = neck + up * 10.0
	var hx: Transform2D = xf * Transform2D(lean + head_tilt * 0.3, hc)
	var hood_pts: Array = []
	for i in range(20):
		var a2: float = i * TAU / 20.0
		hood_pts.append(hx * Vector2(cos(a2) * 10.0, sin(a2) * 11.0 + (2.0 if sin(a2) > 0.0 else 0.0)))
	_fill(ci, hood_pts, HOOD)
	ci.draw_colored_polygon(PackedVector2Array([hx * Vector2(-2, -11), hx * Vector2(2, -11), hx * Vector2(2, 12), hx * Vector2(-2, 12)]), _c(STRIPE))
	ci.draw_colored_polygon(PackedVector2Array([hx * Vector2(-10, -1 + head_tilt * 8.0), hx * Vector2(10, -1 + head_tilt * 8.0),
		hx * Vector2(10, 2 + head_tilt * 8.0), hx * Vector2(-10, 2 + head_tilt * 8.0)]), _c(STRIPE))

static func _xfa(xf: Transform2D, pts: Array) -> Array:
	var out: Array = []
	for p in pts:
		out.append(xf * p)
	return out

static func _arm(ci: CanvasItem, xf: Transform2D, s: Vector2, e: Vector2, h: Vector2) -> void:
	_seg(ci, xf * s, xf * e, 8.0, 6.5, SLEEVE)
	_seg(ci, xf * e, xf * h, 6.5, 5.0, SLEEVE.lightened(0.05))
	ci.draw_circle(xf * h, 3.6, _c(OUT))
	ci.draw_circle(xf * h, 2.8, _c(GLOVE))

## Arco na mão esquerda. A corda vai até a mão direita enquanto puxa.
static func _bow(ci: CanvasItem, xf: Transform2D, r: Dictionary, grip: Vector2, rh: Vector2) -> void:
	var tilt: float = r["bow"]
	var size: float = 20.0
	var up := Vector2(sin(tilt), -cos(tilt))
	var side := up.orthogonal()
	var flex: float = 1.0 + 0.35 * r["pull"]
	var pts := PackedVector2Array()
	for i in range(15):
		var s: float = -1.0 + i / 7.0
		pts.append(xf * (grip + up * size * s * (1.0 - 0.08 * r["pull"]) - side * size * 0.3 * flex * (1.0 - s * s)))
	ci.draw_polyline(pts, _c(OUT), 6.0, true)
	ci.draw_polyline(pts, _c(WOOD), 3.2, true)
	ci.draw_polyline(pts, _c(WOOD.lightened(0.3)), 1.0, true)
	var top: Vector2 = pts[0]
	var bot: Vector2 = pts[pts.size() - 1]
	var nock: Vector2 = xf * rh if r["pull"] > 0.05 else (top + bot) * 0.5
	ci.draw_line(top, nock, _c(STRING), 1.2)
	ci.draw_line(nock, bot, _c(STRING), 1.2)

## Rolagem: corpo encolhido girando, com braços e pernas recolhidos.
static func _roll(ci: CanvasItem, r: Dictionary, u: float, dir: float) -> void:
	var c := Vector2(0, -20 - sin(u * PI) * 6.0)
	var ang: float = u * TAU * dir
	var xf := Transform2D(ang, c)
	for side in [-1.0, 1.0]:
		_seg(ci, xf * Vector2(side * 6, 6), xf * Vector2(side * 14, -2), 9.0, 8.0, PANTS)
		_seg(ci, xf * Vector2(side * 14, -2), xf * Vector2(side * 10, 12), 8.0, 7.0, BOOT)
	var body: Array = []
	for i in range(18):
		var a: float = i * TAU / 18.0
		body.append(xf * Vector2(cos(a) * 16.0, sin(a) * 14.0))
	_fill(ci, body, TUNIC)
	var cape: Array = [xf * Vector2(-15, -4), xf * Vector2(0, -16), xf * Vector2(15, -4), xf * Vector2(4, 3)]
	_fill(ci, cape, HOOD, 2.0)
	_seg(ci, xf * Vector2(-12, -6), xf * Vector2(-4, 4), 6.5, 5.0, SLEEVE)
	_seg(ci, xf * Vector2(12, -6), xf * Vector2(4, 4), 6.5, 5.0, SLEEVE)
	var hood: Array = []
	for i in range(14):
		var a2: float = i * TAU / 14.0
		hood.append(xf * (Vector2(0, -15) + Vector2(cos(a2), sin(a2)) * 8.0))
	_fill(ci, hood, HOOD, 2.0)
	ci.draw_line(xf * Vector2(0, -23), xf * Vector2(0, -7), _c(STRIPE), 3.0)
	ci.draw_arc(c, 26.0, ang + PI * 0.6, ang + PI * 1.4, 10, _c(Color(1, 1, 1, 0.22)), 2.0)
