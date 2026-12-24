extends SceneTree
## Testes da campanha (espelham referencia-js/tests/campaign.test.js) e do dano dos mobs.
## Rodar:  godot --headless --path . --script res://tests/campaign_tests.gd

var failures := 0
var checks := 0

func _eq(label: String, got, want) -> void:
	checks += 1
	if not (got == want or ((got is float or got is int) and (want is float or want is int) and absf(float(got) - float(want)) < 1e-6)):
		failures += 1
		printerr("FALHOU %s: obtido=%s esperado=%s" % [label, str(got), str(want)])

# ---- 23/12/2026: dano por mob e por ataque ----
func _avg(a: Array) -> float:
	var t := 0.0
	for x in a:
		t += x
	return t / a.size()

func _test_damage_table() -> void:
	var list := GameConfig.enemies()
	for s in range(3):
		var boss: Dictionary = list[s * 6 + 5]["damage"]
		var all: Array = []
		for i in range(5):
			var e: Dictionary = list[s * 6 + i]
			var vals: Array = e["damage"].values()
			all.append_array(vals)
			var combos := {}
			for k in e["damage"]:
				combos[int(str(k).split(":")[0])] = true
			for m in GameConfig.MOVESETS[e["id"]]:
				_eq("%s padrão %d tem dano" % [e["id"], m], combos.has(m), true)
			_eq("%s varia por ataque" % e["id"], vals.min() < vals.max(), true)
			_eq("%s abaixo do chefe" % e["id"], vals.max() < boss["special"] and _avg(vals) < _avg(boss.values()), true)
		_eq("golpes para matar 500 de vida no nível %d" % (s + 1), ceili(500.0 / _avg(all)), 5 - s)
	# em luta de verdade, todo golpe de mob usa a tabela (nunca a média de reserva)
	for i in range(18):
		if i % 6 == 5:
			continue
		var b := Battle.new(list[i], Stats.compute({}, 0), SeededRng.new(i + 1))
		var seen := {}
		for f in range(3600):
			b.player["hp"] = 500.0
			for e in b.update(1.0 / 60.0):
				if e["type"] == "playerHit":
					seen[int(e["damage"])] = true
		var ok := true
		for d in seen:
			ok = ok and list[i]["damage"].values().has(d)
		_eq("%s: golpes da luta estão na tabela" % list[i]["id"], ok and seen.size() >= 1, true)
	_eq("Vitalidade +40", Stats.compute({"vit": 6})["hp"], 740.0)

func _hit(b: Battle, dmg: float) -> void:
	b.arrows.append({"t": 0.999, "angle": 0.0, "done": false, "mult": dmg / float(b.stats["damage"])})
	_run(b, 0.05)

func _run(b: Battle, secs: float) -> void:
	for i in range(int(secs * 60.0)):
		b.update(1.0 / 60.0)

func _test_stun() -> void:
	_eq("limites do atordoamento (24/12/2026)", GameConfig.STUN_DAMAGE_PERCENT, {"mob": 60.0, "boss": 20.0})
	for id in ["s1_mob1", "s3_mob5", "s1_boss", "s3_boss"]:
		var c := Battle.new(GameConfig.enemy_by_id(id), Stats.compute({}, 0), SeededRng.new(4))
		c.player["perfect_guard"] = 1e9
		var tired := false
		for i in range(3600):
			c.update(1.0 / 60.0)
			tired = tired or c.enemy["mode"] == "recover"
		_eq("sem cansaço: " + id, tired, false)
	var st := Stats.compute({}, 0)
	st["crit"] = 0.0
	var b := Battle.new(GameConfig.enemy_by_id("s2_mob5"), st, SeededRng.new(4))  # 600 de vida, limite 360
	var pct: float = GameConfig.STUN_DAMAGE_PERCENT["mob"] / 100.0
	var lim: float = b.enemy["max_hp"] * pct
	b.player["perfect_guard"] = 1e9
	_hit(b, lim * 0.55)
	_run(b, 2.1)
	_hit(b, lim * 0.55)
	_eq("atordoar: golpes longe um do outro não somam", b.enemy["mode"] == "recover", false)
	while b.enemy["mode"] != "combo" or b.hazards.is_empty():
		b.update(1.0 / 60.0)
	b.enemy["hp"] = b.enemy["max_hp"]
	b.enemy["stun_hits"] = []
	_hit(b, lim / 2.0)
	_eq("mob: abaixo do limite não atordoa", b.enemy["mode"] == "recover", false)
	_hit(b, lim / 2.0)
	_eq("atordoar: chegar ao limite em 2 s para o padrão", [b.enemy["mode"], b.enemy["steps"], b.hazards], ["recover", [], []])
	var hp: float = b.enemy["hp"]
	_hit(b, 10.0)
	_eq("atordoado leva o bônus", hp - b.enemy["hp"], 10.0 * GameConfig.RECOVER_MULTIPLIER)
	while b.enemy["mode"] == "recover":
		b.update(1.0 / 60.0)
	_eq("recarga começa no fim do atordoamento", b.enemy["stun_cd"] > GameConfig.STUN_COOLDOWN - 0.1, true)
	b.enemy["max_hp"] = 1e4
	b.enemy["hp"] = 1e4
	b.enemy["fury"] = false
	lim = b.enemy["max_hp"] * pct
	_hit(b, lim * 1.1)
	_eq("na recarga não atordoa", b.enemy["mode"] == "recover", false)
	_run(b, 5.1)
	_hit(b, 100.0)
	_eq("dano da recarga não conta", b.enemy["mode"] == "recover", false)
	b.enemy["hp"] = b.enemy["max_hp"]  # senão os golpes de cima somados o matam
	_hit(b, lim)
	_eq("depois da recarga atordoa de novo", b.enemy["mode"], "recover")
	var f := Battle.new(GameConfig.enemy_by_id("s1_boss"), st, SeededRng.new(4))
	f.enemy["fury"] = true
	_eq("fúria acelera o preparo", f.spawn_hazard({"kind": "orb", "angle": 0.0})["telegraph"], 0.9 * GameConfig.FURY_SPEED)
	_eq("fúria: aviso mínimo", f.spawn_hazard({"kind": "beam", "angle": 0.0, "width": 0.3, "telegraph": 0.5})["telegraph"], GameConfig.FURY_MIN_TELEGRAPH)
	var ch := Battle.new(GameConfig.enemy_by_id("s1_boss"), st, SeededRng.new(4))
	ch.player["perfect_guard"] = 1e9
	var limite: float = ch.enemy["max_hp"] * GameConfig.STUN_DAMAGE_PERCENT["boss"] / 100.0
	_hit(ch, limite * 0.6)
	_eq("chefe: abaixo do limite não atordoa", ch.enemy["mode"] == "recover", false)
	_hit(ch, limite * 0.5)
	_eq("chefe: passou do limite em 2 s, atordoa", ch.enemy["mode"], "recover")

