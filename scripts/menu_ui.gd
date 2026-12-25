class_name MenuUI
extends CanvasLayer
## Interface de menus (só apresentação): botão de pause, painel de pause, tela de atributos e escolha de carta.
## Lê e altera a Progression só pelos métodos públicos dela (allocate_point, get_card_offer, pick_card).
## Os pontos ficam num rascunho e só valem ao tocar em "Confirmar", para evitar toque errado.

signal som(nome: String, db: float, n: int)  # efeito sonoro de botão ou carta (Sfx.play)
signal pause_requested
signal resume_requested
signal points_closed
signal start_requested
signal title_requested  # MENU INICIAL na pausa (a luta fica salva)
signal progress_changed  # pontos distribuídos ou carta escolhida: hora de salvar
signal new_game_requested
signal card_chosen(offer: Array, id: String, out_id: String, before: Array)  # id vazio = ficou com as suas (Telemetria)
signal options_changed  # uma opção mudou: aplicar já
signal vibration_sample  # ligou a vibração: dá uma amostra

## Painel desenhado com o estilo da arena (UIStyle.panel).
class FramePanel extends Control:
	var fill := Color(UIStyle.STONE, 0.95)
	func _draw() -> void:
		UIStyle.panel(self, Rect2(Vector2.ZERO, size), fill)

## Contorno das cartas de Pacto: borda dupla com espinhos e um símbolo sorteado (só apresentação).
class PactFrame extends Control:
	const RED := Color("#d2412b")
	const SYMBOLS := 6
	var symbol := 0
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var inner := r.grow(-5.0)
		draw_rect(inner, Color(RED, 0.55), false, 1.0)
		# espinhos nas bordas de cima e de baixo
		var n := 9
		for i in range(n):
			var x := r.position.x + 18.0 + i * (r.size.x - 36.0) / (n - 1)
			for side in [0.0, 1.0]:
				var y0: float = r.position.y + side * r.size.y
				var d: float = 1.0 if side == 0.0 else -1.0
				draw_colored_polygon(PackedVector2Array([Vector2(x - 3, y0), Vector2(x + 3, y0), Vector2(x, y0 + 7.0 * d)]), Color(RED, 0.8))
		# cantos em losango
		for c in [inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]:
			UIStyle.diamond(self, c, 4.0, RED)
		# símbolo à direita
		_symbol(Vector2(size.x - 40.0, size.y * 0.5), 24.0, Color(RED, 0.95), 2.0)

	func _symbol(c: Vector2, r: float, col: Color, w: float) -> void:
		match symbol:
			0:  # olho cortado
				_arc(c, r, -2.6, -0.54, col, w); _arc(c, r, 0.54, 2.6, col, w)
				draw_circle(c, r * 0.28, col)
				draw_line(c + Vector2(-r, r), c + Vector2(r, -r), col, w)
			1:  # três luas
				for k in range(3):
					var p := c + Vector2.from_angle(-PI / 2 + k * TAU / 3) * r * 0.55
					_arc(p, r * 0.38, 0.6 + k * TAU / 3, 0.6 + k * TAU / 3 + 3.6, col, w)
				draw_circle(c, r * 0.12, col)
			2:  # flecha quebrada em círculo
				_arc(c, r, 0.0, TAU, col, w)
				draw_line(c + Vector2(0, r * 0.8), c + Vector2(0, r * 0.05), col, w)
				draw_line(c + Vector2(r * 0.18, -r * 0.05), c + Vector2(r * 0.18, -r * 0.8), col, w)
				draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.18, -r), c + Vector2(r * 0.42, -r * 0.6), c + Vector2(-r * 0.06, -r * 0.6)]), col)
			3:  # ampulheta com raios
				var pts := PackedVector2Array([c + Vector2(-r * 0.6, -r), c + Vector2(r * 0.6, -r), c + Vector2(-r * 0.6, r), c + Vector2(r * 0.6, r), c + Vector2(-r * 0.6, -r)])
				draw_polyline(pts, col, w)
				for k in [-1.0, 1.0]:
					draw_line(c + Vector2(k * r * 0.5, 0), c + Vector2(k * r, 0), col, w)
			4:  # gota com espinhos
				_arc(c + Vector2(0, r * 0.25), r * 0.6, 0.0, TAU, col, w)
				draw_line(c + Vector2(-r * 0.42, -r * 0.05), c + Vector2(0, -r), col, w)
				draw_line(c + Vector2(r * 0.42, -r * 0.05), c + Vector2(0, -r), col, w)
				for k in range(4):
					var a := PI * 0.15 + k * PI * 0.23
					var e := c + Vector2(0, r * 0.25) + Vector2.from_angle(a) * r * 0.6
					draw_line(e, e + Vector2.from_angle(a) * r * 0.35, col, w)
			_:  # coroa invertida
				draw_polyline(PackedVector2Array([c + Vector2(-r, -r * 0.5), c + Vector2(-r * 0.5, r * 0.6), c + Vector2(0, -r * 0.1),
					c + Vector2(r * 0.5, r * 0.6), c + Vector2(r, -r * 0.5), c + Vector2(-r, -r * 0.5)]), col, w)
				for k in [-0.5, 0.0, 0.5]:
					draw_circle(c + Vector2(r * k * 2.0, -r * 0.85), r * 0.12, col)

	func _arc(c: Vector2, r: float, a0: float, a1: float, col: Color, w: float) -> void:
		draw_arc(c, r, a0, a1, 24, col, w, true)

