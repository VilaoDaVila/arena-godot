extends SceneTree
## Testes de sair e continuar a luta (23/12/2026): nada recomeça, nem o golpe do inimigo, nem o arco, nem a fúria;
## e a contagem "3, 2, 1" antes de a luta voltar.
## Rodar:  godot --headless --path . --script res://tests/continue_tests.gd

const DT := 1.0 / 60.0
const START := Vector2(180, 420)
const PATH := "user://teste_continuar.json"

var failures := 0
var checks := 0
var main: Node

func _initialize() -> void:
	_run()

func _eq(label: String, got, want) -> void:
	checks += 1
	if got != want:
		failures += 1
		printerr("FALHOU %s: obtido=%s esperado=%s" % [label, str(got).left(160), str(want).left(160)])

## Igual, com folga para o último dígito: ler o JSON do Godot pode errar 1 bit do float.
func _close(a: Variant, b: Variant) -> bool:
	if a is Dictionary and b is Dictionary:
		return a.size() == b.size() and a.keys().all(func(k): return b.has(k) and _close(a[k], b[k]))
	if a is Array and b is Array:
		return a.size() == b.size() and range(a.size()).all(func(i): return _close(a[i], b[i]))
	if a is float and b is float:
		return absf(a - b) < 1e-9
	return typeof(a) == typeof(b) and a == b

## Diferenças entre duas lutas, para a mensagem de erro.
func _diff(a: Battle, b: Battle) -> Array:
	var out: Array = []
	for part in ["player", "enemy"]:
		var x: Dictionary = a.get(part)
		var y: Dictionary = b.get(part)
		for k in y:
			if not x.has(k) or not _close(x[k], y[k]):
				out.append("%s.%s: %s x %s" % [part, k, x.get(k), y[k]])
	for part in ["state", "hazards", "arrows"]:
		if not _close(a.get(part), b.get(part)):
			out.append("%s: %s x %s" % [part, a.get(part), b.get(part)])
	return out

# ---------- só as regras (Battle + SaveGame) ----------
func _battle(id: String = "s1_boss", card_mods: Dictionary = {}) -> Battle:
	var b := Battle.new(GameConfig.enemy_by_id(id), Progression.new().stats(), SeededRng.new(7), card_mods)
	b.enemy["timer"] += 0.005  # fora do limite exato de um quadro, onde o último bit do float decidiria
	return b

## Salva no disco, lê de volta e continua numa luta nova (o sorteio segue do mesmo ponto, para comparar).
func _reload(b: Battle, card_mods: Dictionary = {}) -> Battle:
	var c := Campaign.new()
	c.fight = b.snapshot()
	SaveGame.save(c, PATH)
	var fight: Dictionary = SaveGame.load_campaign(PATH).fight
	var before := fight.duplicate(true)
	var r := Battle.new(b.enemy_def, b.stats, SeededRng.new(1), card_mods)
	r.restore(fight)
	r.rng._a = b.rng._a
	var probe := Battle.new(b.enemy_def, b.stats, SeededRng.new(1), card_mods)
	probe.restore(fight)
	for i in range(60):
		probe.update(DT)
	_eq("continuar não muda o save", fight, before)
	return r

func _state(b: Battle) -> Array:
	return [b.state, b.player, b.enemy, b.hazards, b.arrows]

func _step(b: Battle, seconds: float) -> void:
	for i in range(roundi(seconds / DT)):
		b.update(DT)

## A luta que saiu e voltou segue quadro a quadro igual à que não saiu.
func _same(label: String, b: Battle, card_mods: Dictionary = {}, seconds: float = 6.0) -> void:
	var r := _reload(b, card_mods)
	_eq(label + ": estado", _diff(r, b), [])
	_eq(label + ": tipos", [typeof(r.enemy["last_combo"]), typeof(r.player["roll_dir"]), typeof(r.player["shots_fired"])], [TYPE_INT, TYPE_INT, TYPE_INT])
	for i in range(roundi(seconds / DT)):
		if i % 40 == 20:
			b.shoot()
			r.shoot()
		var ev := b.update(DT)
		var ev2 := r.update(DT)
		if not _close(ev, ev2) or not _diff(r, b).is_empty():
			_eq("%s: igual no quadro %d" % [label, i], [ev2, _diff(r, b)], [ev, []])
			return
	_eq(label + ": segue igual", _diff(r, b), [])