## 24/12/2026: a onda baixa só sai com pulo. Rolar leva o dano e não dá PERFEITO; os outros golpes não mudaram.
func _test_jump_only() -> void:
	for cmd in ["roll", "jump"]:
		for kind in ["ring", "gapring"]:
			var b := Battle.new(GameConfig.enemy_by_id("s1_boss"), Stats.compute({}, 0), SeededRng.new(3))
			b.enemy["timer"] = 1e9
			b.spawn_hazard({"kind": kind, "gap": b.player["angle"] + PI, "gap_width": 0.4, "telegraph": 0.7})
			_run(b, 1.0)
			if cmd == "roll":
				b.roll(1)
			else:
				b.jump()
			_run(b, 1.0)
			var ok: bool = (cmd == "jump") == (kind == "ring")
			_eq("%s em %s" % [cmd, kind], [b.player["hits_taken"], b.player["perfects"]], [0 if ok else 1, 1 if ok and cmd == "roll" else 0])
	# a imunidade de um PERFEITO feito em outro golpe ainda protege da onda
	var c := Battle.new(GameConfig.enemy_by_id("s1_boss"), Stats.compute({}, 0), SeededRng.new(3))
	c.enemy["timer"] = 1e9
	c.spawn_hazard({"kind": "ring"})
	c.spawn_hazard({"kind": "beam", "angle": c.player["angle"], "width": 0.9, "telegraph": 1.05})
	_run(c, 0.95)
	c.roll(1)
	_run(c, 1.0)
	_eq("PERFEITO em outro golpe protege da onda", [c.player["hits_taken"], c.player["perfects"]], [0, 1])

## 24/12/2026: tomar dano não dá imunidade. Cada golpe acerta uma vez, e o golpe seguinte também acerta.
func _test_no_hit_immunity() -> void:
	for kind in ["beam", "orb", "ring", "gapring", "sweep"]:
		var one := Battle.new(GameConfig.enemy_by_id("s1_boss"), Stats.compute({}, 0), SeededRng.new(3))
		one.enemy["timer"] = 1e9
		one.player["hp"] = 1e5
		one.spawn_hazard({"kind": kind, "angle": one.player["angle"], "width": 0.5, "gap": one.player["angle"] + PI, "gap_width": 0.4, "dir": 1})
		_run(one, 3.0)
		_eq("um golpe acerta só uma vez (%s)" % kind, one.player["hits_taken"], 1)
	var b := Battle.new(GameConfig.enemy_by_id("s1_boss"), Stats.compute({}, 0), SeededRng.new(3))
	b.enemy["timer"] = 1e9
	b.spawn_hazard({"kind": "beam", "angle": b.player["angle"], "width": 0.5, "telegraph": 0.1})
	b.spawn_hazard({"kind": "beam", "angle": b.player["angle"], "width": 0.5, "telegraph": 0.3})
	_run(b, 1.0)
	_eq("dois golpes seguidos acertam os dois", [b.player["hits_taken"], b.player["hp"]], [2, 250.0])
	# depois do dano já dá para fazer PERFEITO no golpe seguinte
	b = Battle.new(GameConfig.enemy_by_id("s1_boss"), Stats.compute({}, 0), SeededRng.new(3))
	b.enemy["timer"] = 1e9
	b.spawn_hazard({"kind": "beam", "angle": b.player["angle"], "width": 0.5, "telegraph": 0.1})
	b.spawn_hazard({"kind": "beam", "angle": b.player["angle"], "width": 0.9, "telegraph": 0.45})
	_run(b, 0.35)
	b.roll(1)
	_run(b, 0.5)
	_eq("PERFEITO logo depois de tomar dano", [b.player["hits_taken"], b.player["perfects"]], [1, 1])
	# Escudo de Cinzas: anula um golpe só
	var sm := Cartas.combine_mods(["escudo_cinzas"])
	b = Battle.new(GameConfig.enemy_by_id("s1_boss"), Stats.compute({}, 0, sm), SeededRng.new(3), sm)
	b.enemy["timer"] = 1e9
	b.spawn_hazard({"kind": "beam", "angle": b.player["angle"], "width": 0.5, "telegraph": 0.1})
	b.spawn_hazard({"kind": "beam", "angle": b.player["angle"], "width": 0.5, "telegraph": 0.3})
	_run(b, 1.0)
	_eq("Escudo anula só o primeiro de dois golpes", [b.player["shield"], b.player["hits_taken"]], [0, 1])

