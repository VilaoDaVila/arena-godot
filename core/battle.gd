class_name Battle
extends RefCounted
## Núcleo de combate: lógica pura, sem nós, sem sprites. Porta de core/combat.js.
## A cena chama roll/jump/shoot/drink, avança com update(dt) e desenha lendo
## player, enemy, hazards, arrows e os eventos devolvidos por update().
##
## Eventos: {"type": "shot"|"enemyHit"|"playerHit"|"perfect"|"heal"|"fury"|"win"|"dead"|"telegraph"|"combo", ...}

var state := "play"  # "play" | "win" | "dead"
var time := 0.0
var events: Array = []
var player := {}
var enemy := {}
var enemy_def := {}
var stats := {}
var hazards: Array = []
var arrows: Array = []
var buffer := {}  # {"cmd": String, "dir": int, "t": float} ou vazio
var rng: SeededRng
var mods := {}  # modificadores das cartas (Cartas.combine_mods)
var can_revive := false  # a Brasa que Não Apaga ainda pode salvar neste estágio
var revived := false

## card_mods: Cartas.combine_mods(...) (vazio = sem cartas). revive_ok: Campaign.can_revive().
## start_hp: vida com que entra (a vida passa de um estágio pro outro); < 0 = cheia.
## start_potions: poções prontas no frasco; < 0 = frasco cheio. (Campaign.battle_setup())
func _init(enemy_definition: Dictionary, player_stats: Dictionary, rng_source: SeededRng = null,
		card_mods: Dictionary = {}, revive_ok: bool = false, start_hp: float = -1.0, start_potions: int = -1) -> void:
	enemy_def = enemy_definition
	stats = player_stats
	rng = rng_source if rng_source != null else SeededRng.new(randi())
	mods = Cartas.neutral_mods()
	mods.merge(card_mods, true)
	can_revive = revive_ok and mods["revive"] > 0.0
	player = {
		"angle": GameConfig.START_ANGLE, "z": 0.0,
		"hp": float(stats["hp"]) if start_hp < 0.0 else maxf(1.0, minf(float(stats["hp"]), start_hp)), "max_hp": float(stats["hp"]),
		"stamina": float(stats["stamina"]), "max_stamina": float(stats["stamina"]),
		"potions": maxi(0, GameConfig.POTIONS_PER_BATTLE + int(mods["potions_add"])) if start_potions < 0 else start_potions,
		"shield": int(mods["shield"]),  # golpes que o Escudo de Cinzas ainda anula nesta luta
		"shots_fired": 0, "counter": false,  # Flecha Dupla / Contra-ataque
		"invulnerable": 0.0, "perfect_guard": 0.0, "regen_delay": 0.0,
		"rolling": false, "roll_dir": 1, "roll_t": 0.0, "roll_from": 0.0, "roll_to": 0.0,
		"jump_t": 0.0, "shoot_t": 0.0, "shot_released": false, "drink_t": 0.0,
		"shoot_cd": 0.0,  # tempo até poder atirar de novo (1 / ataques por segundo)
		"hits_taken": 0, "potions_used": 0, "perfects": 0,  # para a nota da vitória
	}
	var ehp: float = float(enemy_def["hp"]) * mods["enemy_hp_mult"]
	enemy = {
		"hp": ehp, "max_hp": ehp,
		"mode": "idle", "timer": GameConfig.START_DELAY,
		"steps": [], "combo_t": 0.0, "last_combo": -1, "fury": false,
		"stun_cd": 0.0, "stun_hits": [],  # recarga do atordoamento e dano recente [[idade, dano], ...]
	}

## Estado da luta para o save. 23/12/2026: entra a luta inteira (golpes em curso, flechas, rolagem, pulo e recargas),
## para sair e voltar não atrasar o inimigo nem recarregar o arco. Só o gole é interrompido: a poção volta.
## Cópia profunda: a luta que segue não muda o que foi salvo.
func snapshot() -> Dictionary:
	var gulp := 1 if player["drink_t"] > 0.0 else 0  # gole interrompido pela saída: a poção volta
	var foe := {}
	for k in ["mode", "timer", "steps", "combo_t", "last_combo", "signature", "fury", "stun_cd", "stun_hits"]:
		if enemy.has(k):  # signature só existe depois do primeiro padrão
			foe[k] = enemy[k]
	var body := {}
	for k in ["angle", "z", "shoot_cd", "shoot_t", "shot_released", "shots_fired", "counter", "invulnerable", "perfect_guard",
			"regen_delay", "rolling", "roll_dir", "roll_t", "roll_from", "roll_to", "jump_t"]:
		body[k] = player[k]
	return {"enemy_hp": enemy["hp"], "hp": player["hp"], "stamina": player["stamina"],
		"potions": player["potions"] + gulp, "potions_used": player["potions_used"] - gulp,
		"hits_taken": player["hits_taken"], "perfects": player["perfects"], "shield": player["shield"], "revived": revived,
		"enemy": foe, "player": body, "hazards": hazards, "arrows": arrows}.duplicate(true)