const W := 360.0
const H := 640.0
const COL_TEXT := UIStyle.BONE
const COL_DIM := UIStyle.ASH
const COL_GOLD := UIStyle.GOLD
const COL_PANEL := Color(0.03, 0.025, 0.03, 0.97)
const ATTRS := [
	["vit", "Vitalidade", "+%d HP"],
	["vig", "Vigor", "+%d estamina e recuperação"],
	["str", "Força", "+%s%% de dano"],
	["dex", "Destreza", "+%s%% vel. de ataque (máx. %s/s)"],
	["cri", "Crítico", "+%s%% de chance (máx. %s%%), dano x%s"],
]

var pause_button: Button
var points_button: Button
var start_button: Button
var help_button: Button
var new_game_button: Button
var _new_game_armed := 0.0  # 1º toque arma, 2º toque (em até 3 s) apaga o progresso
var _help_panel: Control
var _root: Control
var _pause_panel: Control
var _pause_mastery: Label
var _points_panel: Control
var _prog: Progression
var _editable := false
var _draft := {"vit": 0, "vig": 0, "str": 0, "dex": 0, "cri": 0}
var _cards_panel: Control
var _cards_box: VBoxContainer
var _cards_sub: Label
var _cards_title: Label
## Segundos sem aceitar toque quando aparecem cartas (23/12/2026, pedido do usuário: ele escolhia sem querer).
const CARDS_LOCK := 2.0
var _cards_shield: Control  # por cima das cartas enquanto a trava dura; invisível, só segura o toque
var _cards_lock := 0.0
var _swap_for := ""  # mão cheia: carta nova escolhida, falta dizer qual sai
var _owned: Label
var _owned_panel: Control  # leitura das cartas que o jogador tem (22/12/2026)
var _owned_scroll: ScrollContainer
var _owned_box: VBoxContainer
var _owned_sub: Label
var _pause_attrs: Button
var _pause_options: Button
var _options_panel: Control
var _opcoes: Opcoes
var _liga := {}  # "som", "tremor", "numeros", "vibracao", "dados" -> botão
var _vol := {}  # "musica" / "efeitos" -> {"slider", "valor"}
var _points_cards: Button
var _rows := {}
var _summary: Label
var _header: Label
var _avail: Label
var _note: Label
var _confirm: Button
var _ponto := 0

func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.size = Vector2(W, H)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UIStyle.build_theme()
	add_child(_root)

	pause_button = _button("II", 16, "")
	pause_button.position = Vector2(W - 46, 50)
	pause_button.size = Vector2(36, 34)
	pause_button.pressed.connect(func(): pause_requested.emit())
	_root.add_child(pause_button)

	start_button = _button("LUTAR", 22, "")
	start_button.size = Vector2(220, 56)
	start_button.position = Vector2((W - 220) / 2.0, 438)
	UIStyle.style_primary(start_button)
	start_button.pressed.connect(func(): start_requested.emit())
	_root.add_child(start_button)

	points_button = _button("ATRIBUTOS", 15)
	points_button.size = Vector2(180, 42)
	points_button.position = Vector2((W - 180) / 2.0, 560)
	_root.add_child(points_button)

	help_button = _button("COMO JOGAR", 13)
	help_button.size = Vector2(180, 36)
	help_button.position = Vector2((W - 180) / 2.0, 562)
	help_button.pressed.connect(func(): _help_panel.visible = true)
	_root.add_child(help_button)

	new_game_button = _button("NOVO JOGO", 12)
	new_game_button.size = Vector2(180, 30)
	new_game_button.position = Vector2((W - 180) / 2.0, 604)
	new_game_button.pressed.connect(_on_new_game)
	_root.add_child(new_game_button)

	_build_help_panel()
	_build_pause_panel()
	_build_points_panel()
	_build_cards_panel()
	_build_owned_panel()
	_build_options_panel()
	hide_all()

## No menu inicial os botões ficam empilhados abaixo do LUTAR; nas telas de resultado o ATRIBUTOS desce.
func set_title_mode(on: bool) -> void:
	start_button.visible = on
	help_button.visible = on
	points_button.position.y = 506.0 if on else 560.0
	if not on:
		_help_panel.visible = false

# ---------- visibilidade ----------
func hide_all() -> void:
	pause_button.visible = false
	points_button.visible = false
	start_button.visible = false
	help_button.visible = false
	new_game_button.visible = false
	_help_panel.visible = false
	_pause_panel.visible = false
	_points_panel.visible = false
	_cards_panel.visible = false
	_owned_panel.visible = false
	_options_panel.visible = false

## Tela de atributos, de escolha de carta ou de leitura das cartas aberta.
func is_points_open() -> bool:
	return _points_panel.visible or _cards_panel.visible or _owned_panel.visible

func is_owned_open() -> bool:
	return _owned_panel.visible

func is_options_open() -> bool:
	return _options_panel.visible

func is_pause_open() -> bool:
	return _pause_panel.visible

## Verdadeiro se a posição cai num botão/painel visível (a cena não deve tratar esse toque como gesto).
func blocks(pos: Vector2) -> bool:
	if _points_panel.visible or _cards_panel.visible or _pause_panel.visible or _help_panel.visible or _owned_panel.visible or _options_panel.visible:
		return true
	for b in [pause_button, points_button, start_button, help_button, new_game_button]:
		if b.visible and Rect2(b.position, b.size).grow(6).has_point(pos):
			return true
	return false