func _test_hand_limit() -> void:
	var p := Progression.new()
	p.cards = ["corpo_forte", "corpo_forte", "treino", "carrasco", "fonte_viva", "couro_grosso"]
	_eq("5 diferentes: mão não está cheia", [p.hand_full(), p.skip_card()], [false, false])
	p.cards.append("ponta_afiada")
	_eq("6 diferentes: mão cheia", p.hand_full(), true)
	p.points["vit"] = 5
	p.points["str"] = 7
	p.unspent_points = 1
	p.pending_cards = 4
	p.card_offer = ["ponta_afiada", "carrasco", "flecha_dupla"]
	_eq("nova sem dizer qual sai", [p.pick_card("flecha_dupla"), p.pick_card("flecha_dupla", "pe_leve"), p.pending_cards], [false, false, 4])
	_eq("troca", p.pick_card("flecha_dupla", "corpo_forte"), true)
	_eq("troca: sai com todos os níveis, entra no I", p.cards, ["treino", "carrasco", "fonte_viva", "couro_grosso", "ponta_afiada", "flecha_dupla"])
	_eq("troca: leva os pontos da carta", p.points["vit"], 1)
	p.card_offer = ["braco_firme"]
	p.pick_card("braco_firme", "treino")
	_eq("tirar o Treino: 1 ponto livre e 3 do maior atributo", [p.unspent_points, p.points["str"]], [0, 8])
	p.card_offer = ["carrasco"]
	_eq("melhoria não tira carta", [p.pick_card("carrasco"), p.cards.size()], [true, 7])
	_eq("ficar com as minhas", [p.skip_card(), p.pending_cards, p.skip_card()], [true, 0, false])

func _pct(x: float) -> String:
	return "%d%%" % roundi(x)

## O número que o texto da carta tem que mostrar, calculado a partir do efeito real.
func _expected_number(c: Dictionary, lv: int, m: Dictionary) -> String:
	var pts: Dictionary = c.get("points", {})
	var n: int = int(pts.values()[0]) * lv if not pts.is_empty() else 0
	match c["id"]:
		"treino": return "+4" if lv == 1 else "(%d no total)" % (4 * lv)
		"corpo_forte": return "+%d Vitalidade (+%d HP)" % [n, n * GameConfig.VIT_HP]
		"pulmao_ferro": return "+%d Vigor (+%d de" % [n, n * GameConfig.VIG_STAMINA]
		"braco_firme": return "+%d Força (+%s" % [n, _pct(n * GameConfig.STR_DAMAGE_PERCENT)]
		"olho_rapido": return "+%d Destreza (+%s" % [n, _pct(n * GameConfig.DEX_APS_PERCENT)]
		"instinto": return "+%d Crítico (+%s" % [n, _pct(n * GameConfig.CRI_CRIT_PERCENT)]
		"equilibrio": return "+%d em" % n
		"corda_leve": return "custa %d " % (GameConfig.SHOOT_COST + m["shoot_cost_add"])
		"misericordia": return "+" + _pct(m["low_hp_bonus"])
		"olho_atento", "olho_falcao": return "+" + _pct(m["crit_add"])
		"dedos_ageis", "maos_febris": return "+" + _pct((m["aps_mult"] - 1.0) * 100.0)
		"couro_grosso": return "+%d " % m["hp_flat"]
		"pocao_encorpada": return "cura " + _pct(GameConfig.POTION_HEAL_PERCENT + m["potion_heal_add"])
		"folego_brasa": return _pct((m["stamina_regen_mult"] - 1.0) * 100.0)
		"carrasco": return "para x" + str(snappedf(GameConfig.RECOVER_MULTIPLIER + m["recover_mult_add"], 0.1)).trim_suffix(".0").replace(".", ",")
		"flecha_dupla": return "Todo tiro" if m["double_shot"] == 1.0 else "cada %d tiros" % m["double_shot"]
		"ponta_serrilhada": return "triplo" if lv == 1 else "x" + str(GameConfig.CRIT_DAMAGE_MULT + m["crit_damage_add"]).trim_suffix(".0").replace(".", ",")
		"contra_ataque": return "+" + _pct(m["counter_bonus"])
		"fonte_viva": return "1 batalha" if lv == 1 else "cura %s a mais" % _pct(m["potion_heal_add"])
		"escudo_cinzas": return "primeiro golpe de cada batalha" if lv == 1 else "+%d de HP" % m["hp_flat"]
		"pe_leve": return "devolve %d " % (GameConfig.PERFECT_REFUND + m["perfect_refund_add"])
		"sanguessuga": return "cura %d " % m["lifesteal_flat"]
		"terceiro_frasco": return "+%d po" % m["potions_add"]
		"brasa_eterna": return "com " + _pct(CartasConfig.REVIVE_PERCENT + m["revive_percent_add"])
		"olho_tempestade": return "uma flecha" if lv == 1 else "+" + _pct(m["perfect_shot_bonus"])
		"ganancia": return "+" + _pct((m["xp_mult"] - 1.0) * 100.0)
	return "+" + _pct((m["damage_mult"] - 1.0) * 100.0)

