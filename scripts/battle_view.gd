class_name BattleView
extends Node2D
## Desenho da luta (falso 3D com sprites). Só LÊ o estado de Battle: nunca altera regras.
## Porta do render do protótipo (arena-sprites/index.html).

const W := 360.0
const H := 640.0
const CX := 180.0
const CY := 280.0
const HOR := 305.0
const BOSS_Z := 90.0

# quadros do jogador: 0-3 idle, 4-7 pulo, 8-15 rolar, 16-21 atirar, 22-23 dano, 24-29 beber, 30-33 morte
const PF_IDLE := 0
const PF_JUMP := 4
const PF_ROLL := 8
const PF_ATK := 16
const PF_HURT := 22
const PF_DRINK := 24
const PF_DEAD := 30
# quadros do chefe (12 por variante; a fúria começa no 12)
const BF_IDLE := 0
const BF_WIND := 4
const BF_RAISE := 5
const BF_HOLD := 6
const BF_STRIKE := 7
const BF_STRIKE_END := 8
const BF_REC := 9
const BF_FURY := 12

# estado de apresentação (preenchido por main.gd)
var battle: Battle
var cam := FakeCam.new()
var game_state := "title"
var end_t := 0.0
var now := 0.0
var shake := 0.0
var boss_flash := 0.0
var msg := ""
var msg_t := 0.0
var countdown := 0.0  # > 0: contagem "3, 2, 1" antes de a luta voltar
var fx: Array = []
# números flutuantes: {"v": float, "kind": "enemy"|"player"|"heal", "a": idade, "dx": desvio, "big": bool}
var nums: Array = []
const NUM_LIFE := 0.9
const NUM_COLORS := {"enemy": Color(1, 1, 1), "player": Color(0.93, 0.2, 0.17), "heal": Color(0.36, 0.86, 0.38),
	"enemy_heal": Color(0.36, 0.86, 0.38), "crit": Color(1.0, 0.84, 0.25)}  # crit: crítico em amarelo (14/12/2026)
# campanha (textos prontos, montados por main.gd)
var enemy_name := "O GUARDIÃO SEM NOME"
var campaign_line := ""
var result_lines: Array = []
var result_grade := ""  # nota da vitória (selo); vazio nas outras telas
var is_boss := false
# menu inicial: {"cleared": [índices vencidos], "current": índice, "next": nome, "level_line": texto}
var title_info := {}
# rastro das barras de vida (só visual)
var juice := AnimJuice.new()  # acabamento das animações (só visual)
# esqueleto do arqueiro desenhado por código (alvos suavizados a cada quadro) e capa que balança
var _rig := {}
var _rig_for: Battle
var _cape := 0.0
var _last_ang := 0.0
var _ghost_for: Battle
var _ghost := {"e": [1.0, 1.0, 0.0], "p": [1.0, 1.0, 0.0]}

var _sheets := {}
var _folha_eid := ""
var _folha_mob: FolhaDesenhada = null
var _desenhos := {}  # folhas desenhadas à mão já procuradas (FolhaDesenhada ou null)
var _sky: Texture2D
var _ridge1: Texture2D
var _ridge2: Texture2D
var _font: Font
var _xf := Transform2D.IDENTITY
var _pillars: Array = []

func _ready() -> void:
	_sheets["boss"] = SpriteSheet.new("res://assets/sprites/boss.png", 480, 464, 240, 404, 0.75, 6)
	_sheets["player"] = SpriteSheet.new("res://assets/sprites/player.png", 128, 128, 64, 116, 0.5, 8)
	_sheets["pillar"] = SpriteSheet.new("res://assets/sprites/pillar.png", 96, 220, 48, 210, 0.5, 3)
	_sheets["orb"] = SpriteSheet.new("res://assets/sprites/orb.png", 64, 64, 32, 32, 0.5, 4)
	_sheets["arrow"] = SpriteSheet.new("res://assets/sprites/arrow.png", 96, 16, 96, 8, 0.5, 1)
	_sky = load("res://assets/sprites/sky.png")
	_ridge1 = load("res://assets/sprites/ridge1.png")
	_ridge2 = load("res://assets/sprites/ridge2.png")
	_font = ThemeDB.fallback_font
	for i in range(14):
		_pillars.append({"a": i * TAU / 14.0 + 0.1, "h": 50.0 + float((i * 37) % 30), "fl": i % 2 == 0})

# ---------- helpers ----------
func _pos(th: float, r: float) -> Vector2:
	return FakeCam.world_pos(th, r)

func _arc(r: float, a0: float, a1: float, n: int, cx: float = CX, cy: float = CY) -> Array:
	var o: Array = []
	for i in range(n + 1):
		var t := a0 + (a1 - a0) * i / n
		o.append(Vector2(cx + r * cos(t), cy + r * sin(t)))
	return o