## Continua uma luta salva por snapshot() (números de um JSON chegam como float).
## Campo ausente (save antigo) ou malformado: fica o valor de uma luta nova.
func restore(s: Dictionary) -> void:
	enemy["hp"] = _saved_num(s, "enemy_hp", enemy["max_hp"], 1.0, enemy["max_hp"])
	player["hp"] = _saved_num(s, "hp", player["hp"], 1.0, player["max_hp"])
	player["stamina"] = _saved_num(s, "stamina", player["stamina"], 0.0, player["max_stamina"])
	for k in ["potions", "potions_used", "hits_taken", "perfects", "shield"]:
		player[k] = int(_saved_num(s, k, player[k], 0.0))
	revived = _saved_bool(s, "revived")
	_restore_enemy(_saved_dict(s, "enemy"))
	_restore_player(_saved_dict(s, "player"))
	hazards = _saved_attacks(s.get("hazards"), HAZARD_NEEDS, {"age": 0.0, "telegraph": 0.0, "done": false, "angle": 0.0, "width": 0.0,
		"radius": 0.0, "start": 0.0, "dir": 1, "sig": false})
	arrows = []
	for a in _saved_list(s.get("arrows")):
		if a is Dictionary and _is_num(a.get("t")) and _is_num(a.get("angle")):
			var arrow := {"t": float(a["t"]), "angle": float(a["angle"]), "done": _saved_bool(a, "done"), "mult": _saved_num(a, "mult", 1.0, 0.0)}
			if _saved_bool(a, "extra"):
				arrow["extra"] = true
			arrows.append(arrow)

func _restore_enemy(e: Dictionary) -> void:
	# a fúria não passa quando o inimigo se cura acima de 50%
	enemy["fury"] = _saved_bool(e, "fury") or enemy["hp"] <= enemy["max_hp"] * GameConfig.FURY_BELOW_HP_PERCENT / 100.0
	if not (e.get("mode") is String and e["mode"] in ["idle", "combo", "recover"]):
		return
	enemy["mode"] = e["mode"]
	enemy["timer"] = _saved_num(e, "timer", enemy["timer"])
	enemy["combo_t"] = _saved_num(e, "combo_t", 0.0, 0.0)
	enemy["last_combo"] = int(_saved_num(e, "last_combo", -1.0, -1.0))
	enemy["steps"] = _saved_attacks(e.get("steps"), STEP_NEEDS)
	enemy["stun_cd"] = _saved_num(e, "stun_cd", 0.0, 0.0, GameConfig.STUN_COOLDOWN)
	enemy["stun_hits"] = []
	for x in _saved_list(e.get("stun_hits")):
		if x is Array and x.size() == 2 and _is_num(x[0]) and _is_num(x[1]):
			enemy["stun_hits"].append([float(x[0]), float(x[1])])
	if e.has("signature"):
		enemy["signature"] = _saved_bool(e, "signature")

func _restore_player(p: Dictionary) -> void:
	for k in ["angle", "regen_delay", "roll_from", "roll_to"]:
		player[k] = _saved_num(p, k, player[k])
	var aps: float = stats.get("aps", 0.0)
	player["shoot_cd"] = _saved_num(p, "shoot_cd", 0.0, 0.0, 1.0 / aps if aps > 0.0 else 0.0)
	player["shoot_t"] = _saved_num(p, "shoot_t", 0.0, 0.0, GameConfig.SHOOT_DURATION)
	player["shots_fired"] = int(_saved_num(p, "shots_fired", 0.0, 0.0))
	player["invulnerable"] = _saved_num(p, "invulnerable", 0.0, 0.0, GameConfig.INVULN_AFTER_HIT)
	player["perfect_guard"] = _saved_num(p, "perfect_guard", 0.0, 0.0, GameConfig.PERFECT_GUARD)
	player["jump_t"] = _saved_num(p, "jump_t", 0.0, 0.0, GameConfig.JUMP_DURATION)
	player["z"] = _saved_num(p, "z", 0.0, 0.0, GameConfig.JUMP_HEIGHT) if player["jump_t"] > 0.0 else 0.0
	player["roll_t"] = _saved_num(p, "roll_t", 0.0, 0.0, GameConfig.ROLL_DURATION)
	player["roll_dir"] = -1 if _saved_num(p, "roll_dir", 1.0) < 0.0 else 1
	for k in ["shot_released", "counter", "rolling"]:
		player[k] = _saved_bool(p, k)

# ---------- leitura do save ----------
## Números que cada golpe salvo precisa ter; sem eles o golpe é descartado.
const HAZARD_NEEDS := {"beam": ["age", "telegraph", "angle", "width"], "orb": ["age", "telegraph", "angle"], "ring": ["age", "telegraph"],
	"gapring": ["age", "telegraph", "gap", "gap_width"], "sweep": ["age", "telegraph", "start", "dir"]}
