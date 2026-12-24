class_name UIStyle
extends RefCounted
## Estilo visual da interface (só apresentação): paleta, fontes, tema dos botões e
## funções de desenho reutilizadas pelo HUD, pelo menu inicial e pelas telas de resultado.
## Tema: arena antiga sob a lua. Pedra escura, bronze gasto, vermelho de sangue, luz de lua.
## Fontes: Cinzel (títulos) e Alegreya Sans (textos), licença SIL OFL, em assets/fonts/.

# ---------- paleta ----------
const INK := Color("#0b090b")          # fundo mais escuro
const STONE := Color("#17131a")        # painel
const STONE_HI := Color("#241d24")     # painel claro / botão
const BRONZE := Color("#8a7442")       # moldura
const BRONZE_HI := Color("#d8bf7e")    # moldura acesa / ouro
const GOLD := Color("#e2c983")
const BLOOD := Color("#9c2119")
const BLOOD_HI := Color("#d2412b")
const BONE := Color("#e9e0cb")         # texto principal
const ASH := Color("#9a9180")          # texto secundário
const MOSS := Color("#7fa356")         # estamina
const MOON := Color("#f1e7c6")
const GRADE_COLORS := {"S": Color("#f0d27a"), "A": Color("#b7d0e6"), "B": Color("#a9c48a"), "C": Color("#a39a8a")}

static var _fonts := {}

static func font(kind: String = "body") -> Font:
	if _fonts.has(kind):
		return _fonts[kind]
	var paths := {"title": "res://assets/fonts/cinzel-900.woff2", "head": "res://assets/fonts/cinzel-700.woff2",
		"body": "res://assets/fonts/alegreya-sans-500.woff2", "bold": "res://assets/fonts/alegreya-sans-700.woff2"}
	var f: Font = load(paths[kind]) if ResourceLoader.exists(paths[kind]) else ThemeDB.fallback_font
	if kind == "body" or kind == "bold":
		# algarismos alinhados (a Alegreya usa algarismos "de texto" por padrão, e o 0 parece um o)
		var v := FontVariation.new()
		v.base_font = f
		var ts := TextServerManager.get_primary_interface()
		v.opentype_features = {ts.name_to_tag("lnum"): 1, ts.name_to_tag("onum"): 0}
		f = v
	_fonts[kind] = f
	return f