func show_pause(on: bool) -> void:
	_pause_panel.visible = on
	if not on and _options_panel.visible:
		close_options()
	if on and _prog != null:
		var m := _prog.average_mastery()
		_pause_mastery.text = "Maestria média: %s (%s)" % [mastery_letter(m), _num(snappedf(m, 0.01))]

func set_points_badge(prog: Progression) -> void:
	var n := prog.unspent_points + prog.pending_cards
	points_button.text = "ATRIBUTOS (%d)" % n if n > 0 else "ATRIBUTOS"

## Botão ATRIBUTOS entre as lutas: carta pendente primeiro, depois os pontos.
func open_rewards(prog: Progression) -> void:
	if prog.pending_cards > 0:
		open_cards(prog)
	else:
		open_points(prog, true)

# ---------- novo jogo ----------
func _on_new_game() -> void:
	if _new_game_armed > 0.0:
		_new_game_armed = 0.0
		new_game_button.text = "NOVO JOGO"
		new_game_requested.emit()
		return
	_new_game_armed = 3.0
	new_game_button.text = "TOQUE DE NOVO PARA APAGAR"

func _process(delta: float) -> void:
	if _cards_lock > 0.0:
		_cards_lock -= minf(delta, 0.1)  # uma engasgada não encurta a trava
		_cards_shield.visible = _cards_lock > 0.0
	if _new_game_armed > 0.0:
		_new_game_armed -= delta
		if _new_game_armed <= 0.0 or not new_game_button.visible:
			_new_game_armed = 0.0
			new_game_button.text = "NOVO JOGO"

# ---------- como jogar ----------
func _build_help_panel() -> void:
	_help_panel = ColorRect.new()
	(_help_panel as ColorRect).color = Color(0, 0, 0, 0.7)
	_help_panel.size = Vector2(W, H)
	_help_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_help_panel)
	var frame := FramePanel.new()
	frame.position = Vector2(24, 130)
	frame.size = Vector2(W - 48, 380)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_help_panel.add_child(frame)
	var box := VBoxContainer.new()
	box.position = Vector2(44, 150)
	box.size = Vector2(W - 88, 340)
	box.add_theme_constant_override("separation", 8)
	_help_panel.add_child(box)
	var t := _label("COMO JOGAR", 22, COL_GOLD, "head")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var rows := [["Deslizar para o lado", "Rolar e desviar  (A / D)"], ["Deslizar para cima", "Pular a onda baixa, rolar não evita  (Espaço)"],
		["Tocar", "Atirar com o arco  (W)"], ["Deslizar para baixo", "Beber poção  (Q)"]]
	for r in rows:
		var name_l := _label(r[0], 16, COL_GOLD, "bold")
		var desc_l := _label(r[1], 14, COL_TEXT)
		box.add_child(name_l)
		box.add_child(desc_l)
	var tip := _label("Tire 60% da vida em 2 s (chefe: 20%) para atordoar. Rolar no último instante devolve estamina.", 13, COL_DIM)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(tip)
	var ok := _button("ENTENDI", 15, "ui_voltar")
	ok.custom_minimum_size = Vector2(0, 42)
	ok.pressed.connect(func(): _help_panel.visible = false)
	box.add_child(ok)

# ---------- pause ----------
func _build_pause_panel() -> void:
	_pause_panel = ColorRect.new()
	(_pause_panel as ColorRect).color = Color(0, 0, 0, 0.72)
	_pause_panel.size = Vector2(W, H)
	_pause_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_pause_panel)
	var frame := FramePanel.new()
	frame.position = Vector2(60, 125)
	frame.size = Vector2(240, 390)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_panel.add_child(frame)
	var box := VBoxContainer.new()
	box.position = Vector2(80, 142)
	box.size = Vector2(200, 356)
	box.add_theme_constant_override("separation", 12)
	_pause_panel.add_child(box)
	var t := _label("PAUSA", 30, COL_GOLD, "title")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	_pause_mastery = _label("", 14, COL_TEXT)
	_pause_mastery.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_pause_mastery)
	var cont := _button("CONTINUAR", 17, "")
	cont.custom_minimum_size = Vector2(200, 46)
	cont.pressed.connect(func(): resume_requested.emit())
	box.add_child(cont)
	_pause_attrs = _button("ATRIBUTOS / CARTAS", 15)  # as cartas abrem por dentro dos atributos (24/12/2026)
	_pause_attrs.custom_minimum_size = Vector2(200, 46)
	_pause_attrs.pressed.connect(func(): open_points(_prog, false))
	box.add_child(_pause_attrs)
	_pause_options = _button("OPÇÕES", 17)
	_pause_options.custom_minimum_size = Vector2(200, 46)
	_pause_options.pressed.connect(open_options)
	box.add_child(_pause_options)
	var home := _button("MENU INICIAL", 17, "ui_voltar")
	home.custom_minimum_size = Vector2(200, 46)
	home.pressed.connect(func(): title_requested.emit())
	box.add_child(home)
	var warn := _label("A batalha fica salva e continua de onde parou.", 12, COL_DIM)
	warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(warn)

## Guarda a progressão usada pelo botão "Atributos" do pause.
func set_progression(prog: Progression) -> void:
	_prog = prog

# ---------- opções (24/12/2026) ----------
func set_opcoes(o: Opcoes) -> void:
	_opcoes = o