func _pts(pts: Array, z: float = 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		var q: Variant = cam.project(p.x, p.y, z)
		if q != null:
			out.append(Vector2(q[0], q[1]))
	return out

func _poly(pts: Array, color: Color) -> void:
	var p := _pts(pts)
	if p.size() >= 3:
		draw_colored_polygon(p, color)

func _line(pts: Array, color: Color, width: float) -> void:
	var p := _pts(pts)
	if p.size() >= 2:
		draw_polyline(p, color, width)

func _wall(pts: Array, z1: float, color: Color) -> void:
	for i in range(pts.size() - 1):
		var a: Variant = cam.project(pts[i].x, pts[i].y, 0.0)
		var b: Variant = cam.project(pts[i + 1].x, pts[i + 1].y, 0.0)
		var c: Variant = cam.project(pts[i + 1].x, pts[i + 1].y, z1)
		var d: Variant = cam.project(pts[i].x, pts[i].y, z1)
		if a == null or b == null or c == null or d == null:
			continue
		draw_colored_polygon(PackedVector2Array([Vector2(a[0], a[1]), Vector2(b[0], b[1]), Vector2(c[0], c[1]), Vector2(d[0], d[1])]), color)

func _quad(a: float, hw: float) -> Array:
	var p0 := _pos(a, 0.0)
	var p1 := _pos(a, GameConfig.ARENA_RADIUS)
	var off := Vector2(-sin(a) * hw, cos(a) * hw)
	return [p0 + off, p1 + off, p1 - off, p0 - off]

func _txt(s: String, x: float, y: float, size: int, col: Color, align: int = 0) -> void:
	match align:
		0:
			draw_string(_font, Vector2(x - 200.0, y), s, HORIZONTAL_ALIGNMENT_CENTER, 400.0, size, col)
		1:
			draw_string(_font, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, col)
		_:
			draw_string(_font, Vector2(x - 400.0, y), s, HORIZONTAL_ALIGNMENT_RIGHT, 400.0, size, col)

func _spr(key: String, frame: int, x: float, y: float, sc: float, flip: bool = false, flash: bool = false,
		tint: Color = Color.WHITE, sq: Vector2 = Vector2.ONE, rot: float = 0.0) -> void:
	var S: SpriteSheet = _sheets[key]
	draw_set_transform_matrix(_xf * Transform2D(rot, Vector2((-1.0 if flip else 1.0) * sq.x, sq.y), 0.0, Vector2(x, y)))
	var mod := Color(1.8, 1.8, 1.8, 1.0) if flash else tint
	draw_texture_rect_region(S.tex, S.dst_rect(sc), S.src_rect(frame), mod)
	draw_set_transform_matrix(_xf)

func _tile_offsets(wp: float) -> Array:
	var out: Array = []
	var ox := -cam.ca * wp / TAU
	var o := fposmod(ox, wp) - wp
	while o < W + 40.0:
		out.append(o)
		o += wp
	return out

# ---------- cenário ----------
func _draw_sky() -> void:
	draw_rect(Rect2(-60, -60, W + 120, HOR + 62), Color("#06050a"))
	for o in _tile_offsets(720.0):
		draw_texture_rect(_sky, Rect2(o, 0, 721, HOR), false)
	for o in _tile_offsets(1080.0):
		draw_texture_rect(_ridge1, Rect2(o, HOR + 2 - 80, 1081, 80), false)
	for o in _tile_offsets(1440.0):
		draw_texture_rect(_ridge2, Rect2(o, HOR + 2 - 80, 1441, 80), false)
	draw_rect(Rect2(-60, HOR, W + 120, H - HOR + 60), Color("#0a0809"))

func _draw_floor() -> void:
	var ar := GameConfig.ARENA_RADIUS
	var pr := GameConfig.ORBIT_RADIUS
	_poly(_arc(ar, 0, TAU, 80), Color("#1b1715"))
	_poly(_arc(150, 0, TAU, 56), Color("#211d1a"))
	_poly(_arc(80, 0, TAU, 36), Color("#29241f"))
	for i in range(12):
		_line([_pos(i * TAU / 12.0, 82.0), _pos(i * TAU / 12.0, ar)], Color(0.59, 0.49, 0.27, 0.16), 1.0)
	_line(_arc(pr, 0, TAU, 80), Color(0.59, 0.49, 0.27, 0.2), 1.0)
	_line(_arc(ar, 0, TAU, 80), Color("#7a6733"), 3.0)
	for i in range(12):  # névoa no horizonte
		draw_rect(Rect2(-60, HOR + i * 5.0, W + 120, 5.0), Color(0.227, 0.082, 0.086, 0.55 * (1.0 - i / 12.0)))

func _ground_hazards() -> void:
	var ar := GameConfig.ARENA_RADIUS
	var pr := GameConfig.ORBIT_RADIUS
	# Golpe seguinte de um padrão: se já há outro golpe ativo, o aviso pisca mais forte e mais grosso,
	# para não se perder enquanto o jogador rola do primeiro (só visual; as regras não mudam).
	var any_live := false
	for h0 in battle.hazards:
		if h0["age"] >= h0["telegraph"]:
			any_live = true
	for h in battle.hazards:
		var live: bool = h["age"] >= h["telegraph"]
		var u := minf(1.0, h["age"] / h["telegraph"])
		var wk := 1.0  # espessura extra do aviso do golpe seguinte
		if any_live and not live:
			var pulse := 0.5 + 0.5 * sin(h["age"] * 22.0)
			u = minf(1.0, 0.55 + 0.45 * u) * (0.75 + 0.25 * pulse)
			wk = 1.6 + 0.4 * pulse
		match h["kind"]:
			"beam":
				var pts: Array = [Vector2(CX, CY)]
				pts.append_array(_arc(ar, h["angle"] - h["width"], h["angle"] + h["width"], maxi(4, ceili(h["width"] * 10.0))))
				_poly(pts, Color(1.0, 0.27, 0.16, 0.85) if live else Color(0.86, 0.16, 0.12, 0.15 + 0.3 * u))
			"ring":
				if not live:
					var p := _pts(_arc(pr, 0, TAU, 72))
					var col := Color(1.0, 0.35, 0.24, 0.35 + 0.55 * u)
					var i := 0
					while i + 1 < p.size():
						draw_line(p[i], p[i + 1], col, 4.0 * wk)
						i += 2
			"gapring":
				if not live:  # aviso em roxo, com a brecha marcada em verde
					var gw: float = h["gap_width"]
					var gp := _pts(_arc(pr, h["gap"] + gw, h["gap"] + TAU - gw, 64))
					var gcol := Color(0.75, 0.35, 1.0, 0.35 + 0.55 * u)
					var j := 0
					while j + 1 < gp.size():
						draw_line(gp[j], gp[j + 1], gcol, 5.0 * wk)
						j += 2
					_line(_arc(pr, h["gap"] - gw, h["gap"] + gw, 10), Color(0.4, 1.0, 0.5, 0.4 + 0.5 * u), 4.0)
			"orb":
				var t := _pos(h["angle"], pr)
				_poly(_arc(40.0 if live else 40.0 * u, 0, TAU, 20, t.x, t.y),
					Color(1.0, 0.47, 0.27, 0.85) if live else Color(0.86, 0.16, 0.12, 0.15 + 0.3 * u))
			"sweep":
				var a: float = h["angle"] if live else h["start"]
				_poly(_quad(a, 5.0 if live else 3.0 * wk), Color(1.0, 0.35, 0.2, 0.9) if live else Color(0.86, 0.16, 0.12, 0.3 + 0.5 * u))

func _standing_hazards() -> void:
	var ar := GameConfig.ARENA_RADIUS
	var pr := GameConfig.ORBIT_RADIUS
	for h in battle.hazards:
		if h["age"] < h["telegraph"]:
			continue
		match h["kind"]:
			"beam":
				_wall(_arc(ar, h["angle"] - h["width"], h["angle"] + h["width"], maxi(4, ceili(h["width"] * 10.0))), 60.0, Color(1.0, 0.31, 0.16, 0.32))
			"ring":
				_wall(_arc(h["radius"], 0, TAU, 56), 11.0, Color(1.0, 0.43, 0.24, 0.8))
			"gapring":  # mais alto que o anel comum: não dá para pular
				var gw2: float = h["gap_width"]
				_wall(_arc(h["radius"], h["gap"] + gw2, h["gap"] + TAU - gw2, 56), 40.0, Color(0.7, 0.3, 1.0, 0.75))
			"sweep":
				_wall([_pos(h["angle"], 0.0), _pos(h["angle"], ar)], 11.0, Color(1.0, 0.43, 0.24, 0.9))
			"orb":
				var t := _pos(h["angle"], pr)
				_wall(_arc(40, 0, TAU, 16, t.x, t.y), 50.0, Color(1.0, 0.43, 0.24, 0.45))

# ---------- personagens ----------
func _boss_frame(rec: bool, cast: bool) -> int:
	if cast:
		var t_max := -1.0
		var u_max := 0.0
		var any_live := false
		for h in battle.hazards:
			if h["age"] >= h["telegraph"]:
				any_live = true
				t_max = maxf(t_max, h["age"] - h["telegraph"])
			u_max = maxf(u_max, h["age"] / h["telegraph"])
		if any_live:
			return BF_STRIKE if t_max < 0.14 else BF_STRIKE_END
		if u_max < 0.3:
			return BF_WIND
		return BF_RAISE if u_max < 0.7 else BF_HOLD
	if rec:
		return BF_REC + int(now * 3.0) % 3
	return BF_IDLE + int(now * 3.5) % 4

func _player_frame() -> Dictionary:
	var p: Dictionary = battle.player
	if battle.state == "dead":
		return {"f": PF_DEAD + mini(3, int(end_t * 5.0)), "flip": false}
	if p["rolling"]:
		return {"f": PF_ROLL + mini(7, int(p["roll_t"] / GameConfig.ROLL_DURATION * 8.0)), "flip": p["roll_dir"] > 0}
	if p["shoot_t"] > 0.0:
		return {"f": PF_ATK + mini(5, int((GameConfig.SHOOT_DURATION - p["shoot_t"]) / GameConfig.SHOOT_DURATION * 6.0)), "flip": false}
	if p["drink_t"] > 0.0:
		return {"f": PF_DRINK + mini(5, int((1.0 - p["drink_t"]) * 6.0)), "flip": false}
	if p["invulnerable"] > 0.9:
		return {"f": PF_HURT + (0 if p["invulnerable"] > 1.0 else 1), "flip": false}
	if p["jump_t"] > 0.0:
		var u: float = 1.0 - p["jump_t"] / GameConfig.JUMP_DURATION
		var k := 0 if u < 0.12 else (1 if u < 0.45 else (2 if u < 0.75 else 3))
		return {"f": PF_JUMP + k, "flip": false}
	return {"f": PF_IDLE + int(now * 6.0) % 4, "flip": false}

## Pose do arqueiro desenhado por código (mesma lógica de _player_frame).
func _player_pose() -> Dictionary:
	var p: Dictionary = battle.player
	if battle.state == "dead":
		return {"kind": "dead", "u": minf(1.0, end_t / 0.7)}
	if p["rolling"]:
		return {"kind": "roll", "u": p["roll_t"] / GameConfig.ROLL_DURATION, "dir": -1.0 if p["roll_dir"] > 0 else 1.0}
	if p["shoot_t"] > 0.0:
		return {"kind": "shoot", "u": 1.0 - p["shoot_t"] / GameConfig.SHOOT_DURATION}
	if p["drink_t"] > 0.0:
		return {"kind": "drink", "u": 1.0 - p["drink_t"] / GameConfig.DRINK_DURATION}
	if p["invulnerable"] > 0.9:
		return {"kind": "hurt", "u": 0.0}
	if p["jump_t"] > 0.0:
		return {"kind": "jump", "u": 1.0 - p["jump_t"] / GameConfig.JUMP_DURATION}
	return {"kind": "idle", "u": 0.0}

func _update_rig(dt: float) -> void:
	if battle != _rig_for:
		_rig_for = battle
		_rig = {}
		_cape = 0.0
		_last_ang = battle.player["angle"]
	var pose := _player_pose()
	var tgt := PlayerShape.target(pose["kind"], pose["u"], now)
	var rate := 40.0 if pose["kind"] == "shoot" else 18.0  # o tiro precisa acompanhar o tempo da regra
	_rig = PlayerShape.smooth_rig(_rig, tgt, dt, rate)
	var vel: float = (battle.player["angle"] - _last_ang) / maxf(dt, 0.001)
	_last_ang = battle.player["angle"]
	var cape_t: float = clampf(vel * 3.0, -9.0, 9.0) + sin(now * 2.0) * 1.0
	_cape = lerpf(_cape, cape_t, 1.0 - exp(-dt * 6.0))

## Folha desenhada à mão (config/folhas.gd), procurada uma vez; null = desenho por código.
func _folha(rel: String, fmt: Dictionary) -> FolhaDesenhada:
	if not _desenhos.has(rel):
		_desenhos[rel] = FolhaDesenhada.carregar(rel, fmt)
	return _desenhos[rel]

## Folha do inimigo atual. Só uma fica na memória por vez (são imagens grandes).
func _folha_inimigo(eid: String) -> FolhaDesenhada:
	if eid != _folha_eid:
		_folha_eid = eid
		_folha_mob = FolhaDesenhada.carregar_inimigo(eid)
	return _folha_mob

## Desenha o arqueiro: folha desenhada em res://arte se existir; senão por código (padrão)
## ou pelo sprite antigo, conforme EnemyVisuals.PLAYER_SHAPE.
func _player_art(x: float, y: float, sc: float, tint: Color, sq: Vector2, rot: float, pose: Dictionary, frame: Dictionary) -> void:
	if EnemyVisuals.PLAYER_SHAPE == "sheet":
		_spr("player", frame["f"], x, y, sc, frame["flip"], false, tint, sq, rot)
		return
	var fd := _folha(Folhas.arquivo_arqueiro(), Folhas.ARQUEIRO)
	var kind: String = pose["kind"]
	if fd != null and fd.tem(kind):
		var u: float = pose.get("u", 0.0)
		if kind == "hurt":
			u = clampf((GameConfig.INVULN_AFTER_HIT - battle.player["invulnerable"]) / (GameConfig.INVULN_AFTER_HIT - 0.9), 0.0, 1.0)
		var ps: float = sc * 0.58 / float(Folhas.ARQUEIRO["escala"])
		var fx: float = -1.0 if float(pose.get("dir", 1.0)) < 0.0 else 1.0
		draw_set_transform_matrix(_xf * Transform2D(rot, Vector2(ps * sq.x * fx, ps * sq.y), 0.0, Vector2(x, y)))
		fd.desenhar(self, kind, fd.indice(kind, u, now), tint)
		draw_set_transform_matrix(_xf)
		return
	var k: float = sc * 0.58
	draw_set_transform_matrix(_xf * Transform2D(rot, Vector2(k * sq.x, k * sq.y), 0.0, Vector2(x, y)))
	var rig: Dictionary = _rig if not _rig.is_empty() else PlayerShape.target("idle", 0.0, now)
	PlayerShape.draw(self, rig, pose["kind"], pose.get("u", 0.0), now, tint.a, Color(tint.r, tint.g, tint.b),
		pose.get("dir", 1.0), _cape)
	draw_set_transform_matrix(_xf)

func _draw_pillar(q: Array, p: Dictionary, i: int) -> void:
	var fr := 1 + int(now * 8.0 + i) % 2 if p["fl"] else 0
	_spr("pillar", fr, q[0], q[1], q[2] * p["h"] / 70.0)

func _cast_amount() -> float:
	var cast := 0.0
	for h in battle.hazards:
		if h["age"] < h["telegraph"]:
			cast = maxf(cast, h["age"] / h["telegraph"])
	return cast

func _draw_boss() -> void:
	var q: Variant = cam.project(CX, CY, 0.0)
	if q == null:
		return
	var look := EnemyVisuals.for_enemy(str(battle.enemy_def.get("id", "")))
	var vs: float = look["scale"]
	var rec: bool = battle.enemy["mode"] == "recover"
	var cast: bool = battle.hazards.size() > 0
	var sheet: bool = look["shape"] == "sheet"
	var k: float = q[2] * vs * (1.5 if sheet else 0.9)  # unidades locais (altura ~200) -> tela
	var jx := juice.enemy_xform(battle, _cast_amount(), rec, game_state, end_t, k)
	var base: Vector2 = Vector2(q[0], q[1]) + jx["off"]
	var eid := str(battle.enemy_def.get("id", ""))
	var fd := _folha_inimigo(eid)
	if fd != null and _draw_mob_folha(fd, eid, look, base, q[2], jx):
		pass
	elif not jx["hide"]:
		if not sheet:
			_draw_mob_shape(look, base, q[2], jx)
		else:
			_poly(_arc(60 * vs, 0, TAU, 20), Color(0, 0, 0, 0.5))
			var f := (BF_FURY if battle.enemy["fury"] else 0) + _boss_frame(rec, cast)
			_spr("boss", f, base.x, base.y, q[2] * vs, false, boss_flash > 0.0, look["tint"], jx["sq"], jx["rot"])
	_draw_enemy_fx(Vector2(q[0], q[1]), k, rec)

## Efeitos em volta do inimigo: estrelinhas de cansaço, brasas da fúria, cinzas ao morrer.
func _draw_enemy_fx(c: Vector2, k: float, rec: bool) -> void:
	if rec and game_state == "play":
		for i in range(3):
			var a := now * 3.0 + i * TAU / 3.0
			var pos := c + Vector2(cos(a) * 34.0, -215.0 + sin(a) * 8.0) * k
			var tw := 0.6 + 0.4 * sin(now * 9.0 + i)
			UIStyle.diamond(self, pos, maxf(3.5, 5.0 * k) * tw, Color(1.0, 0.9, 0.55, 0.9))
			UIStyle.diamond(self, pos, maxf(1.5, 2.0 * k) * tw, Color(1, 1, 1, 0.9))
	for m in juice.embers:
		var u: float = m["a"] / 1.2
		draw_circle(c + Vector2(m["x"], m["y"]) * k, maxf(1.0, 3.0 * k * 2.0 * (1.0 - u)), Color(1.0, 0.45 + 0.3 * (1.0 - u), 0.15, 1.0 - u))
	for s2 in juice.ash:
		if s2["a"] < 0.0:
			continue
		var u2: float = s2["a"] / 1.4
		var col := Color(0.25, 0.22, 0.22, 1.0 - u2) if int(s2["v"].x) % 2 == 0 else Color(1.0, 0.7, 0.35, 1.0 - u2)
		draw_rect(Rect2(c + s2["p"] * k, Vector2.ONE * maxf(1.5, 5.0 * k * (1.0 - u2 * 0.5))), col)

## Tipo do ataque no nome das linhas da folha (o anel com brecha usa a mesma pose da onda).
func _tipo_ataque(h: Dictionary) -> String:
	var k := str(h.get("kind", ""))
	return "ring" if k == "gapring" else k

## -1 espelha a pose do giro para acompanhar o lado do ataque (dir > 0 passa para a esquerda da tela).
func _lado_giro(h: Dictionary, eid: String) -> float:
	return -1.0 if h.get("kind", "") == "sweep" and h["dir"] > 0 and eid in Folhas.GIRO_ESPELHA else 1.0

## Inimigo pela folha desenhada. Devolve false se não há o que desenhar (aí vale o código).
func _draw_mob_folha(fd: FolhaDesenhada, eid: String, look: Dictionary, base: Vector2, qs: float, jx: Dictionary) -> bool:
	var dead := game_state == "win" or game_state == "done"
	var sq: Vector2 = jx["sq"]
	var id := ""
	var u := 0.0
	var fx := 1.0
	if dead and fd.tem("dead"):
		id = "dead"
		u = clampf(end_t / 0.7, 0.0, 1.0)
		sq = Vector2.ONE  # a própria animação faz a queda
		if end_t > 1.6:
			return true
	elif jx["hide"]:
		return true
	else:
		# o ataque mais recente decide a pose: golpe se acabou de sair, preparo se ainda vem
		var live := INF
		var golpe := {}
		var cast := 0.0
		var preparo := {}
		for h in battle.hazards:
			if h["age"] >= h["telegraph"]:
				if h["age"] - h["telegraph"] < live:
					live = h["age"] - h["telegraph"]
					golpe = h
			elif h["age"] / h["telegraph"] > cast:
				cast = h["age"] / h["telegraph"]
				preparo = h
		var gd: float = Folhas.INIMIGO["golpe_dur"]
		if live < gd:
			var tg := _tipo_ataque(golpe)
			id = fd.primeira(["strike_" + tg, "strike", "cast", "idle"])
			u = live / gd if id.begins_with("strike") else 1.0
			fx = _lado_giro(golpe, eid)
		elif cast > 0.0:
			id = fd.primeira(["cast_" + _tipo_ataque(preparo), "cast", "idle"])
			u = cast
			fx = _lado_giro(preparo, eid)
		elif battle.enemy["mode"] == "recover":
			id = fd.primeira(["rec", "idle"])
		elif battle.enemy["fury"]:
			id = fd.primeira(["fury", "idle"])
		else:
			id = fd.primeira(["idle"])
		if boss_flash > 0.0 and fd.tem("hit") and id in ["idle", "fury"]:  # nunca esconde o preparo
			id = "hit"
	if id == "":
		return false
	var mod := Color(1.8, 1.8, 1.8) if boss_flash > 0.0 else Color.WHITE
	if id == "dead":
		mod.a = 1.0 - smoothstep(1.0, 1.6, end_t)
	var esc: float = Folhas.INIMIGO["escala_chefe"] if eid.ends_with("boss") else Folhas.INIMIGO["escala"]
	var k: float = qs * look["scale"] * 0.9 / esc
	_poly(_arc(60 * look["scale"], 0, TAU, 20), Color(0, 0, 0, 0.45))
	draw_set_transform_matrix(_xf * Transform2D(jx["rot"], Vector2(k * sq.x * fx, k * sq.y), 0.0, base))
	fd.desenhar(self, id, fd.indice(id, u, now), mod)
	draw_set_transform_matrix(_xf)
	return true

func _draw_mob_shape(look: Dictionary, base: Vector2, qs: float, jx: Dictionary) -> void:
	var strike := false
	for h in battle.hazards:
		if h["age"] >= h["telegraph"] and h["age"] - h["telegraph"] < 0.2:
			strike = true
	var rec: bool = battle.enemy["mode"] == "recover"
	var st := {"t": now, "cast": _cast_amount(), "strike": strike, "rec": rec, "fury": battle.enemy["fury"],
		"flash": boss_flash > 0.0, "stage": int(battle.enemy_def.get("stage", 1))}
	var k: float = qs * look["scale"] * 0.9
	var sq: Vector2 = jx["sq"]
	draw_set_transform_matrix(_xf * Transform2D(jx["rot"], Vector2(k * sq.x, k * sq.y), 0.0, base))
	MobShapes.draw(self, look["shape"], look["tint"], st)
	draw_set_transform_matrix(_xf)

func _draw_player() -> void:
	var p: Dictionary = battle.player
	var pp := _pos(p["angle"], GameConfig.ORBIT_RADIUS)
	var g: Variant = cam.project(pp.x, pp.y, 0.0)
	var g2: Variant = cam.project(pp.x, pp.y, p["z"] * 0.8)
	if g == null or g2 == null:
		return
	# poeira do pouso e da rolagem
	for d in juice.dust:
		var u: float = d["a"] / 0.45
		var dp := _pos(d["ang"], GameConfig.ORBIT_RADIUS)
		var r: float = (8.0 + u * (26.0 if d["big"] else 14.0))
		_line(_arc(r, 0, TAU, 16, dp.x, dp.y), Color(0.75, 0.68, 0.55, 0.45 * (1.0 - u)), 2.0)
	_poly(_arc(11, 0, TAU, 14, pp.x, pp.y), Color(0, 0, 0, 0.5 * (1.0 - p["z"] / 80.0)))
	# rastro da rolagem (cópias que somem)
	for tr in juice.trail:
		var tp := _pos(tr["ang"], GameConfig.ORBIT_RADIUS)
		var tq: Variant = cam.project(tp.x, tp.y, 0.0)
		if tq != null:
			var ua: float = 1.0 - tr["a"] / 0.22
			_player_art(tq[0], tq[1], tq[2], Color(0.75, 0.8, 1.0, 0.35 * ua), Vector2.ONE, 0.0, tr["pose"], tr)
	if p["invulnerable"] > 0.0 and p["invulnerable"] <= 0.9 and int(now * 20.0) % 2 == 1:
		return  # pisca depois de levar dano
	var pf := _player_frame()
	var jx := juice.player_xform(battle, g[2])
	var off: Vector2 = jx["off"]
	_player_art(g2[0] + off.x, g2[1] + off.y, g[2], jx["tint"], jx["sq"], jx["rot"], _player_pose(), pf)

func _arrow_point(a: Dictionary, u: float) -> Variant:
	var t := clampf(u, 0.0, 1.0)
	var start := _pos(a["angle"], GameConfig.ORBIT_RADIUS)
	return cam.project(start.x + (CX - start.x) * t, start.y + (CY - start.y) * t, 28.0 + (BOSS_Z - 28.0) * t)

func _draw_arrow(a: Dictionary) -> void:
	var h: Variant = _arrow_point(a, a["t"])
	var t: Variant = _arrow_point(a, a["t"] - 0.12)
	if h == null or t == null:
		return
	var dx: float = h[0] - t[0]
	var dy: float = h[1] - t[1]
	var ln := maxf(8.0, sqrt(dx * dx + dy * dy))
	draw_set_transform_matrix(_xf * Transform2D(atan2(dy, dx), Vector2.ONE, 0.0, Vector2(h[0], h[1])))
	draw_texture_rect(_sheets["arrow"].tex, Rect2(-ln, -maxf(2.0, 4.0 * h[2]), ln, maxf(4.0, 8.0 * h[2])), false)
	draw_set_transform_matrix(_xf)

func _draw_fx() -> void:
	for f in fx:
		var u: float = f["a"] / 0.4
		match f["k"]:
			"hit":
				var b: Variant = cam.project(CX, CY, BOSS_Z)
				if b != null:
					var big: bool = f["big"]
					draw_arc(Vector2(b[0], b[1]), (20.0 + u * (70.0 if big else 40.0)) * b[2], 0.0, TAU, 32,
						Color(1.0, 0.84, 0.47, 1.0 - u), 5.0 if big else 3.0)
			"flash":
				draw_rect(Rect2(-60, -60, W + 120, H + 120), Color(0.7, 0.08, 0.08, maxf(0.0, 0.4 * (1.0 - u * 2.5))))
			"heal":
				var pp := _pos(battle.player["angle"], GameConfig.ORBIT_RADIUS)
				_poly(_arc(10.0 + u * 50.0, 0, TAU, 18, pp.x, pp.y), Color(1.0, 0.82, 0.43, maxf(0.0, 0.55 * (1.0 - u))))

## Dano/cura na tela: branco = dano no inimigo, vermelho = dano no jogador, verde = cura.
## Só apresentação: o valor exibido é arredondado; o dano real continua sem arredondamento.
func _draw_numbers() -> void:
	for n in nums:
		var u: float = n["a"] / NUM_LIFE
		var anchor: Variant
		if n["kind"] == "enemy" or n["kind"] == "enemy_heal" or n["kind"] == "crit":
			anchor = cam.project(CX, CY, BOSS_Z + 60.0)
		else:
			var pp := _pos(battle.player["angle"], GameConfig.ORBIT_RADIUS)
			anchor = cam.project(pp.x, pp.y, 0.0)
			if anchor != null:
				anchor = [anchor[0] + 30.0, anchor[1] - 80.0]  # ao lado da cabeça do arqueiro
		if anchor == null:
			continue
		var col: Color = NUM_COLORS[n["kind"]]
		col.a = 1.0 if u < 0.6 else maxf(0.0, 1.0 - (u - 0.6) / 0.4)
		var size := (26 if n["kind"] == "crit" else 22) if n["big"] else 18
		var pop := 1.0 + maxf(0.0, 0.35 - u) * 1.2  # cresce um pouco ao surgir
		var txt := ("+" if n["kind"] == "heal" or n["kind"] == "enemy_heal" else "") + big_number(n["v"])
		if n["kind"] == "crit":
			txt += "!"
		var x: float = anchor[0] + n["dx"]
		var y: float = anchor[1] - u * 40.0
		var fs := int(size * pop)
		draw_string_outline(_font, Vector2(x - 100.0, y), txt, HORIZONTAL_ALIGNMENT_CENTER, 200.0, fs, 5, Color(0, 0, 0, col.a * 0.9))
		draw_string(_font, Vector2(x - 100.0, y), txt, HORIZONTAL_ALIGNMENT_CENTER, 200.0, fs, col)

## Número curto para caber na luta: 9999, "12,3 mil", "1,4 mi" (no NG+ os valores crescem muito).
static func big_number(v: float) -> String:
	var n := roundi(v)
	if n < 10000:
		return str(n)
	var mi := n >= 999950
	var t := "%.1f" % (n / (1000000.0 if mi else 1000.0))
	return t.trim_suffix(".0").replace(".", ",") + (" mi" if mi else " mil")

# ---------- HUD ----------
## Atualiza o que é só visual e depende do tempo (rastro das barras). Chamado por main.gd.
func tick(dt: float) -> void:
	if battle == null:
		return
	if battle != _ghost_for:
		_ghost_for = battle
		_ghost = {"e": [1.0, 1.0, 0.0], "p": [1.0, 1.0, 0.0]}
	_ghost_step(_ghost["e"], maxf(0.0, battle.enemy["hp"]) / battle.enemy["max_hp"], dt)
	_ghost_step(_ghost["p"], maxf(0.0, battle.player["hp"]) / battle.player["max_hp"], dt)
	juice.update(battle, dt, game_state, _player_frame, _player_pose)
	_update_rig(dt)

## g = [rastro, último valor, espera]. Ao levar dano o rastro espera 0,45 s e depois desce; cura sobe junto.
func _ghost_step(g: Array, v: float, dt: float) -> void:
	if v < g[1]:
		g[2] = 0.45
	g[1] = v
	if v >= g[0]:
		g[0] = v
		return
	g[2] -= dt
	if g[2] <= 0.0:
		g[0] = maxf(v, g[0] - dt * 0.6)

## Frascos do HUD: um por poção que cabe com as cartas (23/12/2026: antes eram sempre 2); as bebidas ficam vazios.
func flasks() -> Array:
	var out: Array = []
	for i in range(maxi(0, GameConfig.POTIONS_PER_BATTLE + int(battle.mods["potions_add"]))):
		out.append({"x": 210.0 + i * 19.0, "full": i < battle.player["potions"]})
	return out

func _draw_hud() -> void:
	var e: Dictionary = battle.enemy
	var p: Dictionary = battle.player
	# inimigo: nome e barra no topo
	var name_col := UIStyle.BLOOD_HI if e["fury"] else UIStyle.GOLD
	UIStyle.text(self, enemy_name, CX, 22, 13, name_col, 0, "head", 4)
	var nw := UIStyle.text_width(enemy_name, 13, "head") / 2.0
	UIStyle.diamond(self, Vector2(CX - nw - 10, 17), 2.5, UIStyle.BRONZE)
	UIStyle.diamond(self, Vector2(CX + nw + 10, 17), 2.5, UIStyle.BRONZE)
	var bh := 10.0 if is_boss else 8.0
	var ecol := UIStyle.BLOOD_HI if e["fury"] else UIStyle.BLOOD
	UIStyle.bar(self, Rect2(30, 29, 300, bh), maxf(0.0, e["hp"]) / e["max_hp"], ecol, _ghost["e"][0], Color("#e9cf8f"),
		UIStyle.BRONZE_HI if is_boss else UIStyle.BRONZE)
	if is_boss:
		for x in [27.0, 333.0]:
			UIStyle.diamond(self, Vector2(x, 29 + bh / 2.0), 4.5, UIStyle.BRONZE_HI)
	if e["fury"]:
		UIStyle.text(self, "FÚRIA", 330, 29 + bh + 13, 10, Color(UIStyle.BLOOD_HI, 0.7 + 0.3 * sin(now * 6.0)), 2, "head", 3)
	# jogador: vida, estamina, recarga do arco, poções
	var top := 56.0
	UIStyle.bar(self, Rect2(30, top, 170, 9), maxf(0.0, p["hp"]) / p["max_hp"], Color("#b8322a"), _ghost["p"][0], Color("#f2d08a"))
	UIStyle.bar(self, Rect2(30, top + 14, 130, 5), p["stamina"] / p["max_stamina"], UIStyle.MOSS, -1.0, Color.WHITE,
		Color(UIStyle.BRONZE, 0.8))
	var aps: float = battle.stats.get("aps", 0.0)
	if aps > 0.0:
		var ready := 1.0 - clampf(p["shoot_cd"] * aps, 0.0, 1.0)
		draw_rect(Rect2(30, top + 23, 60, 2), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(30, top + 23, 60.0 * ready, 2), UIStyle.GOLD if ready >= 1.0 else Color("#7d6f48"))
	for f in flasks():
		UIStyle.flask(self, f["x"], top - 4.0, f["full"])
	# campanha: discreto, no rodapé
	if campaign_line != "":
		UIStyle.text(self, campaign_line, CX, H - 12, 11, Color(UIStyle.ASH, 0.75), 0, "body", 3)

# ---------- menu inicial ----------
func _draw_title() -> void:
	UIStyle.vignette(self, W, H, 250.0, 300.0, 0.38)
	var t := now
	# emblema: anel de bronze com a flecha atravessada, sob a lua
	var ec := Vector2(CX, 92)
	draw_circle(ec, 30.0, Color(UIStyle.MOON, 0.05 + 0.02 * sin(t * 1.5)))
	draw_arc(ec, 24.0, 0.0, TAU, 48, UIStyle.BRONZE_HI, 2.0, true)
	draw_arc(ec, 19.0, 0.0, TAU, 48, Color(UIStyle.BRONZE, 0.6), 1.0, true)
	for i in range(8):
		var a := i * TAU / 8.0
		draw_line(ec + Vector2(cos(a), sin(a)) * 24.0, ec + Vector2(cos(a), sin(a)) * 28.0, UIStyle.BRONZE, 1.5)
	var tip := ec + Vector2(22, -22)
	var tail := ec + Vector2(-22, 22)
	draw_line(tail, tip, UIStyle.BONE, 2.0, true)
	draw_colored_polygon(PackedVector2Array([tip + Vector2(4, -4), tip + Vector2(-5, -1), tip + Vector2(1, 5)]), UIStyle.BONE)
	for k in [0.0, 5.0]:
		var f: Vector2 = tail + Vector2(k, -k)
		draw_line(f, f + Vector2(-5, -1), UIStyle.BLOOD_HI, 2.0)
		draw_line(f, f + Vector2(1, 5), UIStyle.BLOOD_HI, 2.0)
	# título
	# (o nome vem de application/config/name; encolhe se não couber)
	var game_name := str(ProjectSettings.get_setting("application/config/name")).to_upper()
	var fs := mini(60, int(60.0 * 316.0 / UIStyle.text_width(game_name, 60, "title")))
	UIStyle.text(self, game_name, CX + 2, 182, fs, Color(0, 0, 0, 0.6), 0, "title")
	UIStyle.text(self, game_name, CX, 180, fs, UIStyle.GOLD, 0, "title", 2, Color("#3a2a12"))
	UIStyle.diamond(self, Vector2(CX, 207), 4.0, UIStyle.BLOOD_HI)
	for d in [-1.0, 1.0]:
		var x0: float = CX + d * 14.0
		draw_line(Vector2(x0, 207), Vector2(x0 + d * 70.0, 207), UIStyle.BRONZE, 1.0)
		UIStyle.diamond(self, Vector2(x0 + d * 74.0, 207), 3.0, UIStyle.BRONZE)
	# progresso da campanha
	var r := Rect2(30, 250, 300, 160)
	UIStyle.panel(self, r, Color(UIStyle.STONE, 0.86))
	UIStyle.text(self, "CAMPANHA", CX, r.position.y + 22, 12, UIStyle.BRONZE_HI, 0, "head")
	UIStyle.divider(self, CX, r.position.y + 30, 80, Color(UIStyle.BRONZE, 0.8), false)
	var cleared: Array = title_info.get("cleared", [])
	var cur: int = title_info.get("current", 0)
	var roman := ["I", "II", "III"]
	for st in range(3):
		var y := r.position.y + 54 + st * 26
		UIStyle.text(self, roman[st], r.position.x + 30, y + 5, 14, UIStyle.BONE if cur >= st * 6 else Color(UIStyle.ASH, 0.5), 0, "head")
		for k in range(6):
			var idx := st * 6 + k
			var boss := k == 5
			var c: Vector2 = Vector2(r.position.x + 62 + k * 34 + (10 if boss else 0), y)
			var rad := 7.0 if boss else 5.0
			if idx in cleared:
				UIStyle.diamond(self, c, rad, UIStyle.GOLD)
			elif idx == cur:
				var pulse := 0.6 + 0.4 * sin(t * 4.0)
				UIStyle.diamond(self, c, rad + 3.0 * pulse, Color(UIStyle.BLOOD_HI, 0.35 * pulse))
				UIStyle.diamond(self, c, rad, UIStyle.BLOOD_HI)
			else:
				UIStyle.diamond(self, c, rad, Color(UIStyle.ASH, 0.45), false)
			if boss:
				UIStyle.diamond(self, c, rad + 4.0, Color(UIStyle.BRONZE, 0.7), false, 1.0)
			if k < 5:
				var gap := 44.0 if k == 4 else 34.0
				draw_line(c + Vector2(rad + 3, 0), c + Vector2(gap - (11.0 if k == 4 else rad) - 3, 0), Color(UIStyle.BRONZE, 0.35), 1.0)
	UIStyle.text(self, "Próximo: " + str(title_info.get("next", "")), CX, r.end.y - 30, 14, UIStyle.BONE, 0, "bold")
	UIStyle.text(self, str(title_info.get("level_line", "")), CX, r.end.y - 12, 12, UIStyle.ASH)

# ---------- telas de resultado ----------
func _draw_result(title: String, col: Color, tint: Color, hint: String) -> void:
	var a := minf(1.0, end_t / 1.0)
	draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, a * 0.55))
	var n := result_lines.size()
	var has_seal := result_grade != ""
	var h := 96.0 + n * 22.0 + (64.0 if has_seal else 0.0)
	var y0 := 290.0 - 60.0
	UIStyle.banner(self, y0, h, W, a, tint)
	draw_line(Vector2(40, y0), Vector2(W - 40, y0), Color(UIStyle.BRONZE, 0.5 * a), 1.0)
	draw_line(Vector2(40, y0 + h), Vector2(W - 40, y0 + h), Color(UIStyle.BRONZE, 0.5 * a), 1.0)
	var grow := 1.0 + maxf(0.0, 0.25 - end_t) * 0.8
	# títulos longos ("CAMPANHA CONCLUÍDA") encolhem para caber na tela
	var fit := minf(1.0, (W - 40.0) / UIStyle.font("title").get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x)
	UIStyle.text(self, title, CX, y0 + 48, int(30 * fit * grow), Color(col, a), 0, "title", 5)
	UIStyle.divider(self, CX, y0 + 62, 110, Color(UIStyle.BRONZE_HI, a))
	var y := y0 + 90.0
	if has_seal:
		var sa := clampf((end_t - 0.4) / 0.4, 0.0, 1.0)
		UIStyle.grade_seal(self, Vector2(CX, y + 14), 26.0 + (1.0 - sa) * 10.0, result_grade, sa)
		y += 64.0
	for i in range(n):
		var line: String = result_lines[i]
		var c := UIStyle.GOLD if line.begins_with("SUBIU") or line.begins_with("Pontos") else UIStyle.BONE
		UIStyle.text(self, line, CX, y + i * 22.0, 15, Color(c, a), 0, "bold" if c == UIStyle.GOLD else "body", 3)
	if end_t > 1.2 and hint != "":
		UIStyle.text(self, hint, CX, 530, 15, Color(UIStyle.BONE, 0.55 + 0.4 * sin(now * 3.0)), 0, "body", 3)