# ---------- tema dos controles (botões e textos dos menus) ----------
static func _box(bg: Color, border: Color, bw: int = 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(2)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 4
	s.shadow_offset = Vector2(0, 2)
	return s

static func build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font("body")
	t.default_font_size = 15
	t.set_stylebox("normal", "Button", _box(Color(STONE_HI, 0.96), BRONZE))
	t.set_stylebox("hover", "Button", _box(Color("#2e2530"), BRONZE_HI))
	t.set_stylebox("pressed", "Button", _box(Color("#3a2a1e"), GOLD, 2))
	t.set_stylebox("hover_pressed", "Button", _box(Color("#3a2a1e"), GOLD, 2))
	t.set_stylebox("disabled", "Button", _box(Color(STONE, 0.7), Color(BRONZE, 0.35)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_font("font", "Button", font("head"))
	t.set_color("font_color", "Button", BONE)
	t.set_color("font_hover_color", "Button", GOLD)
	t.set_color("font_pressed_color", "Button", GOLD)
	t.set_color("font_hover_pressed_color", "Button", GOLD)
	t.set_color("font_disabled_color", "Button", Color(ASH, 0.45))
	t.set_color("font_color", "Label", BONE)
	return t

## Botão principal (fundo vermelho-sangue, usado no LUTAR).
static func style_primary(b: Button) -> void:
	b.add_theme_stylebox_override("normal", _box(Color("#5e1712"), BRONZE_HI, 2))
	b.add_theme_stylebox_override("hover", _box(Color("#7a1e16"), GOLD, 2))
	b.add_theme_stylebox_override("pressed", _box(Color("#8f2419"), GOLD, 2))
	b.add_theme_color_override("font_color", MOON)

## Controle deslizante: trilho escuro, parte cheia em ouro e puxador em losango.
static func style_slider(s: HSlider) -> void:
	var trilho := _box(INK, BRONZE)
	trilho.shadow_size = 0
	trilho.content_margin_top = 4
	trilho.content_margin_bottom = 4
	var cheio := trilho.duplicate()
	cheio.bg_color = BRONZE
	s.add_theme_stylebox_override("slider", trilho)
	s.add_theme_stylebox_override("grabber_area", cheio)
	s.add_theme_stylebox_override("grabber_area_highlight", cheio)
	for n in ["grabber", "grabber_highlight", "grabber_disabled"]:
		s.add_theme_icon_override(n, _losango())

static var _puxador: Texture2D
static func _losango() -> Texture2D:
	if _puxador == null:
		var lado := 26
		var img := Image.create_empty(lado, lado, false, Image.FORMAT_RGBA8)
		var c := (lado - 1) / 2.0
		for y in range(lado):
			for x in range(lado):
				var d := absf(x - c) + absf(y - c)
				var cor := GOLD if d < c - 3.0 else INK
				cor.a = clampf(c - d + 0.5, 0.0, 1.0)
				img.set_pixel(x, y, cor)
		_puxador = ImageTexture.create_from_image(img)
	return _puxador

# ---------- desenho ----------
## Texto. align: 0 centro, 1 esquerda, 2 direita (x é o ponto de ancoragem).
static func text(ci: CanvasItem, s: String, x: float, y: float, size: int, col: Color, align: int = 0,
		kind: String = "body", outline: int = 0, outline_col: Color = Color(0, 0, 0, 0.85)) -> void:
	var f := font(kind)
	var w := 600.0
	var pos := Vector2(x - w / 2.0, y)
	var ha := HORIZONTAL_ALIGNMENT_CENTER
	if align == 1:
		pos = Vector2(x, y)
		ha = HORIZONTAL_ALIGNMENT_LEFT
	elif align == 2:
		pos = Vector2(x - w, y)
		ha = HORIZONTAL_ALIGNMENT_RIGHT
	if outline > 0:
		outline_col.a *= col.a
		ci.draw_string_outline(f, pos, s, ha, w, size, outline, outline_col)
	ci.draw_string(f, pos, s, ha, w, size, col)

static func text_width(s: String, size: int, kind: String = "body") -> float:
	return font(kind).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

static func diamond(ci: CanvasItem, c: Vector2, r: float, col: Color, filled: bool = true, width: float = 1.2) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
	if filled:
		ci.draw_colored_polygon(pts, col)
	else:
		pts.append(pts[0])
		ci.draw_polyline(pts, col, width, true)

## Linha ornamental: some nas pontas, losango no meio.
static func divider(ci: CanvasItem, cx: float, y: float, half: float, col: Color, gem: bool = true) -> void:
	var n := 12
	for i in range(n):
		var u0 := float(i) / n
		var u1 := float(i + 1) / n
		var a := col
		a.a *= 1.0 - u0
		ci.draw_line(Vector2(cx + 6 + u0 * half, y), Vector2(cx + 6 + u1 * half, y), a, 1.0)
		ci.draw_line(Vector2(cx - 6 - u0 * half, y), Vector2(cx - 6 - u1 * half, y), a, 1.0)
	if gem:
		diamond(ci, Vector2(cx, y), 4.0, col)

## Painel de pedra com cantos chanfrados e moldura de bronze dupla.
static func panel(ci: CanvasItem, r: Rect2, fill: Color = Color(STONE, 0.92), border: Color = BRONZE, notch: float = 8.0) -> void:
	var p := _octo(r, notch)
	ci.draw_colored_polygon(p, fill)
	var top := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.position.y + r.size.y * 0.45),
		Vector2(r.position.x, r.position.y + r.size.y * 0.45)])
	ci.draw_polygon(top, PackedColorArray([Color(1, 1, 1, 0.035), Color(1, 1, 1, 0.035), Color(1, 1, 1, 0), Color(1, 1, 1, 0)]))
	var o := p.duplicate()
	o.append(o[0])
	ci.draw_polyline(o, border, 1.5, true)
	var inner := _octo(r.grow(-4), maxf(2.0, notch - 3.0))
	inner.append(inner[0])
	ci.draw_polyline(inner, Color(border, border.a * 0.35), 1.0, true)
	for c in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		var k: Vector2 = (r.get_center() - c).normalized() * notch * 0.7
		diamond(ci, c + k, 2.5, border)

static func _octo(r: Rect2, n: float) -> PackedVector2Array:
	var a := r.position
	var b := r.end
	return PackedVector2Array([Vector2(a.x + n, a.y), Vector2(b.x - n, a.y), Vector2(b.x, a.y + n), Vector2(b.x, b.y - n),
		Vector2(b.x - n, b.y), Vector2(a.x + n, b.y), Vector2(a.x, b.y - n), Vector2(a.x, a.y + n)])