func _build_options_panel() -> void:
	_options_panel = ColorRect.new()
	(_options_panel as ColorRect).color = Color(0, 0, 0, 0.72)
	_options_panel.size = Vector2(W, H)
	_options_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_options_panel)
	var frame := FramePanel.new()
	frame.position = Vector2(40, 36)
	frame.size = Vector2(280, 568)
	frame.fill = Color(UIStyle.STONE, 1.0)  # cobre a pausa, que continua aberta por baixo
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_options_panel.add_child(frame)
	var box := VBoxContainer.new()
	box.position = Vector2(62, 54)
	box.size = Vector2(236, 528)
	box.add_theme_constant_override("separation", 8)
	_options_panel.add_child(box)
	var t := _label("OPÇÕES", 26, COL_GOLD, "title")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	_toggle_row(box, "som", "Som")
	_volume_row(box, "musica", "Música")
	_volume_row(box, "efeitos", "Efeitos")
	_toggle_row(box, "tremor", "Tremor da tela")
	_toggle_row(box, "numeros", "Números de dano")
	_toggle_row(box, "vibracao", "Vibração")
	_toggle_row(box, "dados", "Enviar dados")
	var dica := _label("Resultado das lutas, sem nome nem contato. Mostra quais inimigos estão fortes ou fracos demais, para equilibrar o jogo.", 12, COL_DIM)
	dica.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(dica)
	var back := _button("VOLTAR", 15, "ui_voltar")
	back.custom_minimum_size = Vector2(140, 44)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(close_options)
	box.add_child(back)

func _toggle_row(box: VBoxContainer, key: String, nome: String) -> void:
	var row := HBoxContainer.new()
	var l := _label(nome, 17, COL_TEXT, "bold")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var b := _button("", 13, "")
	b.custom_minimum_size = Vector2(106, 40)
	b.pressed.connect(func(): _on_toggle(key))
	row.add_child(l)
	row.add_child(b)
	box.add_child(row)
	_liga[key] = b

func _on_toggle(key: String) -> void:
	var on: bool = not _opcoes.get(key)
	_opcoes.set(key, on)
	_opcoes.salvar()
	_show_toggles()
	options_changed.emit()
	som.emit("ui_toque", 0.0, 0)
	if key == "vibracao" and on:
		vibration_sample.emit()

## Desligado fica apagado; com o som desligado os dois volumes também apagam e não aceitam toque.
func _show_toggles() -> void:
	for key in _liga:
		var on: bool = _opcoes.get(key)
		_liga[key].text = "LIGADO" if on else "DESLIGADO"
		_liga[key].add_theme_color_override("font_color", COL_GOLD if on else COL_DIM)
	for key in _vol:
		_vol[key]["slider"].editable = _opcoes.som
		_vol[key]["slider"].modulate.a = 1.0 if _opcoes.som else 0.35
		_vol[key]["valor"].modulate.a = 1.0 if _opcoes.som else 0.35

func _volume_row(box: VBoxContainer, key: String, nome: String) -> void:
	var head := HBoxContainer.new()
	var l := _label(nome, 17, COL_TEXT, "bold")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var valor := _label("", 15, COL_GOLD, "bold")
	head.add_child(l)
	head.add_child(valor)
	box.add_child(head)
	var s := HSlider.new()
	s.max_value = 100.0
	s.step = 5.0
	s.focus_mode = Control.FOCUS_NONE
	s.scrollable = false
	s.custom_minimum_size = Vector2(0, 36)  # área de toque
	UIStyle.style_slider(s)
	s.value_changed.connect(func(v: float): _on_volume(key, v))
	s.drag_ended.connect(func(_mudou: bool): _on_volume_solto(key))
	box.add_child(s)
	_vol[key] = {"slider": s, "valor": valor}

func open_options() -> void:
	for key in _vol:
		var v := roundf(float(_opcoes.get(key)) * 100.0)
		_vol[key]["slider"].set_value_no_signal(v)
		_show_volume(key, v)
	_show_toggles()
	_options_panel.visible = true

func close_options() -> void:
	_options_panel.visible = false
	_opcoes.salvar()

func _show_volume(key: String, v: float) -> void:
	_vol[key]["valor"].text = "%d%%" % int(v) if v > 0.0 else "Mudo"

func _on_volume(key: String, v: float) -> void:
	_opcoes.set(key, v / 100.0)
	_show_volume(key, v)
	options_changed.emit()

## Soltou o controle: grava, e nos efeitos toca um golpe de amostra (a música já está tocando).
func _on_volume_solto(key: String) -> void:
	_opcoes.salvar()
	if key == "efeitos":
		som.emit("golpe_aco_feixe", 0.0, 1)