const STEP_NEEDS := {"beam": ["at", "width"], "orb": ["at"], "ring": ["at"], "gapring": ["at", "gap", "gap_width"], "sweep": ["at", "dir"]}

static func _is_num(v: Variant) -> bool:
	return (v is float or v is int) and is_finite(float(v))

static func _saved_num(d: Dictionary, key: String, fallback: float, lo: float = -INF, hi: float = INF) -> float:
	return clampf(float(d[key]), lo, hi) if _is_num(d.get(key)) else fallback

static func _saved_bool(d: Dictionary, key: String) -> bool:
	var v: Variant = d.get(key)
	return v is bool and v

static func _saved_dict(d: Dictionary, key: String) -> Dictionary:
	var v: Variant = d.get(key)
	return v if v is Dictionary else {}

static func _saved_list(v: Variant) -> Array:
	return v if v is Array else []

## Golpes em curso (hazards) ou ainda por sair (steps), em cópias novas.
static func _saved_attacks(list: Variant, needs: Dictionary, base: Dictionary = {}) -> Array:
	var out: Array = []
	for raw in _saved_list(list):
		if not (raw is Dictionary and raw.get("kind") is String and needs.has(raw["kind"])):
			continue
		var a := base.duplicate()
		for k in raw:
			if k == "kind" or (raw[k] is bool and k in ["track", "done", "sig", "shook"]):
				a[k] = raw[k]
			elif _is_num(raw[k]):
				a[k] = float(raw[k])
		var need: Array = needs[raw["kind"]].duplicate()
		if raw["kind"] in ["beam", "orb"] and not _saved_bool(raw, "track"):
			need.append("angle")
		if not need.all(func(k): return _is_num(raw.get(k))):
			continue
		for k in ["width", "gap_width"]:
			if a.has(k):
				a[k] = clampf(a[k], 0.0, PI)
		if a.has("dir"):
			a["dir"] = -1 if a["dir"] < 0 else 1
		if base.has("telegraph"):
			a["telegraph"] = maxf(0.001, a["telegraph"])  # o desenho divide por ele
		out.append(a)
	return out

static func angle_distance(a: float, b: float) -> float:
	var d := fmod(a - b, TAU)
	if d > PI:
		d -= TAU
	if d < -PI:
		d += TAU
	return absf(d)

# ---------- comandos ----------
func busy() -> bool:
	return state != "play" or player["rolling"] or player["jump_t"] > 0.0 or player["shoot_t"] > 0.0 \
		or player["drink_t"] > 0.0 or player["stamina"] <= 0.0

func _spend(amount: float, delay: float) -> void:
	player["stamina"] = maxf(0.0, player["stamina"] - amount)
	player["regen_delay"] = delay

func _ready_for(cmd: String) -> bool:
	return cmd != "shoot" or player["shoot_cd"] <= 0.0

func _act(cmd: String, dir: int = 0) -> bool:
	if state != "play":
		return false
	if not busy() and _ready_for(cmd):
		_run_command(cmd, dir)
		return true
	buffer = {"cmd": cmd, "dir": dir, "t": GameConfig.INPUT_BUFFER}  # guarda 1 comando por 0,3 s
	return false

func _run_command(cmd: String, dir: int) -> void:
	match cmd:
		"roll":
			player["rolling"] = true
			player["roll_dir"] = dir
			player["roll_t"] = 0.0
			player["roll_from"] = player["angle"]
			player["roll_to"] = player["angle"] + dir * GameConfig.ROLL_DISTANCE
			_spend(GameConfig.ROLL_COST, GameConfig.ROLL_REGEN_DELAY)
		"jump":
			player["jump_t"] = GameConfig.JUMP_DURATION
			_spend(GameConfig.JUMP_COST, GameConfig.JUMP_REGEN_DELAY)
		"shoot":
			player["shoot_t"] = GameConfig.SHOOT_DURATION
			player["shot_released"] = false
			var aps: float = stats.get("aps", 0.0)
			player["shoot_cd"] = 1.0 / aps if aps > 0.0 else 0.0
			_spend(maxf(0.0, GameConfig.SHOOT_COST + mods["shoot_cost_add"]), GameConfig.SHOOT_REGEN_DELAY)
		"drink":
			# checado na hora de executar, inclusive vindo do buffer (como no protótipo)
			if player["potions"] > 0 and player["hp"] < player["max_hp"]:
				player["potions"] -= 1
				player["potions_used"] += 1
				player["drink_t"] = GameConfig.DRINK_DURATION
				player["regen_delay"] = GameConfig.DRINK_REGEN_DELAY

func roll(dir: int) -> bool:
	return _act("roll", dir)

func jump() -> bool:
	return _act("jump")

func shoot() -> bool:
	return _act("shoot")

func drink() -> bool:
	var before: int = player["potions"]
	_act("drink")
	return player["potions"] < before