## Barra com moldura. ghost = rastro do valor anterior (dano recente), mostrado em tom claro.
static func bar(ci: CanvasItem, r: Rect2, frac: float, fill: Color, ghost: float = -1.0, ghost_col: Color = Color("#e8c77a"),
		border: Color = BRONZE) -> void:
	frac = clampf(frac, 0.0, 1.0)
	ci.draw_rect(r.grow(1.0), Color(0, 0, 0, 0.6))
	ci.draw_rect(r, Color(fill.darkened(0.82), 0.95))
	if ghost > frac:
		ci.draw_rect(Rect2(r.position.x + r.size.x * frac, r.position.y, r.size.x * (minf(ghost, 1.0) - frac), r.size.y), ghost_col)
	if frac > 0.0:
		var fr := Rect2(r.position, Vector2(r.size.x * frac, r.size.y))
		ci.draw_rect(fr, fill)
		ci.draw_rect(Rect2(fr.position, Vector2(fr.size.x, maxf(1.0, r.size.y * 0.35))), Color(1, 1, 1, 0.16))
		ci.draw_rect(Rect2(fr.position.x, fr.end.y - 1.0, fr.size.x, 1.0), Color(0, 0, 0, 0.25))
	ci.draw_rect(r, border, false, 1.0)

## Escurece topo e base da tela (fundo dos menus).
static func vignette(ci: CanvasItem, w: float, h: float, top: float, bottom: float, alpha_mid: float = 0.35) -> void:
	var k := Color(INK, 0.95)
	var m := Color(INK, alpha_mid)
	ci.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, top), Vector2(0, top)]),
		PackedColorArray([k, k, m, m]))
	ci.draw_rect(Rect2(0, top, w, h - top - bottom), m)
	ci.draw_polygon(PackedVector2Array([Vector2(0, h - bottom), Vector2(w, h - bottom), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([m, m, k, k]))

## Faixa horizontal escura que some nas bordas (fundo dos letreiros de vitória/morte).
static func banner(ci: CanvasItem, y: float, h: float, w: float, alpha: float, tint: Color = INK) -> void:
	var c0 := Color(tint, 0.0)
	var c1 := Color(tint, 0.88 * alpha)
	var x0 := 0.0
	var x1 := w * 0.3
	var x2 := w * 0.7
	var x3 := w
	ci.draw_polygon(PackedVector2Array([Vector2(x0, y), Vector2(x1, y), Vector2(x1, y + h), Vector2(x0, y + h)]), PackedColorArray([c0, c1, c1, c0]))
	ci.draw_rect(Rect2(x1, y, x2 - x1, h), c1)
	ci.draw_polygon(PackedVector2Array([Vector2(x2, y), Vector2(x3, y), Vector2(x3, y + h), Vector2(x2, y + h)]), PackedColorArray([c1, c0, c0, c1]))

## Selo da nota (círculo com a letra).
static func grade_seal(ci: CanvasItem, c: Vector2, r: float, grade: String, alpha: float = 1.0) -> void:
	var col: Color = GRADE_COLORS.get(grade, ASH)
	col.a = alpha
	ci.draw_circle(c, r + 3.0, Color(0, 0, 0, 0.6 * alpha))
	ci.draw_circle(c, r, Color(STONE, 0.95 * alpha))
	ci.draw_arc(c, r, 0.0, TAU, 40, col, 2.0, true)
	ci.draw_arc(c, r - 4.0, 0.0, TAU, 40, Color(col, 0.4 * alpha), 1.0, true)
	for i in range(4):
		var a := i * TAU / 4.0 + PI / 4.0
		diamond(ci, c + Vector2(cos(a), sin(a)) * r, 2.5, col)
	text(ci, grade, c.x, c.y + r * 0.42, int(r * 1.2), col, 0, "title")

## Frasco de poção (cheio ou vazio).
static func flask(ci: CanvasItem, x: float, y: float, full: bool) -> void:
	var glass := Color("#3a3128") if not full else Color("#5a4220")
	var liquid := Color("#f0a93c")
	ci.draw_rect(Rect2(x + 4, y, 6, 3), BRONZE)
	ci.draw_rect(Rect2(x + 5, y + 3, 4, 3), glass)
	var body := PackedVector2Array([Vector2(x + 5, y + 6), Vector2(x + 9, y + 6), Vector2(x + 14, y + 11), Vector2(x + 14, y + 18),
		Vector2(x + 12, y + 20), Vector2(x + 2, y + 20), Vector2(x, y + 18), Vector2(x, y + 11)])
	ci.draw_colored_polygon(body, glass)
	if full:
		var liq := PackedVector2Array([Vector2(x + 1.5, y + 12), Vector2(x + 12.5, y + 12), Vector2(x + 12.5, y + 17.5),
			Vector2(x + 11, y + 18.8), Vector2(x + 3, y + 18.8), Vector2(x + 1.5, y + 17.5)])
		ci.draw_colored_polygon(liq, liquid)
		ci.draw_rect(Rect2(x + 3, y + 13, 2, 4), Color(1, 0.95, 0.75, 0.7))
	var o := body.duplicate()
	o.append(o[0])
	ci.draw_polyline(o, BRONZE if full else Color(BRONZE, 0.45), 1.0, true)
