extends SceneTree
## Registro das lutas (scripts/telemetria.gd) contra um servidor de mentira, neste mesmo processo.
## Rodar:  godot --headless --path . --script res://tests/telemetria_tests.gd

const PORTA := 18754
const ARQ := "user://teste_telemetria.json"

var failures := 0
var checks := 0
var main: Node
var servidor := TCPServer.new()
var pedidos: Array = []  # {"topo": String, "corpo": Dictionary}
var codigo := 201  # resposta do servidor

func _initialize() -> void:
	_run()

func _eq(label: String, got, want) -> void:
	checks += 1
	if got != want:
		failures += 1
		printerr("FALHOU %s: obtido=%s esperado=%s" % [label, str(got), str(want)])

## Atende os pedidos por alguns quadros.
func _atende(n: int = 40) -> void:
	for i in range(n):
		await create_timer(0.01).timeout
		if not servidor.is_connection_available():
			continue
		var con := servidor.take_connection()
		var txt := ""
		var limite := Time.get_ticks_msec() + 2000
		while Time.get_ticks_msec() < limite:
			con.poll()
			if con.get_available_bytes() > 0:
				txt += con.get_utf8_string(con.get_available_bytes())
			var corte := txt.find("\r\n\r\n")
			if corte >= 0:
				var corpo: Variant = JSON.parse_string(txt.substr(corte + 4)) if txt.length() > corte + 4 else null
				if corpo is Dictionary:
					pedidos.append({"topo": txt.substr(0, corte), "corpo": corpo})
					break
			await process_frame
		con.put_data(("HTTP/1.1 %d X\r\nContent-Length: 0\r\nConnection: close\r\n\r\n" % codigo).to_utf8_buffer())
		await process_frame
		con.disconnect_from_host()

func _luta() -> Battle:
	main._new_battle()
	main.state = "play"
	main.view.battle.enemy["timer"] = 1e9
	return main.view.battle

func _quadros(n: int) -> void:
	for i in range(n):
		main._process(1.0 / 60.0)

func _vence() -> void:
	main.view.battle.enemy["hp"] = 1.0
	main.view.battle.shoot()
	_quadros(90)