# ---------- atualização ----------
func update(dt: float) -> Array:
	events = []
	if state != "play":
		return events
	time += dt
	var p := player
	p["invulnerable"] = maxf(0.0, p["invulnerable"] - dt)
	p["perfect_guard"] = maxf(0.0, p["perfect_guard"] - dt)
	p["shoot_cd"] = maxf(0.0, p["shoot_cd"] - dt)
	p["regen_delay"] -= dt
	if p["regen_delay"] <= 0.0:
		p["stamina"] = minf(p["max_stamina"], p["stamina"] + GameConfig.STAMINA_REGEN * p["max_stamina"] / GameConfig.BASE_STAMINA * mods["stamina_regen_mult"] * dt)

	if p["rolling"]:
		p["roll_t"] += dt
		var u := minf(1.0, p["roll_t"] / GameConfig.ROLL_DURATION)
		p["angle"] = p["roll_from"] + (p["roll_to"] - p["roll_from"]) * (1.0 - pow(1.0 - u, 2.0))
		if p["roll_t"] >= GameConfig.ROLL_DURATION:
			p["rolling"] = false
			p["roll_t"] = 0.0
	if p["jump_t"] > 0.0:
		p["jump_t"] -= dt
		var u2: float = 1.0 - p["jump_t"] / GameConfig.JUMP_DURATION
		p["z"] = 0.0 if p["jump_t"] <= 0.0 else sin(maxf(0.0, u2) * PI) * GameConfig.JUMP_HEIGHT
		if p["jump_t"] <= 0.0:
			p["jump_t"] = 0.0
	if p["shoot_t"] > 0.0:
		p["shoot_t"] -= dt
		if not p["shot_released"] and p["shoot_t"] <= GameConfig.SHOOT_DURATION - GameConfig.SHOOT_RELEASE_AT:
			p["shot_released"] = true
			p["shots_fired"] += 1
			var mult: float = 1.0 + mods["counter_bonus"] / 100.0 if p["counter"] else 1.0
			p["counter"] = false
			arrows.append({"t": 0.0, "angle": p["angle"], "done": false, "mult": mult})
			events.append({"type": "shot"})
			var every: int = int(mods["double_shot"])
			if every > 0 and p["shots_fired"] % every == 0:
				arrows.append({"t": -0.15, "angle": p["angle"], "done": false, "mult": CartasConfig.DOUBLE_SHOT_DAMAGE / 100.0, "extra": true})
				events.append({"type": "shot", "extra": true})
		if p["shoot_t"] < 0.0:
			p["shoot_t"] = 0.0
	if p["drink_t"] > 0.0:
		p["drink_t"] -= dt
		if p["drink_t"] <= 0.0:
			p["drink_t"] = 0.0
			var before: float = p["hp"]
			p["hp"] = minf(p["max_hp"], p["hp"] + p["max_hp"] * (GameConfig.POTION_HEAL_PERCENT + mods["potion_heal_add"]) / 100.0)
			events.append({"type": "heal", "amount": p["hp"] - before})
	if not buffer.is_empty():
		buffer["t"] -= dt
		if not busy() and _ready_for(buffer["cmd"]):
			var b := buffer
			buffer = {}
			_run_command(b["cmd"], b["dir"])
		elif buffer["t"] <= 0.0:
			buffer = {}

	_update_arrows(dt)
	if state != "play":
		return events
	_update_enemy(dt)
	_update_hazards(dt)
	return events

func _update_arrows(dt: float) -> void:
	for a in arrows:
		a["t"] += dt / GameConfig.ARROW_FLIGHT
		if a["t"] >= 1.0 and not a["done"]:
			a["done"] = true
			var weak: bool = enemy["mode"] == "recover"
			var low: bool = mods["low_hp_bonus"] > 0.0 and enemy["hp"] < enemy["max_hp"] * CartasConfig.LOW_HP_THRESHOLD / 100.0
			# crítico (14/12/2026): sorteado quando a flecha acerta (mesma ordem de RNG do JS)
			var crit_chance: float = float(stats.get("crit", 0.0))
			var crit: bool = crit_chance > 0.0 and rng.next() * 100.0 < crit_chance
			var dmg: float = float(stats["damage"]) * a.get("mult", 1.0) \
				* (GameConfig.RECOVER_MULTIPLIER + mods["recover_mult_add"] if weak else 1.0) \
				* (1.0 + mods["low_hp_bonus"] / 100.0 if low else 1.0) \
				* (float(stats.get("crit_mult", 2.0)) if crit else 1.0)
			enemy["hp"] -= dmg
			if enemy["mode"] != "recover" and enemy["stun_cd"] <= 0.0:
				enemy["stun_hits"].append([0.0, dmg])
			events.append({"type": "enemyHit", "damage": dmg, "weak": weak, "extra": a.get("extra", false), "crit": crit})
			if mods["lifesteal_flat"] > 0.0 and state == "play":
				var hb: float = player["hp"]
				player["hp"] = minf(player["max_hp"], player["hp"] + mods["lifesteal_flat"])
				if player["hp"] > hb:
					events.append({"type": "heal", "amount": player["hp"] - hb, "lifesteal": true})
	arrows = arrows.filter(func(a): return a["t"] < 1.05)
	if not enemy["fury"] and enemy["hp"] <= enemy["max_hp"] * GameConfig.FURY_BELOW_HP_PERCENT / 100.0 and enemy["hp"] > 0.0:
		enemy["fury"] = true
		events.append({"type": "fury"})
	_check_stun()
	if enemy["hp"] <= 0.0:
		enemy["hp"] = 0.0
		state = "win"
		if player["drink_t"] > 0.0:  # venceu no meio do gole: a poção volta (22/12/2026)
			player["drink_t"] = 0.0
			player["potions"] += 1
			player["potions_used"] -= 1
		hazards = []
		arrows = []
		events.append({"type": "win"})