func _test_phases() -> void:
	var b := _battle()
	_step(b, 1.0)
	_same("esperando", b)

	for id in ["s1_boss", "s2_boss", "s3_boss", "s1_mob3", "s1_mob4", "s3_mob5"]:
		b = _battle(id)
		while b.enemy["mode"] != "combo" or b.enemy["steps"].is_empty():
			b.update(DT)
		_step(b, 0.2)
		_same("no meio do padrão (%s)" % id, b)

	for id in ["s1_boss", "s1_mob1"]:
		b = _battle(id)
		var limite: float = b.enemy["max_hp"] * GameConfig.STUN_DAMAGE_PERCENT[b.enemy_def.get("kind", "boss")] / 100.0
		b.enemy["stun_hits"] = [[0.5, limite * 0.65]]
		_step(b, 0.3)
		_eq("abaixo do limite (%s)" % id, b.enemy["mode"] == "recover", false)
		_same("dano recente contando para atordoar (%s)" % id, b)
		b.enemy["stun_hits"] = [[0.0, limite * 1.3]]
		_step(b, 0.3)
		_eq("atordoado (%s)" % id, b.enemy["mode"], "recover")
		_same("atordoado (%s)" % id, b)
		b = _battle(id)
		b.enemy["stun_cd"] = 3.0
		_step(b, 0.3)
		_same("na recarga do atordoamento (%s)" % id, b)

	for kind in ["beam", "orb", "ring", "gapring", "sweep"]:
		b = _battle()
		b.enemy["timer"] = 1e6
		b.spawn_hazard({"kind": kind, "track": true, "width": 0.3, "gap": 0.2, "gap_width": 0.45, "dir": -1})
		_step(b, GameConfig.TELEGRAPH[kind] + 0.05)
		_same("golpe no ar (%s)" % kind, b)

	# logo depois do golpe: o mesmo feixe, ainda aceso, não acerta outra vez
	b = _battle()
	b.enemy["timer"] = 1e6
	b.spawn_hazard({"kind": "beam", "track": true, "width": 0.3})
	while b.player["hits_taken"] == 0:
		b.update(DT)
	b.hazards[0]["shook"] = true  # marca de main.gd
	var r := _reload(b)
	_eq("marca do tremor volta", r.hazards[0].get("shook"), true)
	_step(r, 1.0)
	_eq("depois do golpe: não toma o mesmo golpe 2x", r.player["hits_taken"], 1)
	_same("depois do golpe", b)

	b = _battle()
	b.roll(-1)
	_step(b, 0.1)
	_same("rolando", b)

	# PERFEITO: a imunidade curta continua
	b = _battle("s1_boss", {"counter_bonus": 35.0})
	b.enemy["timer"] = 1e6
	b.spawn_hazard({"kind": "beam", "track": true, "width": 1.5})
	_step(b, 0.65)
	b.roll(1)
	while b.player["perfects"] == 0:
		b.update(DT)
	_eq("contra-ataque armado", b.player["counter"], true)
	_same("depois do PERFEITO", b, {"counter_bonus": 35.0})

	# sair no alto do pulo, com o anel passando por baixo
	b = _battle()
	b.enemy["timer"] = 1e6
	b.spawn_hazard({"kind": "ring"})
	while b.hazards[0]["age"] < b.hazards[0]["telegraph"] + 0.2:
		b.update(DT)
	b.jump()
	_step(b, 0.2)
	r = _reload(b)
	_step(r, 1.0)
	_eq("pulo sobre o anel: não toma dano", r.player["hits_taken"], 0)
	_same("pulando", b)

	# flecha no ar, com a Flecha Dupla
	b = _battle("s1_boss", {"double_shot": 1.0})
	b.shoot()
	_step(b, 0.3)
	_eq("duas flechas no ar", b.arrows.size(), 2)
	_same("flecha no ar", b, {"double_shot": 1.0})
	# e o disparo que ainda não saiu
	b = _battle()
	b.shoot()
	_step(b, 0.1)
	_same("puxando o arco", b)

	# recarga do arco
	b = _battle()
	b.shoot()
	_step(b, 0.5)
	r = _reload(b)
	_eq("recarga do arco continua", [r.player["shoot_cd"] > 0.5, _close(r.player["shoot_cd"], b.player["shoot_cd"])], [true, true])
	_eq("não atira antes da hora", r.shoot(), false)

	# a luta que segue não muda o que foi salvo na memória
	b = _battle("s3_boss")
	while b.hazards.is_empty():
		b.update(DT)
	var snap := b.snapshot()
	var copy := snap.duplicate(true)
	_step(b, 1.5)
	_eq("salvar é uma cópia", snap, copy)