# ---------- atributos ----------
func _build_points_panel() -> void:
	_points_panel = ColorRect.new()
	(_points_panel as ColorRect).color = COL_PANEL
	_points_panel.size = Vector2(W, H)
	_points_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_points_panel)
	var frame := FramePanel.new()
	frame.position = Vector2(8, 10)
	frame.size = Vector2(W - 16, H - 20)
	frame.fill = Color(UIStyle.STONE, 0.6)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_points_panel.add_child(frame)

	var box := VBoxContainer.new()
	box.position = Vector2(20, 24)
	box.size = Vector2(W - 40, H - 48)
	box.add_theme_constant_override("separation", 10)
	_points_panel.add_child(box)

	var title := _label("ATRIBUTOS", 26, COL_GOLD, "title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_header = _label("", 14, COL_TEXT)
	_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_header)
	_summary = _label("", 14, COL_TEXT)
	_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_summary)
	_avail = _label("", 16, COL_GOLD, "bold")
	_avail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_avail)

	for a in ATTRS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 0)
		var name_l := _label("", 16, COL_TEXT, "bold")
		var desc_l := _label("", 13, COL_DIM)
		desc_l.clip_text = true  # nunca empurra os botões + e − para fora da tela
		desc_l.custom_minimum_size = Vector2(10, 0)
		info.add_child(name_l)
		info.add_child(desc_l)
		row.add_child(info)
		var minus := _button("−", 20, "")
		minus.custom_minimum_size = Vector2(44, 44)
		var key: String = a[0]
		minus.pressed.connect(func(): _change(key, -1))
		var plus := _button("+", 20, "")
		plus.custom_minimum_size = Vector2(44, 44)
		plus.pressed.connect(func(): _change(key, 1))
		row.add_child(minus)
		row.add_child(plus)
		box.add_child(row)
		_rows[key] = {"name": name_l, "desc": desc_l, "minus": minus, "plus": plus}

	_points_cards = _button("CARTAS", 15)
	_points_cards.custom_minimum_size = Vector2(180, 40)
	_points_cards.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_points_cards.pressed.connect(func(): open_owned(_prog))
	box.add_child(_points_cards)

	_owned = _label("", 12, COL_TEXT)
	_owned.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_owned.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_owned)

	_note = _label("", 12, COL_DIM)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_note)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	_confirm = _button("CONFIRMAR", 15)
	_confirm.custom_minimum_size = Vector2(140, 44)
	_confirm.pressed.connect(_apply)
	var back := _button("VOLTAR", 15, "ui_voltar")
	back.custom_minimum_size = Vector2(120, 44)
	back.pressed.connect(close_points)
	buttons.add_child(_confirm)
	buttons.add_child(back)
	box.add_child(buttons)

## editable = false: só visualizar (no pause, ou no título com luta salva).
func open_points(prog: Progression, editable: bool) -> void:
	_prog = prog
	_editable = editable
	_draft = {"vit": 0, "vig": 0, "str": 0, "dex": 0, "cri": 0}
	_ponto = 0
	_cards_panel.visible = false
	_points_panel.visible = true
	_refresh()

func close_points() -> void:
	_points_panel.visible = false
	points_closed.emit()

func _available() -> int:
	var n := _prog.unspent_points
	for k in _draft:
		n -= _draft[k]
	return n

func _change(key: String, d: int) -> void:
	if not _editable:
		return
	if d > 0 and _available() <= 0:
		return
	if d < 0 and _draft[key] <= 0:
		return
	_draft[key] += d
	if d > 0:
		_ponto = _ponto % 5 + 1  # cada ponto sobe uma nota
		som.emit("ponto", 0.0, _ponto)
	else:
		som.emit("ui_voltar", 0.0, 0)
	_refresh()

func _apply() -> void:
	if not _editable:
		return
	for k in _draft:
		for i in range(_draft[k]):
			_prog.allocate_point(k)
	_draft = {"vit": 0, "vig": 0, "str": 0, "dex": 0, "cri": 0}
	progress_changed.emit()
	close_points()  # confirmou: fecha a janela

func _refresh() -> void:
	var p := _prog
	var pts := {}
	var weapon := p.weapon_bonuses
	for k in p.points:
		pts[k] = p.points[k] + _draft[k]
	var s := Stats.compute(pts, weapon, p.mods())
	var cur := p.stats()
	var xp_line := "XP %s" % _num(p.xp())
	xp_line += " / %s" % _num(float(Progression.threshold_centi(p.level + 1)) / GameConfig.XP_PRECISION)
	var m := p.average_mastery()
	_header.text = "Nível %d  ·  %s\nMaestria média: %s (%s)" % [p.level, xp_line, mastery_letter(m), _num(snappedf(m, 0.01))]
	_summary.text = "HP %s   Estamina %s   Dano %s\nAtaques/s %s   Crítico %s%%" % [_diff(cur["hp"], s["hp"]),
		_diff(cur["stamina"], s["stamina"]), _diff(cur["damage"], s["damage"]), _diff(cur["aps"], s["aps"]),
		_diff(cur["crit"], s["crit"])]
	if weapon > 0:
		_summary.text += "\nBônus de arma: %d × %s%%" % [weapon, _num(GameConfig.WEAPON_BONUS_PERCENT)]
	var avail := _available()
	_avail.text = "Pontos para distribuir: %d" % avail if _editable else "Pontos guardados: %d" % p.unspent_points

	var per := {"vit": [GameConfig.VIT_HP], "vig": [GameConfig.VIG_STAMINA], "str": [_num(GameConfig.STR_DAMAGE_PERCENT)],
		"dex": [_num(GameConfig.DEX_APS_PERCENT), _num(GameConfig.APS_MAX)],
		"cri": [_num(GameConfig.CRI_CRIT_PERCENT), _num(GameConfig.CRIT_MAX_PERCENT + p.mods()["crit_cap_add"]), _num(cur["crit_mult"])]}
	for a in ATTRS:
		var k: String = a[0]
		var r: Dictionary = _rows[k]
		var extra := "  (+%d)" % _draft[k] if _draft[k] > 0 else ""
		r["name"].text = "%s: %d%s" % [a[1], p.points[k], extra]
		r["desc"].text = (a[2] % per[k]) + ("" if k == "dex" or k == "cri" else " por ponto")
		r["plus"].visible = _editable
		r["minus"].visible = _editable
		r["plus"].disabled = avail <= 0
		r["minus"].disabled = _draft[k] <= 0

	_points_cards.text = _cards_label(p)
	_owned.visible = p.pending_cards > 0
	if p.pending_cards > 0:
		_owned.text = "Carta para escolher: toque em VOLTAR e em ATRIBUTOS." if _editable \
			else "Carta pendente: você escolhe depois desta batalha."

	var has_draft: bool = _draft["vit"] + _draft["vig"] + _draft["str"] + _draft["dex"] + _draft["cri"] > 0
	_confirm.visible = _editable
	_confirm.disabled = not has_draft
	if not _editable:
		_note.text = "Durante a batalha só dá para ver. Distribua os pontos entre as batalhas."
	elif has_draft:
		_note.text = "Toque em Confirmar para aplicar. Vale a partir da próxima batalha."
	else:
		_note.text = ""

