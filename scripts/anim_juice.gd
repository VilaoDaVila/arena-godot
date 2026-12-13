class_name AnimJuice
extends RefCounted
## Animação "de acabamento" (só apresentação): achatar/esticar, recuo ao levar golpe,
## entrada e morte do inimigo, rastro da rolagem, poeira do pouso, brasas da fúria.
## Lê o estado de Battle e nunca altera regras. Não muda o desenho dos personagens:
## só move, escala e gira o que já existe (sprites do jogador e formas dos mobs).

var t := 0.0          # tempo desde o começo da luta
var e_hit := 9.0      # tempo desde o último acerto no inimigo
var e_hit_big := false
var e_strike := 9.0   # tempo desde que um ataque do inimigo disparou
var p_hit := 9.0      # tempo desde que o jogador levou dano
var p_land := 9.0     # tempo desde o pouso do pulo
var p_shot := 9.0     # tempo desde o início do disparo
var trail: Array = [] # rolagem: {"ang", "f", "flip", "a"}
var dust: Array = []  # poeira: {"ang", "a", "big"}
var ash: Array = []   # morte do inimigo: {"p": Vector2 local, "v": Vector2, "a"}
var embers: Array = [] # fúria: {"x", "y", "v", "a"} em coordenadas locais do inimigo
var _for: Battle
var _ehp := 0.0
var _php := 0.0
var _live := 0
var _jump := false
var _shoot := 0.0
var _trail_cd := 0.0
var _ember_cd := 0.0
var _dead_fx := false

func update(b: Battle, dt: float, state: String, player_frame: Callable, player_pose: Callable) -> void:
	if b != _for:
		_for = b
		t = 0.0
		e_hit = 9.0; e_strike = 9.0; p_hit = 9.0; p_land = 9.0; p_shot = 9.0
		trail.clear(); dust.clear(); ash.clear(); embers.clear()
		_ehp = b.enemy["hp"]; _php = b.player["hp"]; _live = 0; _jump = false; _shoot = 0.0
		_dead_fx = false
	t += dt
	e_hit += dt; e_strike += dt; p_hit += dt; p_land += dt; p_shot += dt
	var p: Dictionary = b.player
	var e: Dictionary = b.enemy
	if e["hp"] < _ehp - 0.001:
		e_hit = 0.0
		e_hit_big = e["mode"] == "recover"
	_ehp = e["hp"]
	if p["hp"] < _php - 0.001:
		p_hit = 0.0
	_php = p["hp"]
	var live := 0
	for h in b.hazards:
		if h["age"] >= h["telegraph"]:
			live += 1
	if live > _live:
		e_strike = 0.0
	_live = live
	var jumping: bool = p["jump_t"] > 0.0
	if _jump and not jumping:
		p_land = 0.0
		dust.append({"ang": p["angle"], "a": 0.0, "big": true})
	_jump = jumping
	if p["shoot_t"] > _shoot + 0.001:
		p_shot = 0.0
	_shoot = p["shoot_t"]
	# rastro da rolagem
	_trail_cd -= dt
	if p["rolling"] and _trail_cd <= 0.0:
		_trail_cd = 0.045
		var pf: Dictionary = player_frame.call()
		trail.append({"ang": p["angle"], "f": pf["f"], "flip": pf["flip"], "a": 0.0, "pose": player_pose.call()})
		if trail.size() % 2 == 0:
			dust.append({"ang": p["angle"], "a": 0.0, "big": false})
	for x in trail:
		x["a"] += dt
	trail = trail.filter(func(x): return x["a"] < 0.22)
	for d in dust:
		d["a"] += dt
	dust = dust.filter(func(d): return d["a"] < 0.45)
	# brasas da fúria
	_ember_cd -= dt
	if e["fury"] and state == "play" and _ember_cd <= 0.0:
		_ember_cd = 0.07
		embers.append({"x": randf_range(-70.0, 70.0), "y": randf_range(-30.0, -10.0), "v": randf_range(60.0, 120.0), "a": 0.0})
	for m in embers:
		m["a"] += dt
		m["y"] -= m["v"] * dt
		m["x"] += sin(m["a"] * 6.0 + m["v"]) * 20.0 * dt
	embers = embers.filter(func(m): return m["a"] < 1.2)
	# cinzas quando o inimigo cai
	if (state == "win" or state == "done") and not _dead_fx:
		_dead_fx = true
		for i in range(26):
			ash.append({"p": Vector2(randf_range(-60.0, 60.0), randf_range(-170.0, -10.0)),
				"v": Vector2(randf_range(-30.0, 30.0), randf_range(-90.0, -30.0)), "a": randf_range(-0.2, 0.0)})
	for s in ash:
		s["a"] += dt
		if s["a"] > 0.0:
			s["p"] += s["v"] * dt
	ash = ash.filter(func(s): return s["a"] < 1.4)

## Mola amortecida: 1 no início, oscila e some.
static func spring(x: float, freq: float = 22.0, damp: float = 9.0) -> float:
	return exp(-x * damp) * cos(x * freq)