## Atordoa se o dano dos últimos STUN_WINDOW s chegou ao limite: para o padrão, some com os golpes e abre a guarda.
func _check_stun() -> void:
	var total := 0.0
	for x in enemy["stun_hits"]:
		total += x[1]
	var need: float = enemy["max_hp"] * GameConfig.STUN_DAMAGE_PERCENT[enemy_def.get("kind", "boss")] / 100.0
	if enemy["hp"] <= 0.0 or total < need:
		return
	enemy["mode"] = "recover"
	enemy["timer"] = GameConfig.STUN_TIME
	enemy["steps"] = []
	enemy["stun_hits"] = []
	hazards = []
	events.append({"type": "stun"})

func _speed() -> float:
	return GameConfig.FURY_SPEED if enemy["fury"] else 1.0

func _update_enemy(dt: float) -> void:
	var sp := _speed()
	enemy["stun_cd"] = maxf(0.0, enemy["stun_cd"] - dt)
	for x in enemy["stun_hits"]:
		x[0] += dt
	enemy["stun_hits"] = enemy["stun_hits"].filter(func(x): return x[0] <= GameConfig.STUN_WINDOW)
	if enemy["mode"] == "idle":
		enemy["timer"] -= dt
		if enemy["timer"] <= 0.0:
			_start_combo()
	elif enemy["mode"] == "combo":
		enemy["combo_t"] += dt
		while not enemy["steps"].is_empty() and enemy["steps"][0]["at"] * sp <= enemy["combo_t"]:
			spawn_hazard(enemy["steps"].pop_front())
		if enemy["steps"].is_empty() and hazards.is_empty():
			enemy["mode"] = "idle"
			enemy["timer"] = GameConfig.BOSS_PAUSE * sp
			if enemy_def.get("kind", "") == "mob":
				enemy["timer"] = maxf(GameConfig.MOB_MIN_PAUSE * sp, GameConfig.MOB_ATTACK_INTERVAL * sp - enemy["combo_t"])
			var regen := _trait("regen_percent")
			if regen > 0.0:
				_heal_enemy(enemy["max_hp"] * regen / 100.0)
	else:
		enemy["timer"] -= dt
		if enemy["timer"] <= 0.0:
			enemy["mode"] = "idle"
			enemy["timer"] = GameConfig.MOB_MIN_PAUSE * sp
			enemy["stun_cd"] = GameConfig.STUN_COOLDOWN

func _rand_range(a: float, b: float) -> float:
	return a + rng.next() * (b - a)