func _test_fury() -> void:
	var b := _battle()
	b.enemy["hp"] = b.enemy["max_hp"] * 0.49
	b.update(DT)
	b.enemy["hp"] = b.enemy["max_hp"] * 0.52  # curou-se
	_eq("fúria continua com 52%", _reload(b).enemy["fury"], true)
	b = _battle()
	b.enemy["hp"] = b.enemy["max_hp"] * 0.52
	_eq("sem fúria com 52%", _reload(b).enemy["fury"], false)

func _test_old_and_broken() -> void:
	var old := {"enemy_hp": 700.0, "hp": 200.0, "stamina": 50.0, "potions": 1.0, "potions_used": 1.0,
		"hits_taken": 2.0, "perfects": 1.0, "shield": 0.0, "revived": false}
	var b := _battle()
	b.restore(old)
	var fresh := _battle()
	fresh.enemy["hp"] = 700.0
	fresh.enemy["fury"] = true  # 700 de 1500
	fresh.player.merge({"hp": 200.0, "stamina": 50.0, "potions": 1, "potions_used": 1, "hits_taken": 2, "perfects": 1}, true)
	_eq("save antigo: como antes", _state(b), _state(fresh))
	_step(b, 5.0)

	# qualquer lixo em qualquer campo: a luta abre e anda (um erro de script pararia o teste antes do fim)
	var good := _battle("s3_boss", {"double_shot": 1.0})
	good.shoot()
	while good.enemy["steps"].is_empty() or good.hazards.is_empty():
		good.update(DT)
	good.arrows.append({"t": 0.2, "angle": 1.0, "done": false, "mult": 1.0})
	var snap := good.snapshot()
	var bad := [null, "x", [], {}, -5.0, 1e300, INF, NAN, true, [null, 3.0, "a", {}, {"kind": "nada"}, {"kind": "beam"}, {"kind": 3.0}]]
	var opened := 0
	var total := 0
	for v in bad:
		for path in _paths(snap):
			var s := snap.duplicate(true)
			_put(s, path, v)
			var t := _battle("s3_boss")
			t.restore(s)
			_step(t, 0.5)
			total += 1
			if is_finite(t.player["hp"]) and is_finite(t.player["angle"]) and is_finite(t.enemy["hp"]) and t.enemy["last_combo"] is int:
				opened += 1
	_eq("save malformado abre", [total > 300, opened], [true, total])
	b = _battle()
	b.restore({"hazards": [{"kind": "sweep", "age": 0.0, "telegraph": 0.0, "start": 1.0, "dir": -1.0}, {"kind": "gapring", "age": 0.0, "telegraph": 1.0}]})
	_eq("golpe incompleto é descartado", [b.hazards.size(), b.hazards[0]["dir"], b.hazards[0]["telegraph"] > 0.0], [1, -1, true])

func _paths(v: Variant, base: Array = []) -> Array:
	var out: Array = []
	var keys: Array = v.keys() if v is Dictionary else (range(v.size()) if v is Array else [])
	for k in keys:
		out.append(base + [k])
		out.append_array(_paths(v[k], base + [k]))
	return out