func _run() -> void:
	SaveGame.erase(ARQ)
	servidor.listen(PORTA, "127.0.0.1")
	main = load("res://scenes/main.tscn").instantiate()
	main.save_path = "user://teste_telemetria_save.json"
	root.add_child(main)
	await process_frame
	main.set_process(false)
	main.opcoes.path = "user://teste_telemetria.cfg"
	main.opcoes.dados = true
	var t: Telemetria = main.telemetria
	t.ligar(true)
	t.path = ARQ
	_eq("teste não envia sozinho", [t.ativa, t.valendo()], [false, false])
	t.url = "http://127.0.0.1:%d" % PORTA
	t.chave = "chave-de-teste"
	t.iniciar()

	# vitória, com um golpe levado e a luta interrompida no meio
	main.campaign = Campaign.new()
	main.campaign.progression.cards = ["ponta_afiada"]
	var b := _luta()
	var cheia: float = b.player["hp"]
	b.enemy["last_combo"] = 5
	b.spawn_hazard({"kind": "beam", "track": true, "width": 0.3})
	_quadros(90)
	var dano: float = cheia - b.player["hp"]
	main._save_fight()
	main.campaign = SaveGame.load_campaign(main.save_path)  # fechou e abriu o jogo
	b = _luta()
	_vence()
	_eq("venceu", main.state, "win")
	await _atende()
	_eq("chegou 1 registro", pedidos.size(), 1)
	var r: Dictionary = pedidos[0]["corpo"]
	_eq("endereço e chave", [pedidos[0]["topo"].begins_with("POST /rest/v1/lutas "), pedidos[0]["topo"].contains("apikey: chave-de-teste")], [true, true])
	_eq("de quem e onde", [r["inimigo"], r["nivel"], r["estagio"], r["volta"], r["resultado"], r["nota"]], ["s1_mob1", 1.0, 1.0, 0.0, "vitoria", "A"])
	_eq("golpe levado, mesmo saindo no meio", [r["golpes_levados"], r["dano_por_golpe"], r["completa"]], [1.0, {"5:beam": {"vezes": 1.0, "dano": roundf(dano)}}, true])
	_eq("vida no começo e no fim", [r["vida_inicial"], r["vida_final"]], [roundf(cheia), roundf(cheia - dano)])
	_eq("dano causado e golpe fatal", [r["dano_causado"] > 0.0, r["golpe_fatal"]], [true, null])
	_eq("duração das duas partes", r["duracao"] > 1.8 and r["duracao"] < 3.2, true)
	_eq("nível e cartas de antes da vitória", [r["nivel_personagem"], r["cartas"]], [1.0, ["ponta_afiada"]])
	_eq("fila vazia depois do envio", [t.fila.size(), t.jogador == r["jogador"], r["id"].length()], [0, true, 36])

	# derrota sem servidor: fica no aparelho e vai depois, sem repetir
	codigo = 503
	b = _luta()
	var lugar: int = main.campaign.index
	b.player["hp"] = 1.0
	b.spawn_hazard({"kind": "beam", "track": true, "width": 0.3})
	_quadros(90)
	await _atende()
	_eq("derrota", [main.state, t.fila.size(), t._enviando], ["dead", 1, ""])
	_eq("derrota: inimigo certo, sem nota", [t.fila[0]["dados"]["inimigo"], t.fila[0]["dados"]["resultado"], t.fila[0]["dados"]["nota"], t.fila[0]["dados"]["golpe_fatal"]], [main.campaign.order[lugar], "derrota", null, "-1:beam"])
	t.fila = []
	t._carregar()
	_eq("a fila sobrevive a fechar o jogo", t.fila.size(), 1)
	codigo = 409  # o servidor já tinha recebido
	t.enviar()
	await _atende()
	_eq("repetido sai da fila", t.fila.size(), 0)

	# escolha de carta: oferecidas e escolhida
	codigo = 201
	pedidos.clear()
	var p: Progression = main.campaign.progression
	p.cards = ["treino"]
	p.pending_cards = 1
	p.card_offer = ["ponta_afiada", "carrasco", "treino"]
	main.menu.open_cards(p)
	main.menu._pick("carrasco")
	await _atende()
	_eq("escolha enviada", pedidos.size(), 1)
	var e: Dictionary = pedidos[0]["corpo"]
	_eq("escolha: tabela", pedidos[0]["topo"].begins_with("POST /rest/v1/escolhas "), true)
	_eq("escolha: cartas", [e["oferecidas"], e["escolhida"], e["trocada"], e["cartas"]], [["ponta_afiada", "carrasco", "treino"], "carrasco", null, ["treino"]])
	main.menu.hide_all()

	# desistência: NOVO JOGO com luta salva
	pedidos.clear()
	main.campaign = Campaign.new()
	_luta()
	main._back_to_title()
	main._new_game()
	await _atende()
	_eq("desistência", [pedidos.size(), pedidos[0]["corpo"]["resultado"]], [1, "desistencia"])
	main._new_game()
	await _atende(20)
	_eq("NOVO JOGO sem luta salva não conta", pedidos.size(), 1)

	# limite da fila
	codigo = 503
	for i in range(TelemetriaConfig.FILA_MAX + 5):
		main.campaign = Campaign.new()
		_luta()
		t.terminou(main.view.battle, main.campaign, "")
	_eq("fila tem limite", t.fila.size(), TelemetriaConfig.FILA_MAX)
	await _atende()

	# desligar nas opções apaga tudo e para de enviar
	main.menu._on_toggle("dados")
	_eq("desligar apaga", [t.valendo(), t.fila.size(), t.jogador, FileAccess.file_exists(ARQ)], [false, 0, "", false])
	var antes := pedidos.size()
	main.campaign = Campaign.new()
	_luta()
	_quadros(5)
	main._save_fight()
	_eq("desligado: nada no save", main.campaign.fight.has("registro"), false)
	_vence()
	await _atende(20)
	_eq("desligado: nada enviado nem guardado", [pedidos.size(), t.fila.size()], [antes, 0])
	var lido := Opcoes.new()
	lido.path = main.opcoes.path
	lido.carregar()
	_eq("desligado fica gravado", lido.dados, false)

	SaveGame.erase(main.save_path)
	SaveGame.erase(main.opcoes.path)
	SaveGame.erase(ARQ)
	print("\n%d verificações, %d falhas" % [checks, failures])
	quit(1 if failures > 0 else 0)