# Padrões do protótipo. A ordem de consumo do RNG é a mesma do JS.
func _make_combo(i: int) -> Array:
	var s: Array = []
	match i:
		0:
			for at in [0.0, 1.1, 2.2]:
				s.append({"at": at, "kind": "beam", "track": true, "width": 0.3})
		1:
			s.append({"at": 0.0, "kind": "ring"})
			s.append({"at": 1.3, "kind": "ring"})
		2:
			# pedras que miram onde você está quando são lançadas (14/12/2026; antes caíam em qualquer lugar)
			for at in [0.0, 0.5, 1.0, 1.5]:
				s.append({"at": at, "kind": "orb", "track": true, "offset": _rand_range(-0.3, 0.3)})
		3:
			var o := _rand_range(0.0, TAU)
			for r in [0, 1]:
				for k in [0, 1, 2]:
					s.append({"at": r * 1.5, "kind": "beam", "angle": o + (r * PI) / 3.0 + (k * TAU) / 3.0,
						"width": PI / 6.0, "telegraph": 0.85})
		4:
			var d := 1 if rng.next() < 0.5 else -1
			s.append({"at": 0.0, "kind": "sweep", "dir": d})
			s.append({"at": 1.7, "kind": "beam", "track": true, "width": 0.3})
		# ---- mobs (mesma ordem de RNG do JS) ----
		5:  # golpe duplo
			s.append({"at": 0.0, "kind": "beam", "track": true, "width": 0.3})
			s.append({"at": 0.45, "kind": "beam", "track": true, "width": 0.3})
		6:  # pedras em fila
			var d6 := 1 if rng.next() < 0.5 else -1
			var pa: float = player["angle"]
			for k in range(5):
				s.append({"at": k * 0.3, "kind": "orb", "angle": pa + d6 * (1.2 - 0.4 * k)})
		7:  # anel com brecha
			s.append({"at": 0.0, "kind": "gapring", "gap": player["angle"] + _rand_range(-1.4, 1.4), "gap_width": 0.45})
		8:  # giro de ida e volta
			var d8 := 1 if rng.next() < 0.5 else -1
			s.append({"at": 0.0, "kind": "sweep", "dir": d8})
			s.append({"at": 0.6, "kind": "sweep", "dir": -d8})
		9:  # ondas curtas
			for at in [0.0, 0.75, 1.5]:
				s.append({"at": at, "kind": "ring"})
		10:  # cruz
			var pa10: float = player["angle"]
			for k in range(4):
				s.append({"at": 0.0, "kind": "beam", "angle": pa10 + k * PI / 2.0, "width": 0.22})
			for k in range(4):
				s.append({"at": 1.0, "kind": "beam", "angle": pa10 + PI / 4.0 + k * PI / 2.0, "width": 0.22})
		11:  # cerco: 3 pedras em você e dos lados, depois outra onde você estiver (14/12/2026)
			for o in [0.0, 0.6, -0.6]:
				s.append({"at": 0.0, "kind": "orb", "track": true, "offset": o})
			s.append({"at": 0.5, "kind": "orb", "track": true, "offset": 0.0})
		12:  # mira lenta
			for pair in [[0.0, 0.9], [0.6, 0.7], [1.1, 0.5]]:
				s.append({"at": pair[0], "kind": "beam", "track": true, "width": 0.25, "telegraph": pair[1]})
		13:  # serpente
			s.append({"at": 0.0, "kind": "sweep", "dir": 1 if rng.next() < 0.5 else -1})
			s.append({"at": 0.9, "kind": "ring"})
		14:  # queda de pedra
			var g14: float = player["angle"] + _rand_range(-1.2, 1.2)
			s.append({"at": 0.0, "kind": "gapring", "gap": g14, "gap_width": 0.45})
			s.append({"at": 1.0, "kind": "orb", "angle": g14})
		15:  # leque
			var pa15: float = player["angle"]
			for k in [-2, -1, 0, 1, 2]:
				s.append({"at": 0.0, "kind": "beam", "angle": pa15 + k * 0.45, "width": 0.15})
			s.append({"at": 0.7, "kind": "beam", "track": true, "width": 0.25})
		16:  # espinhos
			s.append({"at": 0.0, "kind": "ring"})
			for o in [0.0, 0.5, -0.5]:  # pedras em você e dos lados (14/12/2026)
				s.append({"at": 0.3, "kind": "orb", "track": true, "offset": o})
		17:  # espectro
			for at in [0.0, 0.5, 1.0]:  # miram em você com pouca dispersão (14/12/2026)
				s.append({"at": at, "kind": "beam", "track": true, "offset": _rand_range(-0.3, 0.3), "width": 0.45})
		18:  # giro duplo
			var d18 := 1 if rng.next() < 0.5 else -1
			s.append({"at": 0.0, "kind": "sweep", "dir": d18})
			s.append({"at": 0.5, "kind": "sweep", "dir": d18})
		19:  # terremoto
			s.append({"at": 0.0, "kind": "ring"})
			s.append({"at": 0.8, "kind": "gapring", "gap": player["angle"] + _rand_range(-1.2, 1.2), "gap_width": 0.45})
			s.append({"at": 1.6, "kind": "ring"})
		20:  # eclipse
			var g20: float = player["angle"] + _rand_range(-1.0, 1.0)
			s.append({"at": 0.0, "kind": "gapring", "gap": g20, "gap_width": 0.5})
			s.append({"at": 1.1, "kind": "gapring", "gap": g20 + PI, "gap_width": 0.5})
		21:  # chuva total
			var pa21: float = player["angle"]
			for k in range(8):
				s.append({"at": 0.0, "kind": "orb", "angle": pa21 + k * PI / 4.0})  # uma cai em você (14/12/2026)
			s.append({"at": 0.6, "kind": "beam", "track": true, "width": 0.3})
		22:  # giro e feixes
			s.append({"at": 0.0, "kind": "sweep", "dir": 1 if rng.next() < 0.5 else -1})
			s.append({"at": 0.8, "kind": "beam", "track": true, "width": 0.3})
			s.append({"at": 1.4, "kind": "beam", "track": true, "width": 0.3})
		23:  # coroa
			var o23 := _rand_range(0.0, TAU)
			for r in [0, 1]:
				for k in range(6):
					s.append({"at": r * 1.2, "kind": "beam", "angle": o23 + r * PI / 6.0 + k * PI / 3.0,
						"width": PI / 10.0, "telegraph": 0.85})
		24:  # julgamento
			s.append({"at": 0.0, "kind": "ring"})
			s.append({"at": 0.7, "kind": "gapring", "gap": player["angle"] + _rand_range(-1.0, 1.0), "gap_width": 0.45})
			s.append({"at": 1.5, "kind": "beam", "track": true, "width": 0.3})
		25:  # tempestade
			var d25 := 1 if rng.next() < 0.5 else -1
			var orbs: Array = []
			for k in range(6):
				orbs.append({"at": k * 0.25, "kind": "orb", "track": true, "offset": _rand_range(-0.4, 0.4)})  # miram em você (14/12/2026)
			s.append_array(orbs.slice(0, 2))  # 0 e 0,25
			s.append({"at": 0.4, "kind": "sweep", "dir": d25})
			s.append_array(orbs.slice(2))
	return s

