extends SceneTree
## Testes do toque: um deslizar faz só uma ação, por mais longo que seja.
## Usa a cena principal e manda os eventos pelo Input, como o celular faz.
## Rodar:  godot --headless --path . --script res://tests/input_tests.gd

const START := Vector2(180, 420)

var failures := 0
var checks := 0
var main: Node

func _initialize() -> void:
	_run()

func _eq(label: String, got, want) -> void:
	checks += 1
	if got != want:
		failures += 1
		printerr("FALHOU %s: obtido=%s esperado=%s" % [label, str(got), str(want)])

func _send(e: InputEvent) -> void:
	e.position = root.get_final_transform() * e.position
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _touch(pressed: bool, pos: Vector2, index: int = 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.pressed = pressed
	e.position = pos
	_send(e)

func _drag(pos: Vector2, index: int = 0, relative: Vector2 = Vector2.ZERO) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = pos
	e.relative = relative
	_send(e)

func _new_fight() -> Battle:
	main._new_battle()
	main.state = "play"
	main._ptr.clear()
	return main.view.battle

func _advance(b: Battle, seconds: float) -> void:
	for i in range(roundi(seconds * 60.0)):
		b.update(1.0 / 60.0)

## Desliza em passos de 6 px, um por quadro, avançando a luta junto.
func _swipe(b: Battle, from: Vector2, delta: Vector2, index: int = 0) -> void:
	_touch(true, from, index)
	var steps := ceili(delta.length() / 6.0)
	for i in range(1, steps + 1):
		_drag(from + delta * (float(i) / steps), index)
		_advance(b, 1.0 / 60.0)
	_touch(false, from + delta, index)

## Quantas rolagens o jogador andou (positivo = deslizar para a esquerda).
func _rolls(b: Battle, start_angle: float) -> int:
	return roundi((b.player["angle"] - start_angle) / GameConfig.ROLL_DISTANCE)

func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()

## Pausa → MENU INICIAL → LUTAR, e a tela CARTAS aberta pela pausa e pelos atributos.
func _test_menus() -> void:
	var c := Campaign.new()
	c.index = 1
	c.hp = 321.0
	c.potion_cd = [2, 0]
	c.progression.cards = ["ponta_afiada", "ponta_afiada", "brasa_eterna", "sangue_poder", "couro_grosso", "carrasco", "olho_atento", "treino", "sanguessuga"]
	c.progression.unspent_points = 3
	main.campaign = c
	var menu: MenuUI = main.menu
	var b := _new_fight()
	b.player["hp"] = 10.0
	b.player["potions"] = 0
	b.player["potions_used"] = 1
	b.player["hits_taken"] = 3
	b.enemy["hp"] = 90.0
	c.use_revive()  # a Brasa foi gasta nesta luta
	main.hitstop = 0.5
	main._set_paused(true)
	main._update_menu()
	_eq("pausa aberta", [main.paused, menu.is_pause_open()], [true, true])
	menu.title_requested.emit()
	_eq("menu: título, sem pausa", [main.state, main.paused, menu.is_pause_open(), main.hitstop], ["title", false, false, 0.0])
	_eq("menu: campanha igual", [c.index, c.hp, c.potion_cd, c.revive_used], [1, 321.0, [2, 0], true])
	main._update_menu()
	_eq("menu: botões do título", [menu.start_button.visible, menu.pause_button.visible], [true, false])
	menu.start_requested.emit()
	var b2: Battle = main.view.battle
	_eq("continua de onde parou", [main.state, b2 != b, b2.player["hp"], b2.player["potions"], b2.enemy["hp"], b2.enemy["fury"]], ["play", true, 10.0, 0, 90.0, true])
	_eq("continua: nota e Brasa não zeram", [b2.player["potions_used"], b2.player["hits_taken"], b2.can_revive], [1, 3, false])

	# CARTAS pela pausa
	main._set_paused(true)
	menu._pause_attrs.pressed.emit()
	_eq("atributos pela pausa", [menu.is_points_open(), menu.is_owned_open()], [true, false])
	menu._points_cards.pressed.emit()
	_eq("cartas pela pausa", [menu.is_owned_open(), menu.blocks(START), menu._owned_box.get_child_count()], [true, true, 8])
	await process_frame
	await process_frame
	_touch(true, START)
	for i in range(1, 11):
		_drag(START + Vector2(0, -15 * i), 0, Vector2(0, -15))
		await process_frame
	_touch(false, START + Vector2(0, -150))
	_eq("cartas: arrastar rola a lista", menu._owned_scroll.scroll_vertical > 50, true)
	_key(KEY_ESCAPE)
	_eq("Esc volta para os atributos", [menu.is_owned_open(), menu.is_points_open()], [false, true])
	_key(KEY_ESCAPE)
	_eq("Esc volta para a pausa", [menu.is_points_open(), menu.is_owned_open(), menu.is_pause_open(), main.paused], [false, false, true, true])
	await _test_options()
	main._set_paused(false)

	# CARTAS pelos atributos: o rascunho de pontos continua
	main.state = "title"
	menu.open_points(c.progression, true)
	menu._change("vit", 1)
	menu._points_cards.pressed.emit()
	_eq("cartas pelos atributos", menu.is_owned_open(), true)
	menu.close_owned()
	_eq("volta com o rascunho", [menu.is_owned_open(), menu._points_panel.visible, menu._draft["vit"]], [false, true, 1])
	menu.close_points()
	c.progression.cards = []
	menu.open_owned(c.progression)
	_eq("sem cartas", [menu._owned_box.get_child_count(), menu._owned_sub.text.begins_with("Você ainda não")], [0, true])
	menu.close_owned()

## 24/12/2026: OPÇÕES na pausa. O volume muda na hora, com o dedo, e fica gravado fora do save.
func _test_options() -> void:
	var menu: MenuUI = main.menu
	main.opcoes.path = "user://teste_opcoes.cfg"
	main.opcoes.musica = Opcoes.PADRAO["musica"]
	main.opcoes.efeitos = Opcoes.PADRAO["efeitos"]
	menu._pause_options.pressed.emit()
	main._update_music()
	_eq("opções abertas", [menu.is_options_open(), menu.blocks(START), main.musica.ducked], [true, true, false])
	await process_frame
	await process_frame
	for key in ["musica", "efeitos"]:
		var s: HSlider = menu._vol[key]["slider"]
		var r := s.get_global_rect()
		main.sfx.historico.clear()
		_touch(true, r.get_center())
		_drag(Vector2(r.position.x + 1, r.get_center().y), 0, Vector2(-100, 0))
		_touch(false, Vector2(r.position.x + 1, r.get_center().y))
		_eq("arrastar até o começo deixa mudo: " + key, [main.opcoes.get(key), menu._vol[key]["valor"].text], [0.0, "Mudo"])
		_eq("amostra ao soltar: " + key, main.sfx.historico.has("golpe_aco_feixe"), key == "efeitos")
	_eq("mudo de verdade", [main.musica.volume_db, main.sfx.volume_db], [Opcoes.MUDO_DB, Opcoes.MUDO_DB])
	menu._vol["musica"]["slider"].value = 50.0
	_eq("um não mexe no outro", [main.opcoes.musica, main.opcoes.efeitos], [0.5, 0.0])
	# botões de ligar e desligar
	main.vibrou.clear()
	for key in ["som", "tremor", "numeros", "vibracao"]:
		var pos: Vector2 = menu._liga[key].get_global_rect().get_center()
		_touch(true, pos)
		_touch(false, pos)
		_eq("desliga: " + key, [main.opcoes.get(key), menu._liga[key].text], [false, "DESLIGADO"])
	_eq("som desligado: tudo mudo, volumes guardados", [main.musica.volume_db, main.sfx.volume_db, main.opcoes.musica], [Opcoes.MUDO_DB, Opcoes.MUDO_DB, 0.5])
	main.view.nums.clear()
	main._on_event({"type": "perfect"})
	main._num(10.0, "enemy")
	_eq("desligados: sem tremor, número nem vibração", [main.view.tremor, main.view.nums.size(), main.vibrou], [false, 0, []])
	var lido := Opcoes.new()
	lido.path = main.opcoes.path
	lido.carregar()
	_eq("desligados ficam gravados", [lido.som, lido.tremor, lido.numeros, lido.vibracao], [false, false, false, false])
	for key in ["som", "tremor", "numeros", "vibracao"]:
		menu._liga[key].pressed.emit()
	main._num(10.0, "enemy")
	_eq("ligar volta tudo", [main.musica.volume_db, main.view.tremor, main.view.nums.size()], [Opcoes.db(0.5), true, 1])
	_eq("ligar a vibração dá uma amostra", main.vibrou, [main.VIBRA_DANO])
	main._on_event({"type": "perfect"})
	_eq("PERFEITO vibra curto", main.vibrou, [main.VIBRA_DANO, main.VIBRA_PERFEITO])
	main.view.nums.clear()
	_key(KEY_ESCAPE)
	main._update_music()
	_eq("Esc fecha só as opções", [menu.is_options_open(), menu.is_pause_open(), main.musica.ducked], [false, true, true])
	SaveGame.erase(main.save_path)
	var o := Opcoes.new()
	o.path = main.opcoes.path
	o.carregar()
	_eq("opções gravadas, mesmo sem o save", [o.musica, o.efeitos], [0.5, 0.0])
	var f := FileAccess.open(o.path, FileAccess.WRITE)
	f.store_string("[som]\nmusica=\"x\"\nefeitos=7")
	f.close()
	o.carregar()
	_eq("arquivo antigo, sem os botões: tudo ligado", [o.som, o.tremor, o.numeros, o.vibracao], [true, true, true, true])
	_eq("arquivo estragado não quebra", [o.musica, o.efeitos], [Opcoes.PADRAO["musica"], 1.0])
	DirAccess.remove_absolute(o.path)

## A luta fica no save sozinha e some quando acaba.
func _test_saved_fight() -> void:
	main.campaign = Campaign.new()
	var b := _new_fight()
	_eq("luta nova: sem luta salva", main.campaign.fight.is_empty(), true)
	b.enemy["timer"] = 1e9
	var full: float = b.player["hp"]
	b.spawn_hazard({"kind": "beam", "track": true, "width": 0.3})
	for i in range(90):  # leva o golpe sem pausar nem sair
		main._process(1.0 / 60.0)
	_eq("levou dano", b.player["hp"] < full, true)
	var saved := SaveGame.load_campaign(main.save_path)
	_eq("golpe gravado no disco", [saved.fight.get("hp"), saved.fight.get("hits_taken")], [b.player["hp"], 1.0])
	# app fechado: abre de novo pelo arquivo
	b.enemy["hp"] = 77.0
	main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	main._set_paused(false)  # perder o foco pausa; aqui a luta segue
	main.campaign = SaveGame.load_campaign(main.save_path)
	main._new_battle()
	main._update_menu()
	_eq("reabrir: vida dos dois", [main.view.battle.player["hp"], main.view.battle.enemy["hp"]], [b.player["hp"], 77.0])
	main.state = "title"
	main._update_menu()
	_eq("título: CONTINUAR", main.menu.start_button.text, "CONTINUAR")
	# vencer limpa a luta salva
	b = main.view.battle
	main.state = "play"
	b.enemy["timer"] = 1e9
	b.enemy["hp"] = 1.0
	b.shoot()
	for i in range(90):
		main._process(1.0 / 60.0)
	_eq("venceu", main.state, "win")
	_eq("vitória limpa a luta salva", [main.campaign.fight.is_empty(), SaveGame.load_campaign(main.save_path).fight.is_empty()], [true, true])
	# a carta sorteada fica gravada: reabrir o jogo mostra as mesmas
	main.campaign.progression.pending_cards = 1
	main.menu.open_cards(main.campaign.progression)
	var offer: Array = main.campaign.progression.card_offer.duplicate()
	_eq("sorteio de carta gravado", [offer.size(), SaveGame.load_campaign(main.save_path).progression.card_offer], [3, offer])
	main.campaign.progression.pending_cards = 0
	main.menu.hide_all()
	# o toque que começa a próxima luta não atira
	main._ptr.clear()
	main.end_t = 2.0
	_touch(true, START)
	_touch(false, START)
	_eq("toque para a próxima luta não atira", [main.state, main.view.battle.player["shoot_t"], main.view.battle.player["stamina"] == main.view.battle.player["max_stamina"]], ["play", 0.0, true])
	# morrer também, e volta ao começo do nível
	b = _new_fight()
	_eq("próxima luta: inimigo cheio", b.enemy["hp"], b.enemy["max_hp"])
	b.enemy["timer"] = 1e9
	b.player["hp"] = 5.0
	main._save_fight()
	b.spawn_hazard({"kind": "beam", "track": true, "width": 0.3})
	for i in range(90):
		main._process(1.0 / 60.0)
	_eq("morte limpa a luta salva", [main.state, main.campaign.index, main.campaign.fight.is_empty(), SaveGame.load_campaign(main.save_path).fight.is_empty()], ["dead", 0, true, true])

## 23/12/2026: a tela de cartas não aceita toque por MenuUI.CARDS_LOCK s, também na próxima oferta e na tela de troca.
func _tap_card(menu: MenuUI, i: int) -> void:
	await process_frame
	await process_frame
	var kids := menu._cards_box.get_children().filter(func(c): return not c.is_queued_for_deletion())
	var pos: Vector2 = kids[i].get_global_rect().get_center()
	_touch(true, pos)
	_touch(false, pos)
	await process_frame

func _wait_lock(menu: MenuUI) -> void:
	while menu._cards_lock > 0.0:
		await process_frame

func _test_cards_lock() -> void:
	var menu: MenuUI = main.menu
	var p := Progression.new()
	p.pending_cards = 2
	menu.hide_all()
	menu.open_cards(p)
	_eq("cartas: a trava dura 2 s", menu._cards_lock, 2.0)
	await _tap_card(menu, 0)
	_eq("cartas: toque na trava não escolhe", [p.cards.size(), p.pending_cards], [0, 2])
	await _wait_lock(menu)
	await _tap_card(menu, 0)
	_eq("cartas: depois da trava escolhe", [p.cards.size(), p.pending_cards], [1, 1])
	await _tap_card(menu, 0)
	_eq("cartas: a próxima oferta trava de novo", p.pending_cards, 1)

	p = Progression.new()
	p.cards = ["ponta_afiada", "carrasco", "treino", "corpo_forte", "fonte_viva", "sangue_poder"]
	p.pending_cards = 1
	menu.open_cards(p)
	await _tap_card(menu, 3)
	_eq("cartas: FICAR COM AS MINHAS também trava", p.pending_cards, 1)
	await _wait_lock(menu)
	var nova := ""
	for id in p.card_offer:
		if not p.cards.has(id):
			nova = id
	menu._pick(nova)
	await _tap_card(menu, 0)
	_eq("troca: toque na trava não troca", [p.cards.size(), p.cards.has(nova), p.pending_cards], [6, false, 1])
	await _wait_lock(menu)
	await _tap_card(menu, 0)
	_eq("troca: depois da trava troca", [p.cards.has(nova), p.pending_cards], [true, 0])
	menu.hide_all()

## Espera o aviso sumir e devolve quantos segundos levou.
func _aviso_dura() -> float:
	var t := 0.0
	while is_instance_valid(main.aviso) and t < 10.0:
		await process_frame
		t += minf(root.get_process_delta_time(), 0.1)
	return t

## 24/12/2026: o aviso da abertura some sozinho ou com um toque, e esse toque não começa a luta.
func _test_aviso() -> void:
	main.campaign = Campaign.new()
	main._new_battle()
	main.state = "title"
	main.menu.hide_all()
	main._update_menu()
	_eq("aviso: não aparece quando o teste cria a cena", main.aviso == null, true)
	main._show_aviso()
	var t: float = await _aviso_dura()
	_eq("aviso: some sozinho em 3 a 4 s", t > 2.5 and t < 4.0, true)

	var lutar: Vector2 = main.menu.start_button.get_global_rect().get_center()
	main._show_aviso()
	await process_frame
	await process_frame
	_touch(true, lutar)
	_touch(false, lutar)
	t = await _aviso_dura()
	_eq("aviso: o toque pula", t < 1.0, true)
	_eq("aviso: o toque que pula não começa a luta", main.state, "title")
	main._show_aviso()
	await process_frame
	_key(KEY_ENTER)
	t = await _aviso_dura()
	_eq("aviso: a tecla pula sem começar a luta", [t < 1.0, main.state], [true, "title"])
	_touch(true, lutar)
	_touch(false, lutar)
	await process_frame
	_eq("aviso: depois dele o LUTAR funciona", main.state, "play")

func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.save_path = "user://teste_input.json"
	root.add_child(main)
	await process_frame
	await process_frame
	main.set_process(false)  # o teste avança a luta sozinho

	for px in [30.0, 60.0, 100.0, 170.0]:
		for side in [-1.0, 1.0]:
			var b := _new_fight()
			var a: float = b.player["angle"]
			_swipe(b, START, Vector2(px * side, 0))
			_advance(b, 1.2)
			_eq("deslizar %d px: rola 1x" % int(px * side), _rolls(b, a), int(-side))

	# rola e o dedo volta ou desce antes de sair da tela: continua sendo um gesto só
	var b2 := _new_fight()
	var a2: float = b2.player["angle"]
	_touch(true, START)
	_drag(START + Vector2(-40, 0))
	_drag(START + Vector2(-40, 60))
	_drag(START + Vector2(40, 60))
	_touch(false, START + Vector2(40, 60))
	_eq("dedo voltando: nada guardado", b2.buffer.is_empty(), true)
	_advance(b2, 1.2)
	_eq("dedo voltando: rola 1x", _rolls(b2, a2), 1)

	# dois deslizes separados continuam valendo dois
	b2 = _new_fight()
	a2 = b2.player["angle"]
	_swipe(b2, START, Vector2(-60, 0))
	_swipe(b2, START, Vector2(-60, 0))
	_advance(b2, 1.2)
	_eq("dois deslizes: rola 2x", _rolls(b2, a2), 2)

	# pulo longo
	b2 = _new_fight()
	var st: float = b2.player["stamina"]
	_touch(true, START)
	for i in range(1, 6):
		_drag(START + Vector2(0, -30 * i))
	_touch(false, START + Vector2(0, -150))
	_eq("pulo longo: pula", b2.player["jump_t"] > 0.0, true)
	_eq("pulo longo: gasta 1 pulo", st - b2.player["stamina"], GameConfig.JUMP_COST)
	_eq("pulo longo: nada guardado", b2.buffer.is_empty(), true)

	# toque simples ainda atira
	b2 = _new_fight()
	_touch(true, START)
	_touch(false, START)
	_eq("toque: atira", b2.player["shoot_t"] > 0.0, true)

	await _test_menus()
	await _test_cards_lock()
	await _test_aviso()
	_test_saved_fight()
	SaveGame.erase(main.save_path)

	print("\n%d verificações, %d falhas" % [checks, failures])
	quit(1 if failures > 0 else 0)