# ---------- cartas que o jogador tem (só leitura, 22/12/2026) ----------
## Ids diferentes, na ordem em que foram escolhidas.
func _owned_ids(p: Progression) -> Array:
	var ids: Array = []
	for id in p.cards:
		if not ids.has(id):
			ids.append(id)
	return ids

func _cards_label(p: Progression) -> String:
	var n := _owned_ids(p).size()
	return "CARTAS (%d)" % n if n > 0 else "CARTAS"

func _build_owned_panel() -> void:
	_owned_panel = ColorRect.new()
	(_owned_panel as ColorRect).color = Color(COL_PANEL, 1.0)
	_owned_panel.size = Vector2(W, H)
	_owned_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_owned_panel)
	var frame := FramePanel.new()
	frame.position = Vector2(8, 10)
	frame.size = Vector2(W - 16, H - 20)
	frame.fill = Color(UIStyle.STONE, 0.6)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_owned_panel.add_child(frame)
	var title := _label("SUAS CARTAS", 24, COL_GOLD, "title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(20, 22)
	title.size = Vector2(W - 40, 34)
	_owned_panel.add_child(title)
	_owned_sub = _label("", 13, COL_DIM)
	_owned_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_owned_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_owned_sub.position = Vector2(24, 58)
	_owned_sub.size = Vector2(W - 48, 36)
	_owned_panel.add_child(_owned_sub)
	_owned_scroll = ScrollContainer.new()
	_owned_scroll.position = Vector2(20, 100)
	_owned_scroll.size = Vector2(W - 40, 456)
	_owned_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_owned_scroll.scroll_deadzone = 6
	_owned_panel.add_child(_owned_scroll)
	_owned_box = VBoxContainer.new()
	_owned_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_owned_box.mouse_filter = Control.MOUSE_FILTER_PASS  # deixa o arrastar chegar à lista
	_owned_box.add_theme_constant_override("separation", 8)
	_owned_scroll.add_child(_owned_box)
	var back := _button("VOLTAR", 15, "ui_voltar")
	back.position = Vector2((W - 140) / 2.0, 568)
	back.size = Vector2(140, 44)
	back.pressed.connect(close_owned)
	_owned_panel.add_child(back)

## Abre por cima da pausa ou dos atributos; VOLTAR só fecha, e a tela de baixo continua como estava.
func open_owned(prog: Progression) -> void:
	for c in _owned_box.get_children():
		_owned_box.remove_child(c)
		c.queue_free()
	var ids := _owned_ids(prog)
	_owned_sub.text = "Você ainda não tem cartas. Elas aparecem depois das batalhas 1 e 4 de cada estágio." if ids.is_empty() \
		else "No máximo %d cartas diferentes. Repetida melhora até o nível III; com %d, dá para trocar." % [CartasConfig.HAND_LIMIT, CartasConfig.HAND_LIMIT]
	for id in ids:
		_owned_box.add_child(_owned_card(CartasConfig.by_id(id), CartasConfig.level_of(id, prog.cards)))
	_owned_scroll.scroll_vertical = 0
	_owned_panel.visible = true

func close_owned() -> void:
	_owned_panel.visible = false

func _owned_card(card: Dictionary, level: int) -> Control:
	var col: Color = RARITY_COLORS[card["rarity"]]
	var pact: bool = card["rarity"] == "pact"
	var b := PanelContainer.new()
	var st := UIStyle._box(Color("#241216", 0.98) if pact else Color(UIStyle.STONE_HI, 0.97), col, 2)
	st.content_margin_left = 12
	st.content_margin_right = 12
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	b.add_theme_stylebox_override("panel", st)
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 1)
	b.add_child(v)
	var tag := _label("%s  ·  nível %d de %d" % [_card_tag(card), level, CartasConfig.COPIES_PER_CARD], 11, col, "head")
	var nm := _label(CartasConfig.name_at(card, level), 17, COL_TEXT, "title")
	var tx := _label(CartasConfig.text_at(card, level), 14, COL_TEXT)
	for l in [tag, nm, tx]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
	return b

# ---------- escolha de carta ----------
const SOM_CARTA := {"common": "carta_comum", "rare": "carta_rara", "special": "carta_especial", "pact": "carta_pacto"}
const RARITY_COLORS := {"common": Color("#9a9180"), "rare": Color("#7fa8d6"), "special": Color("#e2c983"), "pact": Color("#d2412b")}