func _start_combo() -> void:
	var allowed: Array = GameConfig.MOVESETS.get(str(enemy_def.get("id", "")), [0, 1, 2, 3, 4])
	var i: int
	while true:
		i = allowed[int(floor(rng.next() * allowed.size()))]
		if i != enemy["last_combo"] or allowed.size() == 1:
			break
	enemy["last_combo"] = i
	enemy["signature"] = i == allowed[0]
	enemy["steps"] = _make_combo(i)
	enemy["combo_t"] = 0.0
	enemy["mode"] = "combo"
	events.append({"type": "combo", "index": i})

## Cria um ataque (usado pelo inimigo e pelos testes).
func spawn_hazard(s: Dictionary) -> Dictionary:
	var sp := _speed()
	var kind: String = s["kind"]
	var tel_base: float = s.get("telegraph", 0.0)
	if tel_base == 0.0:
		tel_base = GameConfig.TELEGRAPH[kind]
	var tel := tel_base * sp
	if enemy["fury"]:
		tel = maxf(tel, minf(tel_base, GameConfig.FURY_MIN_TELEGRAPH))
	var h := {"kind": kind, "age": 0.0, "telegraph": tel, "done": false, "angle": 0.0, "width": 0.0,
		"radius": 0.0, "start": 0.0, "dir": 1, "sig": bool(enemy.get("signature", false)), "combo": float(enemy["last_combo"])}
	var pa: float = player["angle"]
	if kind == "beam":
		h["angle"] = pa + float(s.get("offset", 0.0)) if s.get("track", false) else s["angle"]
		h["width"] = s["width"]
	elif kind == "orb":
		h["angle"] = pa + float(s.get("offset", 0.0)) if s.get("track", false) else s["angle"]
	elif kind == "gapring":
		h["gap"] = s["gap"]
		h["gap_width"] = s["gap_width"]
	elif kind == "sweep":
		var d: int = s["dir"]
		h["dir"] = d
		h["start"] = pa - d * 1.3
		h["angle"] = h["start"]
	hazards.append(h)
	events.append({"type": "telegraph", "kind": kind})
	return h

func _update_hazards(dt: float) -> void:
	var p := player
	for h in hazards:
		h["age"] += dt
		var live: bool = h["age"] >= h["telegraph"]
		var kind: String = h["kind"]
		if kind == "beam" and live and h["age"] < h["telegraph"] + GameConfig.ACTIVE_BEAM:
			_check(h, angle_distance(p["angle"], h["angle"]) < h["width"], false)
		if kind == "orb" and live and h["age"] < h["telegraph"] + GameConfig.ACTIVE_ORB:
			var chord := 2.0 * GameConfig.ORBIT_RADIUS * sin(angle_distance(p["angle"], h["angle"]) / 2.0)
			_check(h, chord < GameConfig.ORB_HIT_DISTANCE, false)
		if kind == "ring" and live:
			h["radius"] = GameConfig.RING_START_RADIUS + ((h["age"] - h["telegraph"]) / GameConfig.RING_EXPAND_TIME) * (GameConfig.ARENA_RADIUS - 40.0)
			_check(h, absf(h["radius"] - GameConfig.ORBIT_RADIUS) < GameConfig.RING_THICKNESS, true)
		if kind == "gapring" and live:
			h["radius"] = GameConfig.RING_START_RADIUS + ((h["age"] - h["telegraph"]) / GameConfig.RING_EXPAND_TIME) * (GameConfig.ARENA_RADIUS - 40.0)
			var in_gap: bool = angle_distance(p["angle"], h["gap"]) < h["gap_width"]
			_check(h, absf(h["radius"] - GameConfig.ORBIT_RADIUS) < GameConfig.RING_THICKNESS and not in_gap, false)
		if kind == "sweep" and live:
			h["angle"] = h["start"] + h["dir"] * (h["age"] - h["telegraph"]) * GameConfig.SWEEP_SPEED
			_check(h, angle_distance(p["angle"], h["angle"]) < GameConfig.SWEEP_HIT_ANGLE, true)
	hazards = hazards.filter(_hazard_alive)

