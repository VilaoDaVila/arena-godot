extends SceneTree
## Testes dos efeitos sonoros: todo som tem arquivo, todo ataque de todo inimigo tem golpe, e cada momento toca o som certo.
## Rodar:  godot --headless --path . --script res://tests/sons_tests.gd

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

func _luta(id: String) -> Battle:
	main.campaign.index = main.campaign.order.find(id)
	main.campaign.fight = {}
	main._new_battle()
	main.state = "play"
	main.hitstop = 0.0
	var b: Battle = main.view.battle
	b.enemy["timer"] = 1e9
	b.enemy["mode"] = "wait"
	main.sfx.historico.clear()
	return b

func _passa(segundos: float) -> void:
	for i in range(int(round(segundos * 60.0))):
		main.sfx._process(1.0 / 60.0)
		main._process(1.0 / 60.0)

func _tocou(nome: String) -> int:
	return main.sfx.historico.count(nome)

func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.save_path = "user://teste_sons.json"
	root.add_child(main)
	await process_frame
	main.set_process(false)
	main.sfx.set_process(false)
	main.campaign = Campaign.new()
	var sfx: Sfx = main.sfx

	# arquivos
	for nome in SonsConfig.SONS:
		_eq("tem arquivo: " + nome, sfx._streams[nome].size() > 0, true)
		for s in sfx._streams[nome]:
			_eq("não repete sozinho: " + nome, s.loop_mode, AudioStreamWAV.LOOP_DISABLED)
	for f in DirAccess.get_files_at("res://assets/sfx"):
		if f.ends_with(".wav"):
			_eq("arquivo usado: " + f, SonsConfig.SONS.has(f.get_basename().rsplit("_", true, 1)[0]), true)
	_eq("escada do PERFEITO", sfx._streams["perfeito"].size(), SonsConfig.PERFEITO_DEGRAUS)
	_eq("escada dos pontos", sfx._streams["ponto"].size(), 5)
	for r in CartasConfig.CARDS:
		_eq("som da carta " + r["id"], SonsConfig.SONS.has(MenuUI.SOM_CARTA.get(r["rarity"], "")), true)

	# todos os ataques de todos os inimigos
	for id in GameConfig.MOVESETS:
		var b := _luta(id)
		_eq("corpo de " + id, SonsConfig.SONS.has(SonsConfig.corpo(id)), true)
		for m in GameConfig.MOVESETS[id]:
			for passo in b._make_combo(m):
				_eq("golpe %s %s" % [id, passo["kind"]], SonsConfig.SONS.has(SonsConfig.golpe(id, passo["kind"])), true)

	# aviso no começo, fim do aviso 0,4 s antes, golpe na hora
	var b := _luta("s1_boss")
	b.player["perfect_guard"] = 1e9
	b.spawn_hazard({"kind": "beam", "angle": 1.0, "width": 0.3, "telegraph": 0.9})
	var aviso: Dictionary = b.events[-1]
	main._on_event(aviso)
	_eq("aviso na hora", _tocou("aviso_feixe_cabeca"), 1)
	_passa(0.45)
	_eq("fim do aviso espera", _tocou("aviso_feixe_final"), 0)
	_passa(0.1)
	_eq("fim do aviso", _tocou("aviso_feixe_final"), 1)
	_eq("golpe espera", _tocou("golpe_aco_feixe"), 0)
	_passa(0.4)
	_eq("golpe do material", _tocou("golpe_aco_feixe"), 1)
	_eq("peso do chefe", _tocou("peso_chefe1"), 1)
	_passa(0.5)
	_eq("golpe só uma vez", _tocou("golpe_aco_feixe"), 1)

	# 8 pedras juntas soam como uma; mob não tem peso
	b = _luta("s2_mob2")
	b.player["perfect_guard"] = 1e9
	for k in range(8):
		b.spawn_hazard({"kind": "orb", "angle": k * 0.7})
	_passa(1.2)
	_eq("pedras juntas", _tocou("golpe_brasa_pedra"), 1)
	_eq("mob sem peso", main.sfx.historico.any(func(n): return n.begins_with("peso")), false)

	# corpo do jogador
	b = _luta("s1_mob1")
	b.roll(1)
	_passa(0.5)
	b.jump()
	_passa(0.7)
	_eq("rolar, pular, pousar", main.sfx.historico, ["rolar", "pulo", "pouso"])
	b = _luta("s1_mob1")
	b.player["hp"] = b.player["max_hp"] * 0.5
	b.drink()
	_passa(1.1)
	_eq("beber e curar", main.sfx.historico, ["beber", "pocao"])
	b.player["hp"] = b.player["max_hp"] * 0.2
	_passa(1.0)
	b.player["hp"] = b.player["max_hp"] * 0.3
	_passa(0.1)
	b.player["hp"] = b.player["max_hp"] * 0.2
	_passa(1.0)
	_eq("coração uma vez até recuperar", _tocou("coracao"), 1)

	# eventos
	b = _luta("s3_mob3")
	main._on_event({"type": "enemyHit", "damage": 5.0, "weak": false, "crit": true})
	_eq("flecha no espectro, crítica", main.sfx.historico, ["acerto_espirito", "critico"])
	for i in range(5):
		_passa(0.1)
		main._on_event({"type": "perfect"})
		_eq("PERFEITO sobe de nota", sfx._ultima["perfeito"], mini(i, 3))
	main._on_event({"type": "playerHit", "damage": 1.0, "kind": "beam"})
	_passa(0.2)
	main._on_event({"type": "perfect"})
	_eq("dano volta ao primeiro PERFEITO", sfx._ultima["perfeito"], 0)
	main._on_event({"type": "stun"})
	_eq("atordoado", _tocou("atordoado"), 1)
	main._on_event({"type": "fury"})
	_eq("fúria de mob", _tocou("furia_mob"), 1)

	# prioridade: com todas as vozes ocupadas, um passo não corta um aviso
	for i in range(Sfx.VOZES):
		sfx._players[i].stream = sfx._streams["morte"][0]
		sfx._players[i].play()
		sfx._uso[i] = {"nome": "x", "prioridade": SonsConfig.VITAL, "em": float(i)}
	_eq("enfeite não corta vital", sfx._escolher_voz("rolar", 1, SonsConfig.ENFEITE), -1)
	_eq("vital corta o mais antigo", sfx._escolher_voz("dano", 1, SonsConfig.VITAL), 0)
	sfx.parar("")

	# fim da luta
	b = _luta("s1_mob1")
	b.enemy["hp"] = 0.0
	b.state = "win"
	main._on_battle_end("win")
	_passa(1.0)
	_eq("mob cai", _tocou("inimigo_morre"), 1)
	_eq("vitória", _tocou("vitoria_mob"), 1)
	_eq("nota", main.sfx.historico.any(func(n): return n.begins_with("nota_")), true)
	b = _luta("s1_boss")
	main._on_battle_end("win")
	_passa(1.0)
	_eq("vitória do chefe", _tocou("vitoria_chefe"), 1)
	_eq("a fogueira espera", _tocou("fogueira"), 0)
	_passa(3.0)
	_eq("fogueira", _tocou("fogueira"), 1)
	b = _luta("s1_mob2")
	main._on_battle_end("dead")
	_eq("morte", _tocou("morte"), 1)

	print("sons_tests: %d verificações, %d falhas" % [checks, failures])
	DirAccess.remove_absolute("user://teste_sons.json")
	quit(1 if failures > 0 else 0)