static func ease_out_back(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	var c := 1.70158
	return 1.0 + (c + 1.0) * pow(u - 1.0, 3.0) + c * pow(u - 1.0, 2.0)

## Transformação do inimigo: {"sq": Vector2 escala, "rot": giro, "off": deslocamento em tela (já multiplicado
## pela escala de projeção k), "hide": bool}.
func enemy_xform(b: Battle, cast: float, rec: bool, state: String, end_t: float, k: float) -> Dictionary:
	var sx := 1.0
	var sy := 1.0
	var rot := 0.0
	var off := Vector2.ZERO
	# respirar
	var br := sin(t * 2.4) * 0.025
	sy *= 1.0 + br
	sx *= 1.0 - br * 0.6
	# preparo: abaixa e se inclina para trás
	if cast > 0.0:
		var c := smoothstep(0.0, 1.0, cast)
		sy *= 1.0 - 0.09 * c
		sx *= 1.0 + 0.07 * c
		rot -= 0.05 * c
	# golpe: estica para frente e volta com mola
	if e_strike < 0.6:
		var s := spring(e_strike, 20.0, 7.0)
		sy *= 1.0 + 0.13 * s
		sx *= 1.0 - 0.08 * s
		off.y += -8.0 * maxf(0.0, s) * k
	# cansado: balança devagar e murcha
	if rec and b.enemy["mode"] == "recover":
		rot += sin(t * 1.7) * 0.07
		sy *= 0.94
		sx *= 1.03
	# levou flechada: recua e treme
	if e_hit < 0.35:
		var h := exp(-e_hit * 12.0)
		var big := 1.8 if e_hit_big else 1.0
		sx *= 1.0 + 0.08 * h * big
		sy *= 1.0 - 0.06 * h * big
		off.x += sin(e_hit * 70.0) * 5.0 * h * big * k
		off.y += -4.0 * h * k
	# entrada: sobe do chão com um pequeno exagero
	if t < 0.6:
		var u := ease_out_back(t / 0.6)
		sy *= maxf(0.0, u)
		sx *= maxf(0.0, 0.6 + 0.4 * u)
	# morte: derrete no chão
	var hide := false
	if state == "win" or state == "done":
		var d := clampf(end_t / 0.7, 0.0, 1.0)
		var e2 := d * d
		sy *= 1.0 - e2
		sx *= 1.0 + 0.5 * e2
		off.x += sin(end_t * 50.0) * 3.0 * (1.0 - d) * k
		hide = d >= 1.0
	return {"sq": Vector2(sx, sy), "rot": rot, "off": off, "hide": hide}

## Transformação do jogador: {"sq", "rot", "off" (em tela), "tint"}.
func player_xform(b: Battle, k: float) -> Dictionary:
	var p: Dictionary = b.player
	var sx := 1.0
	var sy := 1.0
	var rot := 0.0
	var off := Vector2.ZERO
	var tint := Color.WHITE
	var idle: bool = not p["rolling"] and p["jump_t"] <= 0.0 and p["shoot_t"] <= 0.0 and p["drink_t"] <= 0.0
	if idle and b.state == "play":
		var br := sin(t * 3.2) * 0.02
		sy *= 1.0 + br
		sx *= 1.0 - br
	if p["jump_t"] > 0.0:
		var u: float = 1.0 - p["jump_t"] / GameConfig.JUMP_DURATION
		if u < 0.15:  # impulso: estica
			sy *= 1.0 + 0.14 * (1.0 - u / 0.15)
			sx *= 1.0 - 0.08 * (1.0 - u / 0.15)
		elif u > 0.8:  # descida: estica de leve antes de tocar o chão
			sy *= 1.0 + 0.06
			sx *= 1.0 - 0.04
	if p_land < 0.25:  # pouso: achata e volta com mola
		var s := spring(p_land, 26.0, 12.0)
		sy *= 1.0 - 0.16 * s
		sx *= 1.0 + 0.12 * s
	if p["rolling"]:
		var r: float = p["roll_t"] / GameConfig.ROLL_DURATION
		var arc := sin(r * PI)
		sy *= 1.0 - 0.12 * arc
		sx *= 1.0 + 0.06 * arc
		off.y -= 6.0 * arc * k
	if p_shot < 0.4:  # disparo: recua no momento da soltura
		var rel := p_shot - GameConfig.SHOOT_RELEASE_AT
		if rel >= 0.0:
			var s2 := spring(rel, 24.0, 12.0)
			off.y += 3.0 * maxf(0.0, s2) * k
			sy *= 1.0 - 0.05 * maxf(0.0, s2)
		else:  # puxando a corda: se encolhe um pouco
			sy *= 1.0 - 0.04 * (p_shot / GameConfig.SHOOT_RELEASE_AT)
	if p_hit < 0.3:  # dano: tranco e vermelho
		var h := exp(-p_hit * 10.0)
		off.x += sin(p_hit * 80.0) * 4.0 * h * k
		off.y += 5.0 * h * k
		rot += 0.12 * h
		tint = Color(1.0, 1.0 - 0.7 * h, 1.0 - 0.7 * h)
	if p["drink_t"] > 0.0:  # bebendo: brilho dourado
		var g := 0.5 + 0.5 * sin(t * 10.0)
		tint = Color(1.0 + 0.25 * g, 1.0 + 0.18 * g, 1.0)
	return {"sq": Vector2(sx, sy), "rot": rot, "off": off, "tint": tint}