func _draw_overlays() -> void:
	if msg_t > 0.0 and game_state == "play":
		var ma := minf(1.0, msg_t * 2.0)
		var col := UIStyle.BLOOD_HI if msg == "FÚRIA" else UIStyle.GOLD
		UIStyle.text(self, msg, CX, 150, 26, Color(col, ma), 0, "title", 5)
	if countdown > 0.0 and game_state == "play":
		var beat := countdown - floorf(countdown)  # cada número entra grande e assenta
		UIStyle.text(self, str(ceili(countdown)), CX, 350, int(96 + 24 * maxf(0.0, beat - 0.75) * 4.0), UIStyle.GOLD, 0, "title", 8)
	match game_state:
		"title":
			_draw_title()
		"dead":
			_draw_result("VOCÊ MORREU", UIStyle.BLOOD_HI, Color("#1a0505"), "Toque para recomeçar o estágio")
		"win":
			_draw_result("INIMIGO ABATIDO", UIStyle.GOLD, UIStyle.INK, "Toque para a próxima batalha")
		"done":
			_draw_result("CAMPANHA CONCLUÍDA", UIStyle.GOLD, UIStyle.INK, "Toque para começar o NG+")

# ---------- quadro ----------
func _draw() -> void:
	if battle == null:
		return
	cam.update_basis()
	var off := Vector2.ZERO
	if shake > 0.0:
		off = Vector2(randf() - 0.5, randf() - 0.5) * 8.0
	var pivot := Vector2(180, 330)
	var rot := cam.lag * 0.08
	_xf = Transform2D(rot, pivot - Transform2D(rot, Vector2.ZERO) * pivot + off)
	draw_set_transform_matrix(_xf)

	_draw_sky()
	_draw_floor()
	_ground_hazards()

	var bl: Array = []
	for i in range(_pillars.size()):
		var p: Dictionary = _pillars[i]
		if Battle.angle_distance(p["a"], cam.ca) < 1.25:
			continue
		var pp := _pos(p["a"], GameConfig.ARENA_RADIUS + 16.0)
		var q: Variant = cam.project(pp.x, pp.y, 0.0)
		if q != null:
			bl.append({"d": q[3], "t": "pillar", "q": q, "p": p, "i": i})
	var bq: Variant = cam.project(CX, CY, 0.0)
	if bq != null:
		bl.append({"d": bq[3], "t": "boss"})
	var wp := _pos(battle.player["angle"], GameConfig.ORBIT_RADIUS)
	var pq: Variant = cam.project(wp.x, wp.y, 0.0)
	if pq != null:
		bl.append({"d": pq[3], "t": "player"})
	for a in battle.arrows:
		if a["t"] < 1.0:
			var aq: Variant = _arrow_point(a, a["t"])
			if aq != null:
				bl.append({"d": aq[3], "t": "arrow", "a": a})
	for h in battle.hazards:
		if h["kind"] == "orb" and h["age"] < h["telegraph"]:
			var tp := _pos(h["angle"], GameConfig.ORBIT_RADIUS)
			var u: float = h["age"] / h["telegraph"]
			var k := pow(u, 1.4)
			var o: Variant = cam.project(CX + (tp.x - CX) * k, CY + (tp.y - CY) * k, 70.0 * (1.0 - u * u) + 8.0)
			if o != null:
				bl.append({"d": o[3], "t": "orb", "o": o})
	bl.sort_custom(func(x, y): return x["d"] > y["d"])
	for e in bl:
		match e["t"]:
			"pillar": _draw_pillar(e["q"], e["p"], e["i"])
			"boss": _draw_boss()
			"player":
				if game_state != "title":  # no menu inicial a arena gira sem o arqueiro
					_draw_player()
			"arrow": _draw_arrow(e["a"])
			"orb": _spr("orb", int(now * 10.0) % 4, e["o"][0], e["o"][1], e["o"][2])
	_standing_hazards()
	_draw_fx()
	_draw_numbers()

	draw_set_transform_matrix(Transform2D.IDENTITY)
	if game_state != "title":
		_draw_hud()
	_draw_overlays()
