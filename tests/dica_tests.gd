extends SceneTree
## "PULE" na onda baixa (scripts/dica_pulo.gd): aparece na hora em que pular funciona, some quando a pessoa aprende.
## Rodar:  godot --headless --path . --script res://tests/dica_tests.gd

const DT := 1.0 / 60.0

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

func _luta() -> Battle:
	main._new_battle()
	main.state = "play"
	main.view.battle.enemy["timer"] = 1e9
	return main.view.battle

## Uma onda; pula "reacao" s depois de o PULE aparecer (< 0 = não pula). Devolve se escapou.
func _onda(b: Battle, reacao: float, furia: bool = false) -> bool:
	b.enemy["fury"] = furia
	b.player["hp"] = b.player["max_hp"]
	b.player["stamina"] = b.player["max_stamina"]
	var antes: int = b.player["hits_taken"]
	b.spawn_hazard({"kind": "ring"})
	var visto := -1.0
	for i in range(130):
		main.hitstop = 0.0
		if visto < 0.0 and main.dica.idade(b) >= 0.0:
			visto = 0.0
		if visto >= 0.0 and reacao >= 0.0 and visto >= reacao:
			b.jump()
			reacao = -1.0
		if visto >= 0.0:
			visto += DT
		main._process(DT)
	return b.player["hits_taken"] == antes

## "BEBA": quem obedece logo termina o gole antes de qualquer golpe acertar, em todos os inimigos.
## Mob em fúria não dá tempo: ali só o frasco pisca.
func _pocao() -> void:
	var p: DicaPocao = main.dica_pocao
	var c := Campaign.new()
	var mostrou := 0
	var mob_furia := 0
	var perdeu := 0
	for idx in range(18):
		for furia in [false, true]:
			for semente in range(6):
				c.index = idx
				var b := Battle.new(c.current_enemy(), c.progression.stats(), SeededRng.new(semente * 97 + idx))
				p.bebidas = 0
				p.nova_luta()
				b.enemy["hp"] = b.enemy["max_hp"] * (0.4 if furia else 1.0)
				b.enemy["fury"] = furia
				b.player["perfect_guard"] = 1e9  # chega vivo à pausa
				b.player["hp"] = 150.0
				for i in range(900):
					b.update(DT)
					p.quadro(b)
					if b.time > 3.0 and p.idade(b) >= 0.0 and b.player["drink_t"] <= 0.0:
						if furia and c.current_enemy()["kind"] == "mob":
							mob_furia += 1
						else:
							mostrou += 1
						b.player["perfect_guard"] = 0.0
						for j in range(21):  # 0,35 s até o dedo deslizar
							b.update(DT)
						b.drink()
						var curou := false
						for j in range(62):
							for e in b.update(DT):
								curou = curou or (e["type"] == "heal")
						if not curou:
							perdeu += 1
						break
	_eq("BEBA aparece em todas as lutas, menos com mob em fúria", [mostrou, mob_furia], [(18 + 3) * 6, 0])
	_eq("quem bebe na hora do BEBA não perde a poção", perdeu, 0)

	main.campaign = Campaign.new()
	p.bebidas = 0
	var b := _luta()
	b.enemy["timer"] = 1e9
	main._process(DT)
	_eq("vida cheia: nada", [DicaPocao.precisa(b), p.idade(b)], [false, -1.0])
	b.player["hp"] = 200.0
	main._process(DT)
	_eq("vida baixa: pisca e mostra", [DicaPocao.precisa(b), p.idade(b) >= 0.0], [true, true])
	b.spawn_hazard({"kind": "beam", "angle": b.player["angle"] + 2.0, "width": 0.1})
	main._process(DT)
	_eq("golpe na tela: só pisca", [DicaPocao.precisa(b), p.idade(b)], [true, -1.0])
	b.hazards = []
	for n in range(2):
		b.player["hp"] = 100.0
		b.drink()
		for i in range(70):
			main._process(DT)
	_eq("aprendeu em 2 goles", [p.bebidas, p.ativa()], [2, false])
	b.player["hp"] = 100.0
	main._process(DT)
	_eq("frasco vazio: não pisca", DicaPocao.precisa(b), false)
	var o := Opcoes.new()
	o.path = main.opcoes.path
	o.carregar()
	_eq("goles gravados", o.pocoes_bebidas, 2)
	# morrer com poção pronta volta a ensinar
	b = _luta()
	b.player["potions"] = 1
	b.player["hp"] = 1.0
	b.spawn_hazard({"kind": "beam", "track": true, "width": 0.3})
	for i in range(90):
		main._process(DT)
	_eq("morreu com poção: volta o BEBA", [main.state, p.ativa()], ["dead", true])

func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.save_path = "user://teste_dica.json"
	root.add_child(main)
	await process_frame
	main.set_process(false)
	main.opcoes.path = "user://teste_dica.cfg"
	main.campaign = Campaign.new()
	var d: DicaPulo = main.dica

	# quem reage ao PULE entre 0,15 e 0,5 s escapa, com e sem fúria
	for furia in [false, true]:
		for r in [0.15, 0.25, 0.35, 0.5]:
			d.puladas = 0
			_eq("reagir em %.2f s escapa (fúria %s)" % [r, furia], _onda(_luta(), r, furia), true)
			_eq("e conta como onda pulada", d.puladas, 1)
	d.puladas = 0
	_eq("sem pular, leva a onda", [_onda(_luta(), -1.0), d.puladas], [false, 0])

	# só na onda baixa
	var b := _luta()
	for k in ["gapring", "beam", "orb", "sweep"]:
		b.hazards = []
		var h := b.spawn_hazard({"kind": k, "angle": 0.0, "width": 0.3, "gap": 0.0, "gap_width": 0.4, "dir": 1})
		h["age"] = h["telegraph"]
		_eq("não aparece em " + k, d.idade(b), -1.0)

	# aprende em 3 e fica gravado
	b = _luta()
	for i in range(3):
		_eq("ainda ensinando", d.ativa(), true)
		_onda(b, 0.25)
	_eq("aprendeu", d.ativa(), false)
	var o := Opcoes.new()
	o.path = main.opcoes.path
	o.carregar()
	_eq("fica gravado", o.ondas_puladas, 3)
	b.hazards = []
	var h2 := b.spawn_hazard({"kind": "ring"})
	h2["age"] = h2["telegraph"]
	_eq("depois de aprender não aparece", d.idade(b), -1.0)

	# levou 2 ondas na mesma luta: volta a ensinar
	b = _luta()
	_onda(b, -1.0)
	_eq("1 onda levada não reabre", d.ativa(), false)
	b = _luta()
	_onda(b, -1.0)
	_eq("a conta é por luta", d.ativa(), false)
	_onda(b, -1.0)
	_eq("2 na mesma luta reabre", d.ativa(), true)

	_pocao()

	SaveGame.erase(main.save_path)
	SaveGame.erase(main.opcoes.path)
	print("\n%d verificações, %d falhas" % [checks, failures])
	quit(1 if failures > 0 else 0)