func _put(root_dict: Dictionary, path: Array, v: Variant) -> void:
	var at: Variant = root_dict
	for k in path.slice(0, -1):
		at = at[k]
	at[path[-1]] = v

# ---------- o jogo (main.tscn) ----------
func _send(e: InputEvent) -> void:
	if not e is InputEventKey:
		e.position = root.get_final_transform() * e.position
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _touch(pressed: bool, pos: Vector2) -> void:
	var e := InputEventScreenTouch.new()
	e.pressed = pressed
	e.position = pos
	_send(e)

func _drag(pos: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.position = pos
	_send(e)

func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	_send(e)

func _frames(seconds: float) -> void:
	for i in range(roundi(seconds / DT)):
		main._process(DT)

func _count() -> float:
	var c: Variant = main.get("countdown")
	return c if c != null else 0.0

func _wait_countdown() -> void:
	while _count() > 0.0:
		main._process(DT)

func _new_fight(index: int = 0) -> Battle:
	main._set_paused(false)
	main.campaign = Campaign.new()
	main.campaign.index = index
	main._new_battle()
	main.state = "title"
	main._ptr.clear()
	main.hitstop = 0.0
	main.menu.start_requested.emit()
	return main.view.battle

func _leave_and_continue(reopen: bool = false) -> void:
	main._set_paused(true)
	main.menu.title_requested.emit()
	if reopen:
		main.campaign = SaveGame.load_campaign(main.save_path)
	main.menu.start_requested.emit()
	_wait_countdown()

func _test_cheat() -> void:
	# sair e voltar antes de cada golpe: o primeiro ataque sai na mesma hora
	for reopen in [false, true]:
		_new_fight(17)
		var fought := 0.0
		while main.view.battle.enemy["mode"] == "idle" and fought < 6.0:
			for i in range(30):
				if main.view.battle.enemy["mode"] == "idle":
					main._process(DT)
					fought += DT
			if main.view.battle.enemy["mode"] == "idle":
				_leave_and_continue(reopen)
		_eq("1º golpe não atrasa (reabrindo=%s)" % reopen, absf(fought - GameConfig.START_DELAY) < 0.05, true)
	# a trapaça inteira: nível 1 contra o último chefe, sempre saindo antes do golpe
	_new_fight(17)
	for turn in range(400):
		for i in range(80):
			main.view.battle.shoot()
			main._process(DT)
			if main.state != "play":
				break
		if main.state != "play":
			break
		_leave_and_continue()
	_eq("trapaça: não vence mais sem ser atingido", [main.state, main.view.battle.player["hits_taken"] > 0], ["dead", true])

func _test_title() -> void:
	var b := _new_fight(17)
	b.spawn_hazard({"kind": "beam", "angle": 5.0, "width": 0.3})
	b.enemy["timer"] = 1e6
	b.shoot()
	_frames(0.3)
	var before := _state(b).duplicate(true)
	main._set_paused(true)
	var saved: Dictionary = main.campaign.fight.duplicate(true)
	main.menu.title_requested.emit()
	_eq("título: sem golpes nem flechas no fundo", [main.view.battle.hazards, main.view.battle.arrows], [[], []])
	_frames(2.0)
	_eq("título: o save não muda", main.campaign.fight, saved)
	main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_eq("título: sair do app não muda o save", SaveGame.load_campaign(main.save_path).fight, JSON.parse_string(JSON.stringify(saved, "", true, true)))
	main.menu.start_requested.emit()
	_eq("CONTINUAR: luta inteira de volta", _state(main.view.battle), before)
	# jogo aberto com luta salva: o primeiro título também não mostra golpes
	var c := SaveGame.load_campaign(main.save_path)
	SaveGame.save(c)
	var again: Node = load("res://scenes/main.tscn").instantiate()
	again.save_path = main.save_path
	root.add_child(again)
	_eq("abrir o jogo: fundo sem golpes", [again.state, again.view.battle.hazards, again.view.battle.arrows, again.campaign.fight.get("hazards", []).size()], ["title", [], [], 1])
	again.free()
	SaveGame.erase()

func _test_countdown() -> void:
	var b := _new_fight()
	_eq("luta nova: sem contagem", _count(), 0.0)
	b.player["hp"] = 300.0
	_frames(0.5)
	main._set_paused(true)
	main.menu.resume_requested.emit()
	_eq("sair da pausa: conta", [_count() > 2.5, main.paused], [true, false])
	var before := _state(b).duplicate(true)
	# nenhum comando entra
	_touch(true, START)
	_touch(false, START)
	for d in [Vector2(-60, 0), Vector2(0, -60), Vector2(0, 60)]:
		_touch(true, START)
		_drag(START + d)
		_touch(false, START + d)
	for k in [KEY_W, KEY_SPACE, KEY_LEFT, KEY_Q]:
		_key(k)
	_frames(1.0)
	_eq("contagem: luta parada", _state(b), before)
	_eq("contagem: nada guardado", b.buffer.is_empty(), true)
	_eq("contagem: número na tela", main.view.get("countdown") != null and ceili(main.view.countdown) in [2, 3], true)
	main._update_menu()
	_eq("contagem: botão de pausa visível", main.menu.pause_button.visible, true)
	# salvar no meio da contagem não muda a luta
	main._save_fight()
	_eq("contagem: luta salva igual", main.campaign.fight, b.snapshot())
	# pausar cancela, e sair de novo recomeça do 3
	_key(KEY_ESCAPE)
	_eq("Esc na contagem: pausa", [main.paused, _count()], [true, 0.0])
	_frames(1.0)
	_key(KEY_ESCAPE)
	_eq("Esc na pausa: conta do 3", [main.paused, _count()], [false, 3.0])
	_frames(0.5)
	main.menu.pause_requested.emit()
	_eq("botão de pausa na contagem", [main.paused, _count()], [true, 0.0])
	_key(KEY_P)
	# gesto que começou na contagem e termina depois dela
	_touch(true, START)
	_wait_countdown()
	_eq("contagem: luta parada até o fim", _state(b), before)
	_drag(START + Vector2(-60, 0))
	_touch(false, START + Vector2(-60, 0))
	_eq("gesto da contagem não vale", [b.player["shoot_t"], b.player["rolling"], b.buffer.is_empty()], [0.0, false, true])
	_touch(true, START)
	_touch(false, START)
	_eq("depois da contagem o toque atira", b.player["shoot_t"] > 0.0, true)
	# dedo na tela desde antes da pausa
	b = _new_fight()
	_touch(true, START)
	main._set_paused(true)
	main.menu.resume_requested.emit()
	_wait_countdown()
	_touch(false, START)
	_eq("dedo de antes da pausa não atira", b.player["shoot_t"], 0.0)
	# CONTINUAR no título conta; MENU INICIAL e fim da luta não
	main._set_paused(true)
	main.menu.title_requested.emit()
	_eq("título: sem contagem", [main.state, _count()], ["title", 0.0])
	main.menu.start_requested.emit()
	_eq("CONTINUAR: conta do 3", [main.state, _count()], ["play", 3.0])
	_wait_countdown()
	b = main.view.battle
	b.enemy["timer"] = 1e6
	b.enemy["hp"] = 1.0
	b.shoot()
	_frames(1.5)
	_eq("vitória: sem contagem", [main.state, _count()], ["win", 0.0])

func _run() -> void:
	_test_phases()
	_test_fury()
	_test_old_and_broken()
	SaveGame.erase()
	main = load("res://scenes/main.tscn").instantiate()
	main.save_path = PATH
	root.add_child(main)
	await process_frame
	await process_frame
	main.set_process(false)  # o teste avança a luta sozinho
	_test_cheat()
	_test_title()
	_test_countdown()
	SaveGame.erase(PATH)

	print("\n%d verificações, %d falhas" % [checks, failures])
	quit(1 if failures > 0 else 0)