func _build_cards_panel() -> void:
	_cards_panel = ColorRect.new()
	(_cards_panel as ColorRect).color = COL_PANEL
	_cards_panel.size = Vector2(W, H)
	_cards_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_cards_panel)
	var frame := FramePanel.new()
	frame.position = Vector2(8, 10)
	frame.size = Vector2(W - 16, H - 20)
	frame.fill = Color(UIStyle.STONE, 0.6)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cards_panel.add_child(frame)
	var box := VBoxContainer.new()
	box.position = Vector2(20, 26)
	box.size = Vector2(W - 40, H - 52)
	box.add_theme_constant_override("separation", 10)
	_cards_panel.add_child(box)
	_cards_title = _label("ESCOLHA UMA CARTA", 24, COL_GOLD, "title")
	_cards_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_cards_title)
	_cards_sub = _label("", 13, COL_DIM)
	_cards_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cards_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_cards_sub)
	_cards_box = VBoxContainer.new()
	_cards_box.add_theme_constant_override("separation", 12)
	box.add_child(_cards_box)
	var hint := _label("As cartas ficam com você, mesmo ao morrer.", 12, COL_DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)
	_cards_shield = Control.new()
	_cards_shield.size = Vector2(W, H)
	_cards_shield.mouse_filter = Control.MOUSE_FILTER_STOP
	_cards_shield.visible = false
	_cards_panel.add_child(_cards_shield)

func _lock_cards() -> void:
	_cards_lock = CARDS_LOCK
	_cards_shield.visible = true

## Letra da maestria média (arredonda a média: 1,5 = A).
static func mastery_letter(m: float) -> String:
	return ["C", "B", "A", "S"][clampi(int(roundf(m)), 0, 3)]

## Abre a escolha de carta (depois das batalhas 1 e 4 de cada estágio). Depois da escolha abre os pontos, se houver.
func open_cards(prog: Progression) -> void:
	_prog = prog
	_points_panel.visible = false
	_cards_panel.visible = true
	_swap_for = ""
	som.emit("carta_abre", 0.0, 0)
	_lock_cards()
	_refresh_cards()

func _refresh_cards() -> void:
	var p := _prog
	var drawn := p.card_offer.is_empty()
	var offer := p.get_card_offer()
	if offer.is_empty():  # 23/12/2026: baralho vazio; sem isto a tela ficava sem botões e sem saída
		p.discard_pending_cards()
		progress_changed.emit()
		_close_cards()
		return
	if drawn:
		progress_changed.emit()  # grava o sorteio: reabrir o jogo mostra as mesmas cartas
	if _swap_for != "":
		_show_swap()
		return
	_cards_title.text = "ESCOLHA UMA CARTA"
	var m := p.average_mastery()
	_cards_sub.text = "Nível %d  ·  maestria média: %s\nQuanto melhor a maestria, mais cartas raras." % [p.level, mastery_letter(m)]
	if p.hand_full():
		_cards_sub.text = "Você já tem %d cartas, o máximo.\nMelhore uma delas ou troque por uma nova." % CartasConfig.HAND_LIMIT
	if p.pending_cards > 1:
		_cards_sub.text += "\n%d escolhas pendentes" % p.pending_cards
	for c in _cards_box.get_children():
		c.queue_free()
	# o Pacto sempre aparece primeiro (só a ordem na tela; o sorteio não muda)
	var shown: Array = []
	for id in offer:
		if CartasConfig.by_id(id)["rarity"] == "pact":
			shown.append(id)
	for id in offer:
		if not shown.has(id):
			shown.append(id)
	for id in shown:
		_cards_box.add_child(_card_button(CartasConfig.by_id(id)))
	if p.hand_full():
		_cards_box.add_child(_wide_button("FICAR COM AS MINHAS", _skip))

func _wide_button(text: String, action: Callable) -> Button:
	var b := _button(text, 14)
	b.custom_minimum_size = Vector2(200, 40)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(action)
	return b

## Mão cheia e carta nova escolhida: a lista das suas cartas, para dizer qual sai.
func _show_swap() -> void:
	for c in _cards_box.get_children():
		c.queue_free()
	_cards_title.text = "QUAL CARTA SAI?"
	_cards_sub.text = "%s entra no nível I.\nA carta que sair perde todos os níveis." % CartasConfig.by_id(_swap_for)["name"]
	for id in _owned_ids(_prog):
		_cards_box.add_child(_swap_button(CartasConfig.by_id(id), CartasConfig.level_of(id, _prog.cards)))
	_cards_box.add_child(_wide_button("VOLTAR", func():
		_swap_for = ""
		_refresh_cards()))

func _swap_button(card: Dictionary, level: int) -> Button:
	var col: Color = RARITY_COLORS[card["rarity"]]
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(W - 40, 60)
	b.add_theme_stylebox_override("normal", UIStyle._box(Color(UIStyle.STONE_HI, 0.97), col, 2))
	b.add_theme_stylebox_override("hover", UIStyle._box(Color("#2e2530"), col.lightened(0.3), 2))
	b.add_theme_stylebox_override("pressed", UIStyle._box(Color("#3a2a1e"), UIStyle.GOLD, 3))
	var v := VBoxContainer.new()
	v.position = Vector2(12, 5)
	v.size = Vector2(W - 64, 50)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 0)
	var nm := _label(CartasConfig.name_at(card, level), 15, COL_TEXT, "title")
	var text := CartasConfig.text_at(card, level)
	var free := int(card.get("unspent", 0)) * level
	if free > 0:
		text = "Sair tira %d pontos, dos livres e do maior atributo" % free
	var tx := _label(text, 12, COL_DIM)
	tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tx.custom_minimum_size = Vector2(W - 64, 0)
	for l in [nm, tx]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
	b.add_child(v)
	var id: String = card["id"]
	b.pressed.connect(func(): _pick(_swap_for, id))
	return b