func _test_card_levels() -> void:
	for c in CartasConfig.CARDS:
		var id: String = c["id"]
		_eq("textos II e III: " + id, c["up_texts"].size(), 2)
		for lv in [1, 2, 3]:
			var owned: Array = []
			owned.resize(lv)
			owned.fill(id)
			var m := Cartas.combine_mods(owned)
			var text := CartasConfig.text_at(c, lv)
			var num := _expected_number(c, lv, m)
			_eq("texto %s %d mostra '%s': %s" % [id, lv, num, text], text.contains(num), true)
			_eq("cópias %s %d" % [id, lv], Cartas.copies_left(c, owned), 3 - lv)
			_eq("oferta %s %d" % [id, lv], Cartas.can_offer(c, owned), lv < 3)
		if c.has("up_mods"):
			for lv in [2, 3]:
				var full := Cartas.neutral_mods()
				full.merge(c["up_mods"][lv - 2], true)
				var rep: Array = []
				rep.resize(lv)
				rep.fill(id)
				_eq("efeito total %s %d" % [id, lv], Cartas.combine_mods(rep), full)
	_eq("mais de 3 iguais = nível III", Cartas.combine_mods(["ponta_afiada", "ponta_afiada", "ponta_afiada", "ponta_afiada"]),
		Cartas.combine_mods(["ponta_afiada", "ponta_afiada", "ponta_afiada"]))
	_eq("Escudo III: 1 golpe", Cartas.combine_mods(["escudo_cinzas", "escudo_cinzas", "escudo_cinzas"])["shield"], 1.0)
	_eq("nome II", CartasConfig.name_at(CartasConfig.by_id("carrasco"), 2), "Carrasco II")
	_eq("teto do Olho do Falcão III", Stats.compute({"cri": 20}, 0, Cartas.combine_mods(["olho_falcao", "olho_falcao", "olho_falcao"]))["crit"], 85.0)
	# escolher a mesma carta 3 vezes: os pontos somam e ela sai do baralho
	var p := Progression.new()
	for i in range(3):
		p.grant_card()
		p.card_offer = ["corpo_forte", "treino", "carrasco"]
		_eq("escolhe Corpo Forte %d" % (i + 1), p.pick_card("corpo_forte"), true)
	_eq("Corpo Forte III: HP", p.stats()["hp"], 500.0 + 3.0 * CartasConfig.by_id("corpo_forte")["points"]["vit"] * GameConfig.VIT_HP)
	_eq("Escudo de Cinzas é Especial", CartasConfig.by_id("escudo_cinzas")["rarity"], "special")
	_eq("Corpo Forte fora do baralho", Cartas.can_offer(CartasConfig.by_id("corpo_forte"), p.cards), false)
	var rng := SeededRng.new(3)
	var seen := false
	for i in range(500):
		seen = seen or Cartas.draw_offer(p.cards, ["C"], rng).has("corpo_forte")
	_eq("esgotada nunca é sorteada", seen, false)

static func _never_falls(t: Array) -> bool:
	for i in range(1, t.size()):
		if t[i] < t[i - 1]:
			return false
	return true

## NG+ (22/12/2026): os números vêm de GameConfig e podem ser recalibrados; aqui ficam as propriedades.
func _test_ng_plus_growth() -> void:
	var last := maxi(GameConfig.NG_HP.size(), GameConfig.NG_DAMAGE.size())
	_eq("NG+: tabelas nunca diminuem", [_never_falls(GameConfig.NG_HP), _never_falls(GameConfig.NG_DAMAGE)], [true, true])
	var list := GameConfig.enemies()
	for level in [17, 22, 30, 60]:
		var c := Campaign.new()
		c.progression.level = level
		var normal_hp := float(Campaign.normal_stats(level)["hp"])
		var prev: Array = []
		for n in range(1, last + 4):
			c.cycle = n
			var now: Array = []
			var grows := true
			var survives := true
			var under_boss := true
			var harder := true
			for i in range(18):
				c.index = i
				now.append(c.current_enemy())
				var d: Array = now[i]["damage"].values()
				survives = survives and d.max() < normal_hp
				if n == 1:
					harder = harder and now[i]["hp"] > list[i]["hp"]
					for k in range(d.size()):
						harder = harder and d[k] > list[i]["damage"].values()[k]
				if not prev.is_empty():
					grows = grows and now[i]["hp"] > prev[i]["hp"]
					for k in range(d.size()):
						grows = grows and d[k] >= prev[i]["damage"].values()[k] - 1e-6
			for i in range(18):
				if i % 6 < 5 and now[i]["damage"].values().max() >= now[(i / 6) * 6 + 5]["damage"]["special"]:
					under_boss = false
			var tag := "NG+%d nível %d: " % [n, level]
			_eq(tag + "nenhum golpe mata o jogador normal de vida cheia", survives, true)
			_eq(tag + "mobs abaixo do chefe", under_boss, true)
			for s in [6, 12]:
				_eq(tag + "chefe seguinte tem mais vida e dano", [now[s + 5]["hp"] > now[s - 1]["hp"], now[s + 5]["damage"]["special"] >= now[s - 1]["damage"]["special"] - 1e-6], [true, true])
			if n == 1:
				_eq(tag + "mais duro que a primeira volta", harder, true)
			if n > 1:  # também depois do fim da tabela: o NG+ cresce sem limite (23/12/2026)
				_eq(tag + "mais difícil que a volta anterior", grows, true)
			prev = now
	_eq("NG+: a primeira volta não muda", Campaign.new().current_enemy(), list[0])

	# save de uma luta no meio do NG+
	var sc := Campaign.new()
	sc.progression.level = 30
	sc.cycle = 3
	sc.index = 17
	var b := Battle.new(sc.current_enemy(), sc.progression.stats(), SeededRng.new(3))
	b.enemy["hp"] = b.enemy["max_hp"] * 0.6
	b.player["hp"] = 111.0
	sc.fight = b.snapshot()
	var lc: Campaign = SaveGame.from_dict(JSON.parse_string(JSON.stringify(SaveGame.to_dict(sc))))
	var b2 := Battle.new(lc.current_enemy(), lc.progression.stats(), SeededRng.new(3))
	b2.restore(lc.fight)
	_eq("save no NG+: volta e luta", [lc.cycle, lc.index, b2.player["hp"]], [3, 17, 111.0])
	_eq("save no NG+: vida do chefe", [is_equal_approx(b2.enemy["hp"], b.enemy["hp"]), is_equal_approx(b2.enemy["max_hp"], b.enemy["max_hp"]), b2.enemy["fury"]], [true, true, false])

	for pair in [[45.4, "45"], [9999.0, "9999"], [10000.0, "10 mil"], [12345.0, "12,3 mil"], [999960.0, "1 mi"], [1372000.0, "1,4 mi"]]:
		_eq("número curto %s" % pair[0], BattleView.big_number(pair[0]), pair[1])

