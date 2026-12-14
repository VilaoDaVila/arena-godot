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

	# dano dos mobs: faixa "normal" do chefe vira "common" do mob
	for pair in [["s1_mob1", 50], ["s2_mob3", 70], ["s3_mob5", 90]]:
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
		bt.player["invulnerable"] = 1e9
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

	# vampirismo do mob 4: 60% de 50
	var v := Battle.new(GameConfig.enemy_by_id("s1_mob4"), Stats.compute({}, 0), SeededRng.new(7))
	v.enemy["timer"] = 1e9
	v.enemy["hp"] = 100.0
	v.spawn_hazard({"kind": "beam", "angle": v.player["angle"], "width": 0.3})
	var healed := 0.0
	for i in range(72):
		for e in v.update(1.0 / 60.0):
			if e["type"] == "enemyHeal":
				healed += e["amount"]
	_eq("vampirismo", healed, 30.0)
	_eq("hp após vampirismo", v.enemy["hp"], 130.0)

	# regeneração do mob 2: 6% de 400 ao terminar um padrão; chefe não cura
	for pair in [["s1_mob2", true], ["s1_boss", false]]:
		var r2 := Battle.new(GameConfig.enemy_by_id(pair[0]), Stats.compute({}, 0), SeededRng.new(5))
		r2.player["invulnerable"] = 1e9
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
	for gc in [[0, 0, "S"], [1, 0, "A"], [0, 1, "A"], [3, 0, "B"], [2, 1, "B"], [5, 0, "C"], [1, 2, "C"]]:
		_eq("nota %d golpes %d poções" % [gc[0], gc[1]], Campaign.grade_for(gc[0], gc[1]), gc[2])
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
	# níveis: pares dão 2 pontos, ímpares 3/5/7/9 dão carta
	var lp := Progression.new()
	for e in GameConfig.enemies():
		lp.award_victory(e["id"], "S")
	_eq("pontos no nível 10", lp.unspent_points, 10)
	_eq("cartas no nível 10", lp.pending_cards, 4)

	# ritmo: mob começa padrões bem mais seguido que o chefe
	var counts := {}
	for id in ["s1_mob1", "s1_boss"]:
		var pb := Battle.new(GameConfig.enemy_by_id(id), Stats.compute({}, 0), SeededRng.new(9))
		pb.player["invulnerable"] = 1e9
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
	for case in [["s1_mob1", false, "beam", 50], ["s1_mob1", true, "beam", 80], ["s1_boss", true, "beam", 100], ["s2_mob1", false, "sweep", 130]]:
		var tb := Battle.new(GameConfig.enemy_by_id(case[0]), Stats.compute({}, 0), SeededRng.new(7))
		tb.enemy["timer"] = 1e9
		tb.enemy["signature"] = case[1]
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
	_eq("teto da velocidade 1,5", Stats.compute({"dex": 9}, 0)["aps"], 1.5)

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

	var ib := Battle.new(GameConfig.enemy_by_id(Campaign.new().order[0]), Stats.compute({}, 0), SeededRng.new(3))
	ib.enemy["timer"] = 1e9
	ib.player["invulnerable"] = 1.0
	ib.spawn_hazard({"kind": "beam", "angle": ib.player["angle"] + 0.3, "width": 0.5})
	for i in range(33): ib.update(1.0 / 60.0)
	ib.roll(1)
	var iev := []
	for i in range(18): iev.append_array(ib.update(1.0 / 60.0))
	_eq("sem PERFEITO piscando após dano", iev.any(func(e): return e["type"] == "perfect" or e["type"] == "playerHit"), false)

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
	sp.round_grades = ["S", "A"]
	# passa por JSON de verdade (números viram float)
	var parsed: Variant = JSON.parse_string(JSON.stringify(SaveGame.to_dict(sc)))
	var lc: Campaign = SaveGame.from_dict(parsed)
	_eq("save: carregou", lc != null, true)
	_eq("save: índice", lc.index, 4)
	_eq("save: brasa usada", lc.revive_used, true)
	_eq("save: progressão igual", JSON.stringify(lc.progression.snapshot()), JSON.stringify(sp.snapshot()))
	_eq("save: nível é int", typeof(lc.progression.level), TYPE_INT)
	_eq("save: stats iguais", lc.progression.stats(), sp.stats())
	var junk: Campaign = SaveGame.from_dict({"version": 1, "index": 2, "progression": {"round_grades": ["S", "Z", 7], "cards": ["treino", "nao_existe"]}})
	_eq("save: notas inválidas descartadas", junk.progression.round_grades, ["S"])
	_eq("save: carta inexistente descartada", junk.progression.cards, ["treino"])
	_eq("save: versão errada", SaveGame.from_dict({"version": 99, "index": 0, "progression": {}}), null)
	_eq("save: sem progressão", SaveGame.from_dict({"version": 1, "index": 0}), null)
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