func _skip() -> void:
	var offer: Array = _prog.card_offer.duplicate()
	if _prog.skip_card():
		card_chosen.emit(offer, "", "", _prog.cards.duplicate())
		_after_pick()

## "ATAQUE  ·  COMUM" (ou só um, quando os dois são iguais).
func _card_tag(card: Dictionary) -> String:
	var cat: String = CartasConfig.CATEGORY_NAMES[card["category"]].to_upper()
	var rar: String = CartasConfig.RARITY_NAMES[card["rarity"]].to_upper()
	return cat if cat == rar else "%s  ·  %s" % [cat, rar]

func _card_button(card: Dictionary) -> Button:
	var have := CartasConfig.level_of(card["id"], _prog.cards)  # > 0: esta cópia é uma melhoria
	var col: Color = RARITY_COLORS[card["rarity"]]
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(W - 40, 118 if have == 0 else 136)
	b.add_theme_stylebox_override("normal", UIStyle._box(Color(UIStyle.STONE_HI, 0.97), col, 2))
	b.add_theme_stylebox_override("hover", UIStyle._box(Color("#2e2530"), col.lightened(0.3), 2))
	b.add_theme_stylebox_override("pressed", UIStyle._box(Color("#3a2a1e"), UIStyle.GOLD, 3))
	var v := VBoxContainer.new()
	v.position = Vector2(14, 10)
	v.size = Vector2(W - 68, 98)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 2)
	var tag := _label(_card_tag(card), 11, col, "head")
	var nm := _label(CartasConfig.name_at(card, have + 1), 19 if have == 0 else 17, COL_TEXT, "title")
	var tx := _label(card["text"], 14, COL_TEXT)
	if have > 0:
		tag.text = "MELHORIA  ·  " + _card_tag(card)
	elif _prog.hand_full():
		tag.text = "TROCA  ·  " + _card_tag(card)
	if have > 0:
		tx.text = "Antes: %s\nAgora: %s" % [CartasConfig.text_at(card, have), CartasConfig.text_at(card, have + 1)]
		tx.add_theme_font_size_override("font_size", 13)
	tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tx.custom_minimum_size = Vector2(W - 68, 0)
	for l in [tag, nm, tx]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
	b.add_child(v)
	var id: String = card["id"]
	if card["rarity"] == "pact":
		var fr := PactFrame.new()
		fr.symbol = _pact_symbol(id)
		fr.size = b.custom_minimum_size
		fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(fr)
		tx.custom_minimum_size = Vector2(W - 124, 0)  # o texto não passa por cima do símbolo
		v.size = Vector2(W - 124, 98)
		b.add_theme_stylebox_override("normal", UIStyle._box(Color("#241216", 0.98), col, 2))
	b.pressed.connect(func(): _pick(id))
	return b

## Símbolo do Pacto: sorteado uma vez por oferta (reabrir a tela mostra o mesmo).
var _pact_symbols := {}
func _pact_symbol(id: String) -> int:
	var key := "%s|%s" % [id, str(_prog.card_offer)]
	if not _pact_symbols.has(key):
		_pact_symbols[key] = randi() % PactFrame.SYMBOLS
	return _pact_symbols[key]

func _pick(id: String, out_id: String = "") -> void:
	if out_id == "" and _prog.hand_full() and not _prog.cards.has(id):
		_swap_for = id
		som.emit("ui_toque", 0.0, 0)
		_lock_cards()
		_refresh_cards()
		return
	var melhoria := _prog.cards.has(id)
	var offer: Array = _prog.card_offer.duplicate()
	var before: Array = _prog.cards.duplicate()
	if _prog.pick_card(id, out_id):
		card_chosen.emit(offer, id, out_id, before)
		som.emit("carta_melhoria" if melhoria else SOM_CARTA[CartasConfig.by_id(id)["rarity"]], 0.0, 0)
		_after_pick()

func _after_pick() -> void:
	_swap_for = ""
	progress_changed.emit()
	if _prog.pending_cards > 0:
		_lock_cards()
		_refresh_cards()
		return
	_close_cards()

## Fecha a escolha de carta e abre os pontos, se houver.
func _close_cards() -> void:
	_cards_panel.visible = false
	if _prog.unspent_points > 0:
		open_points(_prog, true)
	else:
		points_closed.emit()

# ---------- utilidades ----------
func _num(x: float) -> String:
	return str(int(x)) if is_equal_approx(x, roundf(x)) else ("%.2f" % x).rstrip("0").rstrip(".")

func _diff(a: float, b: float) -> String:
	return _num(a) if is_equal_approx(a, b) else "%s→%s" % [_num(a), _num(b)]

func _label(text: String, size: int, col: Color, kind: String = "body") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UIStyle.font(kind))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

## som_nome: efeito ao tocar ("" = quem trata o toque escolhe o som).
func _button(text: String, size: int, som_nome: String = "ui_toque") -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	if som_nome != "":
		b.pressed.connect(func(): som.emit(som_nome, 0.0, 0))
	return b