func _init() -> void:
	var c := Campaign.new()
	_eq("18 batalhas", c.order.size(), 18)
	_eq("começa no mob1", c.current_enemy()["id"], "s1_mob1")
	_eq("estágio 1", c.stage(), 1)
	_eq("batalha 1", c.battle_in_stage(), 1)
	_eq("6 por estágio", c.battles_in_stage(), 6)

	var r := c.win()
	_eq("nota provisória", r["grade"], "C")
	_eq("xp mob1", r["xp_awarded"], 44.0)
	_eq("avança", c.current_enemy()["id"], "s1_mob2")

	c = Campaign.new()
	for i in range(8):
		c.win()
	_eq("s2_mob3", c.current_enemy()["id"], "s2_mob3")
	var xp := c.progression.xp()
	c.lose()
	_eq("morte volta ao s2_mob1", c.current_enemy()["id"], "s2_mob1")
	r = c.win()
	_eq("sem XP repetido", r["first_victory"], false)
	_eq("xp igual", c.progression.xp(), xp)

	c = Campaign.new()
	for i in range(5):
		c.win()
	_eq("chefe 1", c.current_enemy()["id"], "s1_boss")
	c.lose()
	_eq("morte no chefe volta ao mob1", c.current_enemy()["id"], "s1_mob1")

	c = Campaign.new()
	while not c.finished():
		r = c.win()
	_eq("terminou", r["finished"], true)
	_eq("xp total com C", c.progression.xp(), 1200.0)

	# golpe solto de mob (fora de padrão): a média da tabela dele
	for pair in [["s1_mob1", 98], ["s2_mob3", 153], ["s3_mob5", 231]]:
		var b := Battle.new(GameConfig.enemy_by_id(pair[0]), Stats.compute({}, 0), SeededRng.new(7))
		b.enemy["timer"] = 1e9
		b.spawn_hazard({"kind": "beam", "angle": b.player["angle"], "width": 0.3})
		var dmg := -1
		for i in range(72):
			for e in b.update(1.0 / 60.0):
				if e["type"] == "playerHit":
					dmg = e["damage"]
		_eq("dano " + pair[0], dmg, pair[1])
		_eq("hp " + pair[0], b.player["hp"], 500.0 - pair[1])

	# movesets: cada inimigo usa exatamente os padrões da tabela; assinaturas dos mobs únicas
	var firsts := {}
	for id in GameConfig.MOVESETS:
		var bt := Battle.new(GameConfig.enemy_by_id(id), Stats.compute({}, 0), SeededRng.new(3))
		bt.player["perfect_guard"] = 1e9
		bt.player["hp"] = 1e9
		var seen := {}
		for i in range(6000):
			for e in bt.update(1.0 / 30.0):
				if e["type"] == "combo":
					seen[e["index"]] = true
		var got := seen.keys()
		got.sort()
		var want: Array = GameConfig.MOVESETS[id].duplicate()
		want.sort()
		_eq("moveset " + id, got, want)
		if not id.ends_with("boss"):
			_eq("assinatura não repetida " + id, firsts.has(GameConfig.MOVESETS[id][0]), false)
			firsts[GameConfig.MOVESETS[id][0]] = true

	# anel com brecha: dentro da brecha não toma dano; fora toma mesmo pulando
	for pair in [[0.2, false], [1.0, true]]:
		var g := Battle.new(GameConfig.enemy_by_id("s1_mob3"), Stats.compute({}, 0), SeededRng.new(7))
		g.enemy["timer"] = 1e9
		g.spawn_hazard({"kind": "gapring", "gap": g.player["angle"] + pair[0], "gap_width": 0.45})
		var hit := false
		for i in range(130):
			if i == 57:
				g.jump()
			for e in g.update(1.0 / 60.0):
				if e["type"] == "playerHit":
					hit = true
		_eq("brecha %s" % pair[0], hit, pair[1])

	# vampirismo do mob 4: 45% de 98 (média)
	var v := Battle.new(GameConfig.enemy_by_id("s1_mob4"), Stats.compute({}, 0), SeededRng.new(7))
	v.enemy["timer"] = 1e9
	v.enemy["hp"] = 100.0
	v.spawn_hazard({"kind": "beam", "angle": v.player["angle"], "width": 0.3})
	var healed := 0.0
	for i in range(72):
		for e in v.update(1.0 / 60.0):
			if e["type"] == "enemyHeal":
				healed += e["amount"]
	_eq("vampirismo", healed, 44.1)
	_eq("hp após vampirismo", v.enemy["hp"], 144.1)

	# regeneração do mob 2: 6% de 400 ao terminar um padrão; chefe não cura
	for pair in [["s1_mob2", true], ["s1_boss", false]]:
		var r2 := Battle.new(GameConfig.enemy_by_id(pair[0]), Stats.compute({}, 0), SeededRng.new(5))
		r2.player["perfect_guard"] = 1e9
		r2.enemy["hp"] = 100.0
		var first := -1.0
		for i in range(480):
			for e in r2.update(1.0 / 60.0):
				if e["type"] == "enemyHeal" and first < 0.0:
					first = e["amount"]
		_eq("regen " + pair[0], first > 0.0, pair[1])
		if pair[1]:
			_eq("regen valor", first, 24.0)  # 6% de 400

	# nota da vitória
	# 14/12/2026: S exige 1 PERFEITO; A até 1 de penalidade, B até 3 (golpes, poções, perfeitos, nota)
	for gc in [[0, 0, 1, "S"], [0, 0, 0, "A"], [1, 0, 3, "A"], [0, 1, 0, "B"], [3, 0, 0, "B"], [1, 1, 0, "B"], [4, 0, 0, "C"], [0, 2, 0, "C"]]:
		_eq("nota %d golpes %d poções %d perfeitos" % [gc[0], gc[1], gc[2]], Campaign.grade_for(gc[0], gc[1], false, gc[2]), gc[3])
	var gb := Battle.new(GameConfig.enemy_by_id("s1_mob1"), Stats.compute({}, 0), SeededRng.new(7))
	gb.enemy["timer"] = 1e9
	gb.spawn_hazard({"kind": "beam", "angle": gb.player["angle"], "width": 0.3})
	for i in range(72):
		gb.update(1.0 / 60.0)
	gb.drink()
	for i in range(72):
		gb.update(1.0 / 60.0)
	_eq("conta golpes", gb.player["hits_taken"], 1)
	_eq("conta poções", gb.player["potions_used"], 1)

	# cartas: Brasa que Não Apaga (nota no máximo B, uma vez por estágio) e Escudo (não conta golpe)
	_eq("nota salvo pela brasa", Campaign.grade_for(0, 0, true), "B")
	_eq("nota C salvo pela brasa", Campaign.grade_for(6, 0, true), "C")
	var cb := Campaign.new()
	_eq("sem brasa não revive", cb.can_revive(), false)
	cb.progression.cards.append("brasa_eterna")
	_eq("com brasa revive", cb.can_revive(), true)
	cb.use_revive()
	_eq("brasa usada", cb.can_revive(), false)
	cb.lose()
	_eq("recomeçar o estágio devolve a brasa", cb.can_revive(), true)
	var sm := Cartas.combine_mods(["escudo_cinzas"])
	var sh := Battle.new(GameConfig.enemy_by_id("s1_mob1"), Stats.compute({}, 0, sm), SeededRng.new(7), sm)
	sh.enemy["timer"] = 1e9
	sh.spawn_hazard({"kind": "beam", "angle": sh.player["angle"], "width": 0.3})
	for i in range(72):
		sh.update(1.0 / 60.0)
	_eq("escudo não conta golpe", sh.player["hits_taken"], 0)
	_eq("escudo não tira vida", sh.player["hp"], 500.0)
	# níveis (14/12/2026): 1 ponto por nível até o 30; as cartas vêm da campanha
	var lp := Progression.new()
	for e in GameConfig.enemies():
		lp.award_victory(e["id"], "S")
	_eq("nível 30 com S", lp.level, 30)
	_eq("pontos no nível 30", lp.unspent_points, 29)
	_eq("cartas não vêm do nível", lp.pending_cards, 0)

	# vida entre estágios, fogueira e frasco (14/12/2026)
	var vc := Campaign.new()
	_eq("setup inicial", vc.battle_setup(), {"start_hp": 500.0, "potions": 2})
	vc.win("C", 320.0, 0)
	_eq("vida passa pro próximo", vc.battle_setup()["start_hp"], 320.0)
	vc.lose()
	_eq("morrer enche tudo", vc.battle_setup(), {"start_hp": 500.0, "potions": 2})
	vc.win("C", 400.0, 1)
	_eq("poção usada no 1: 1 pronta no 2", vc.battle_setup()["potions"], 1)
	vc.win("C", 400.0, 1)
	_eq("0 prontas no 3", vc.battle_setup()["potions"], 0)
	vc.win("C", 400.0, 0)
	_eq("a do 1 volta no 4", vc.battle_setup()["potions"], 1)
	vc.win("C", 100.0, 0)
	vc.win("C", 90.0, 1)
	var fr := vc.win("C", 50.0, 0)
	_eq("chefe: fogueira", fr["bonfire"], true)
	_eq("fogueira enche tudo", vc.battle_setup()["potions"], 2)
	_eq("fogueira: vida cheia", vc.battle_setup()["start_hp"], float(vc.progression.stats()["hp"]))
	var fv := Campaign.new()
	fv.progression.cards.append("fonte_viva")
	fv.win("C", 400.0, 2)
	_eq("Fonte Viva: 0 no 2", fv.battle_setup()["potions"], 0)
	fv.win("C", 400.0, 0)
	_eq("Fonte Viva: volta no 3", fv.battle_setup()["potions"], 2)
	var cc := Campaign.new()
	var got_cards: Array = []
	while not cc.finished():
		var bpos := cc.battle_in_stage()
		if cc.win("S")["card_granted"]:
			got_cards.append(bpos)
	_eq("cartas nos estágios 1 e 4", got_cards, [1, 4, 1, 4, 1, 4])
	var dc := Campaign.new()
	dc.win("A")
	dc.lose()
	_eq("rejogar não dá outra carta", dc.win("A")["card_granted"], false)
	var vb := Battle.new(GameConfig.enemy_by_id("s1_mob1"), Stats.compute({}, 0), SeededRng.new(1), {}, false, 120.0, 1)
	_eq("battle começa com a vida e as poções do setup", [vb.player["hp"], vb.player["potions"]], [120.0, 1])
	# crítico
	var cs := Stats.compute({}, 0)
	cs["crit"] = 100.0
	var crb := Battle.new(GameConfig.enemy_by_id("s1_mob1"), cs, SeededRng.new(1))
	crb.enemy["timer"] = 1e9
	crb.shoot()
	var crit_hit := {}
	for i in range(60):
		for e in crb.update(1.0 / 60.0):
			if e["type"] == "enemyHit":
				crit_hit = e
	_eq("crítico dobra o dano", [crit_hit.get("crit"), crit_hit.get("damage")], [true, 70.0])
	_eq("crítico: máximo 65%", Stats.compute({"cri": 20}, 0)["crit"], 65.0)
	_eq("Olho do Falcão: teto 75%", Stats.compute({"cri": 20}, 0, Cartas.combine_mods(["olho_falcao"]))["crit"], 75.0)
	_eq("Ponta Serrilhada: triplo", Stats.compute({}, 0, Cartas.combine_mods(["ponta_serrilhada"]))["crit_mult"], 3.0)
	# mira: pedras e disparos no lugar do jogador
	var mb := Battle.new(GameConfig.enemy_by_id("s1_mob1"), Stats.compute({}, 0), SeededRng.new(1))
	var oh := mb.spawn_hazard({"kind": "orb", "track": true, "offset": 0.2})
	_eq("pedra mira no jogador", is_equal_approx(oh["angle"], mb.player["angle"] + 0.2), true)

	# ritmo: mob começa padrões bem mais seguido que o chefe
	var counts := {}
	for id in ["s1_mob1", "s1_boss"]:
		var pb := Battle.new(GameConfig.enemy_by_id(id), Stats.compute({}, 0), SeededRng.new(9))
		pb.player["perfect_guard"] = 1e9
		pb.player["hp"] = 1e9
		var n := 0
		for i in range(1800):
			for e in pb.update(1.0 / 60.0):
				if e["type"] == "combo":
					n += 1
		counts[id] = n
	_eq("ritmo mob 6-13", counts["s1_mob1"] >= 6 and counts["s1_mob1"] <= 13, true)
	_eq("chefe mais lento", counts["s1_boss"] < counts["s1_mob1"], true)

	# Propostas do relatório (13/12/2026)
	for vg in [0, 6]:
		var sb := Battle.new(GameConfig.enemy_by_id("s1_boss"), Stats.compute({"vig": vg}, 0), SeededRng.new(7))
		sb.enemy["timer"] = 1e9
		var mx: float = sb.player["max_stamina"]
		sb.roll(1)
		_eq("rolar custa 150 (vig %d)" % vg, sb.player["stamina"], mx - 150.0)
	for case in [["s1_mob1", 0, "beam", 105], ["s1_mob1", 5, "beam", 90], ["s1_boss", 0, "beam", 160], ["s2_mob4", 8, "sweep", 125]]:
		var tb := Battle.new(GameConfig.enemy_by_id(case[0]), Stats.compute({}, 0), SeededRng.new(7))
		tb.enemy["timer"] = 1e9
		tb.enemy["last_combo"] = case[1]
		tb.enemy["signature"] = true
		if case[2] == "beam":
			tb.spawn_hazard({"kind": "beam", "angle": tb.player["angle"], "width": 0.3})
		else:
			tb.spawn_hazard({"kind": "sweep", "dir": 1})
		var got := 0
		for i in range(150):
			for e in tb.update(1.0 / 60.0):
				if e["type"] == "playerHit" and got == 0:
					got = int(e["damage"])
		_eq("faixa %s %s" % [case[0], case[2]], got, case[3])
	_eq("teto da velocidade 2,0", Stats.compute({"dex": 25}, 0)["aps"], 2.0)

	# --- imunidade depois do PERFEITO (14/12, estilo Dark Souls) ---
	var pg := Battle.new(GameConfig.enemy_by_id(Campaign.new().order[0]), Stats.compute({}, 0), SeededRng.new(3))
	pg.enemy["timer"] = 1e9
	pg.spawn_hazard({"kind": "beam", "angle": pg.player["angle"] + 0.3, "width": 0.5})
	var gev := []
	for i in range(33): pg.update(1.0 / 60.0)
	pg.roll(1)
	for i in range(12): gev.append_array(pg.update(1.0 / 60.0))
	_eq("guarda: houve PERFEITO", gev.any(func(e): return e["type"] == "perfect"), true)
	pg.spawn_hazard({"kind": "beam", "angle": pg.player["angle"], "width": 0.5, "telegraph": 0.01})
	gev = []
	for i in range(12): gev.append_array(pg.update(1.0 / 60.0))
	_eq("guarda: 2º golpe colado não acerta", gev.any(func(e): return e["type"] == "playerHit"), false)
	for i in range(18): pg.update(1.0 / 60.0)
	pg.spawn_hazard({"kind": "beam", "angle": pg.player["angle"], "width": 0.5, "telegraph": 0.01})
	gev = []
	for i in range(12): gev.append_array(pg.update(1.0 / 60.0))
	_eq("guarda: depois de 0,5 s acerta", gev.any(func(e): return e["type"] == "playerHit"), true)

	_test_no_hit_immunity()
	_test_jump_only()

	_test_damage_table()
	_test_card_levels()
	_test_stun()
	_test_hand_limit()
	_test_ng_plus_growth()

	# vida dos 18 inimigos (22/12/2026)
	var hps: Array = GameConfig.enemies().map(func(e): return roundi(e["hp"]))
	_eq("vida dos inimigos", hps, [300, 400, 300, 350, 400, 1500, 480, 600, 540, 480, 600, 2520, 675, 810, 743, 675, 810, 3645])
	# vencer no meio do gole devolve a poção
	var gulp_b := Battle.new(GameConfig.enemy_by_id("s1_mob1"), Stats.compute({}, 0), SeededRng.new(1), {}, false, 200.0, 2)
	gulp_b.enemy["timer"] = 1e9
	gulp_b.shoot()
	for i in range(27):
		gulp_b.update(1.0 / 60.0)
	gulp_b.drink()
	gulp_b.enemy["hp"] = 1.0
	for i in range(30):
		gulp_b.update(1.0 / 60.0)
	_eq("vitória no gole devolve a poção", [gulp_b.state, gulp_b.player["potions"], gulp_b.player["potions_used"], gulp_b.player["hp"]], ["win", 2, 0, 200.0])

	# --- save (14/12) ---
	var sc := Campaign.new()
	sc.index = 4
	sc.revive_used = true
	var sp := sc.progression
	sp.xp_centi = 12345
	sp.level = 5
	for k in sp.points:
		sp.points[k] = 1
	sp.points["dex"] = 3
	sp.unspent_points = 2
	sp.cards = ["ponta_afiada", "escudo_cinzas"]
	sp.pending_cards = 1
	sp.card_offer = ["treino", "carrasco", "sangue_poder"]
	sp.grades = {"s1_mob1": "S", "s1_mob2": "A"}
	sc.hp = 210.5
	sc.potion_cd = [0, 2]
	var fb := Battle.new(sc.current_enemy(), sp.stats(), SeededRng.new(3))
	fb.player["hp"] = 200.0
	fb.drink()  # gole pela metade: a poção não se perde
	sc.fight = fb.snapshot()
	_eq("luta salva: gole interrompido devolve a poção", [fb.player["potions"], sc.fight["potions"], sc.fight["potions_used"]], [1, 2, 0])
	# passa por JSON de verdade (números viram float)
	var parsed: Variant = JSON.parse_string(SaveGame.to_json(sc))
	var lc: Campaign = SaveGame.from_dict(parsed)
	_eq("save: carregou", lc != null, true)
	_eq("save: índice", lc.index, 4)
	var saved_fight := Battle.new(sc.current_enemy(), sp.stats(), SeededRng.new(3))
	saved_fight.restore(lc.fight)
	_eq("save: luta em andamento igual", saved_fight.snapshot(), sc.fight)
	_eq("save: poções são int", typeof(saved_fight.player["potions"]), TYPE_INT)
	_eq("save: brasa usada", lc.revive_used, true)
	_eq("save: vida e frasco", [lc.hp, lc.potion_cd], [210.5, [0, 2]])
	_eq("save: progressão igual", JSON.stringify(lc.progression.snapshot()), JSON.stringify(sp.snapshot()))
	_eq("save: nível é int", typeof(lc.progression.level), TYPE_INT)
	_eq("save: stats iguais", lc.progression.stats(), sp.stats())
	var junk: Campaign = SaveGame.from_dict({"version": 2, "index": 2, "progression": {"grades": {"s1_mob1": "S", "s1_mob2": "Z", "nao_existe": "A"}, "cards": ["treino", "nao_existe"]}})
	_eq("save: notas inválidas descartadas", junk.progression.grades, {"s1_mob1": "S"})
	_eq("save antigo (versão 1) recomeça", SaveGame.from_dict({"version": 1, "index": 3, "progression": {}}), null)
	_eq("save: carta inexistente descartada", junk.progression.cards, ["treino"])
	var zerado := Campaign.new()
	zerado.progression.level = 12
	zerado.index = zerado.order.size()
	var zv: Campaign = SaveGame.from_dict(JSON.parse_string(JSON.stringify(SaveGame.to_dict(zerado))))
	_eq("save de campanha zerada vira NG+ (mantém o nível)", [zv.cycle, zv.index, zv.progression.level], [1, 0, 12])

	# ---- NG+ (20/12/2026, Jeito 2; espelha tests/campaign.test.js) ----
	var ng := Campaign.new()
	while not ng.finished():
		ng.win("S")
	var ng_level := ng.progression.level
	var ng_xp := ng.progression.xp_centi
	ng.progression.cards.append("treino")
	ng.start_new_game_plus()
	_eq("NG+: ciclo 1, volta ao mob 1", [ng.cycle, ng.current_enemy()["id"]], [1, "s1_mob1"])
	_eq("NG+: mantém nível e cartas", [ng.progression.level, ng.progression.cards], [ng_level, ["treino"]])
	_eq("NG+: maestria zera", ng.progression.average_mastery(), 0.0)
	_eq("NG+: vida cheia", ng.battle_setup()["start_hp"], float(ng.progression.stats()["hp"]))
	var ngf := Campaign.ng_plus_factors(0, ng.progression.level, ng.cycle)
	var ngbase: Dictionary = GameConfig.enemy_by_id("s1_mob1")
	_eq("NG+: vida do inimigo", absf(float(ng.current_enemy()["hp"]) - float(ngbase["hp"]) * ngf["hp"]) < 1e-6, true)
	_eq("NG+: dano do inimigo", absf(float(ng.current_enemy()["damage"]["5:beam"]) - float(ngbase["damage"]["5:beam"]) * ngf["damage"]) < 1e-6, true)
	var ng_hp_before: float = ng.current_enemy()["hp"]
	ng.progression.points["str"] += 10
	_eq("NG+: a build não muda o inimigo", ng.current_enemy()["hp"], ng_hp_before)
	var ngr := ng.win("C")
	_eq("NG+: XP e carta do ciclo de novo", [ngr["first_victory"], ngr["card_granted"], ng.progression.xp_centi > ng_xp], [true, true, true])
	var lvs := Campaign.expected_levels()
	_eq("NG+: níveis esperados (igual ao JS)", lvs, [1, 1, 2, 3, 4, 5, 6, 7, 8, 9, 9, 10, 12, 12, 13, 14, 15, 15])
	for ni in [0, 5, 17]:
		var nf := Campaign.ng_plus_factors(ni, lvs[ni])
		var want_hp: float = GameConfig.NG_HP[0] * GameConfig.NG_STAGE_HP[ni / 6 + 1]
		var want_dmg: float = GameConfig.NG_DAMAGE[0] * GameConfig.NG_STAGE_DAMAGE[ni / 6 + 1]
		_eq("NG+: no nível esperado, só as constantes (%d)" % ni, absf(nf["hp"] - want_hp) < 1e-9 and absf(nf["damage"] - want_dmg) < 1e-9, true)
	_eq("save: versão errada", SaveGame.from_dict({"version": 99, "index": 0, "progression": {}}), null)
	_eq("save: sem progressão", SaveGame.from_dict({"version": 2, "index": 0}), null)
	var tpath := "user://teste_save.json"
	_eq("save: grava", SaveGame.save(sc, tpath), true)
	_eq("save: grava de novo (sobrescreve)", SaveGame.save(sc, tpath), true)
	var fc := SaveGame.load_campaign(tpath)
	_eq("save: lê do disco", fc != null and fc.index == 4, true)
	var bad := FileAccess.open(tpath, FileAccess.WRITE)
	bad.store_string("{lixo")
	bad.close()
	_eq("save: corrompido vira null", SaveGame.load_campaign(tpath), null)
	SaveGame.erase(tpath)
	_eq("save: apagado", SaveGame.exists(tpath), false)
	_eq("save: sem arquivo vira null", SaveGame.load_campaign(tpath), null)

	print("\n%d verificações, %d falhas" % [checks, failures])
	quit(1 if failures > 0 else 0)