func _hazard_alive(h: Dictionary) -> bool:
	match h["kind"]:
		"beam":
			return h["age"] < h["telegraph"] + 0.3
		"orb":
			return h["age"] < h["telegraph"] + 0.35
		"ring", "gapring":
			return h["radius"] < GameConfig.ARENA_RADIUS + 20.0
	return h["age"] < h["telegraph"] + 1.4

func _check(h: Dictionary, overlap: bool, jumpable: bool) -> void:
	if not overlap or h["done"] or state != "play":
		return
	var p := player
	var w := perfect_window()
	if p["invulnerable"] > 0.0:  # piscando depois de tomar dano não há PERFEITO: o golpe só passa (14/12/2026)
		return
	if p["rolling"] and p["roll_t"] > w[0] and p["roll_t"] < w[1]:
		h["done"] = true
		p["perfect_guard"] = GameConfig.PERFECT_GUARD
		p["perfects"] += 1
		p["stamina"] = minf(p["max_stamina"], p["stamina"] + GameConfig.PERFECT_REFUND + mods["perfect_refund_add"])
		events.append({"type": "perfect"})
		if mods["counter_bonus"] > 0.0:
			p["counter"] = true
		if mods["perfect_shot"] > 0.0:
			arrows.append({"t": 0.0, "angle": p["angle"], "done": false, "mult": 1.0 + mods["perfect_shot_bonus"] / 100.0, "extra": true})
			events.append({"type": "shot", "extra": true})
		return
	if jumpable and p["z"] > GameConfig.JUMP_CLEAR:
		return
	_damage_player(h)

## Janela do PERFEITO; o Pé Leve a alarga pelos dois lados, sem passar da rolagem.
func perfect_window() -> Array:
	var mid := (GameConfig.PERFECT_MIN + GameConfig.PERFECT_MAX) / 2.0
	var half: float = (GameConfig.PERFECT_MAX - GameConfig.PERFECT_MIN) / 2.0 * mods["perfect_window_mult"]
	return [maxf(-1e-9, mid - half), minf(GameConfig.ROLL_DURATION + 1e-9, mid + half)]

## Mob: tabela por padrão e tipo de ataque. Chefe: faixas normal / forte (assinatura) / especial.
func _hit_damage(h: Dictionary) -> float:
	var table: Dictionary = enemy_def["damage"]
	if enemy_def["kind"] == "mob":
		var key := "%d:%s" % [int(h.get("combo", -1)), h["kind"]]
		if table.has(key):
			return float(table[key])
		var sum := 0.0  # golpe solto (testes, saves antigos): a média do mob
		for k in table:
			sum += float(table[k])
		return roundf(sum / table.size())
	var tier: String = GameConfig.HAZARD_TIER[h["kind"]]
	if h.get("sig", false) and tier == "normal":
		tier = GameConfig.SIGNATURE_TIER
	return float(table[tier])

func _damage_player(h: Dictionary) -> void:
	var p := player
	if p["invulnerable"] > 0.0 or p["perfect_guard"] > 0.0:  # imunidade após dano ou após PERFEITO
		return
	if p["shield"] > 0:  # Escudo de Cinzas: anula o golpe e não conta para a nota
		p["shield"] -= 1
		p["invulnerable"] = GameConfig.INVULN_AFTER_HIT
		events.append({"type": "shieldBlock", "kind": h["kind"]})
		return
	var dmg: float = _hit_damage(h) * mods["damage_taken_mult"]
	p["hits_taken"] += 1
	p["hp"] -= dmg
	p["invulnerable"] = GameConfig.INVULN_AFTER_HIT
	p["drink_t"] = 0.0  # dano cancela o gole
	events.append({"type": "playerHit", "damage": dmg, "kind": h["kind"]})
	var steal := _trait("lifesteal_percent")
	if steal > 0.0:
		_heal_enemy(dmg * steal / 100.0)
	if p["hp"] <= 0.0 and can_revive:  # Brasa que Não Apaga
		can_revive = false
		revived = true
		p["hp"] = p["max_hp"] * (CartasConfig.REVIVE_PERCENT + mods["revive_percent_add"]) / 100.0
		events.append({"type": "revive"})
		return
	if p["hp"] <= 0.0:
		p["hp"] = 0.0
		state = "dead"
		hazards = []
		arrows = []
		events.append({"type": "dead"})

# ---------- características do inimigo ----------
func _slot() -> String:
	var parts := str(enemy_def.get("id", "")).split("_")
	return parts[1] if parts.size() > 1 else "boss"

func _trait(name: String) -> float:
	return float(GameConfig.TRAITS.get(str(enemy_def.get("id", "")), {}).get(name, 0.0))

func _heal_enemy(amount: float) -> void:
	var before: float = enemy["hp"]
	enemy["hp"] = minf(enemy["max_hp"], enemy["hp"] + amount)
	if enemy["hp"] > before:
		events.append({"type": "enemyHeal", "amount": enemy["hp"] - before})
