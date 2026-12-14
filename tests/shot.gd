extends SceneTree
## Joga a cena sozinha e salva capturas em user://shots (ou no caminho de OUT).
## Rodar com renderização real (ex.: xvfb):  godot --path godot --script res://tests/shot.gd
## Útil para revisar o visual sem abrir o editor.

var t := 0.0
var main: Node
var step := 0
var out_dir := OS.get_environment("OUT") if OS.get_environment("OUT") != "" else "user://shots"

func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	var r := InputEventKey.new()
	r.keycode = code
	r.pressed = false
	Input.parse_input_event(r)

func shot(name: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [out_dir, name])
	print("captura: ", name, " ", img.get_size())

func b() -> Battle:
	return main.view.battle

# (tempo em s, ação)
func script() -> Array:
	return [
		[0.3, func(): shot("01_titulo")],
		[0.32, func(): main.menu._help_panel.visible = true],
		[0.42, func(): shot("01b_como_jogar")],
		[0.45, func(): main.menu._help_panel.visible = false],
		[0.4, func(): main.campaign.index = 5],  # roteiro original é contra o chefe 1
		[0.5, func(): key(KEY_ENTER)],
		[0.8, func(): b().enemy["timer"] = 1e9],
		[1.0, func(): shot("02_idle")],
		[1.1, func(): b().spawn_hazard({"kind": "beam", "track": true, "width": 0.3})],
		[1.5, func(): shot("03_feixe_aviso")],
		[1.95, func(): shot("04_feixe_ativo")],
		[2.6, func(): key(KEY_A)],
		[2.75, func(): shot("05_rolar")],
		[3.2, func(): key(KEY_W)],
		[3.45, func(): shot("06_atirar")],
		[4.2, func(): b().spawn_hazard({"kind": "ring"})],
		[4.8, func(): shot("07_anel_aviso")],
		[5.3, func(): key(KEY_SPACE)],
		[5.5, func(): shot("08_pulo_anel")],
		[6.5, func(): b().spawn_hazard({"kind": "orb", "angle": b().player["angle"] + 0.8})],
		[6.8, func(): b().spawn_hazard({"kind": "sweep", "dir": 1})],
		[7.2, func(): shot("09_orbe_giro")],
		[8.3, func(): b().enemy["mode"] = "recover"; b().enemy["timer"] = 1e9],
		[8.4, func(): key(KEY_W)],
		[8.9, func(): shot("10_chefe_cansado")],
		[9.2, func(): b().enemy["hp"] = 1000.0; b().enemy["mode"] = "idle"],
		[9.4, func(): key(KEY_W)],
		[10.0, func(): shot("11_furia")],
		[10.2, func(): b().player["hp"] = 5.0; b().spawn_hazard({"kind": "beam", "angle": b().player["angle"], "width": 0.4})],
		[11.8, func(): shot("12_morte")],
		[12.2, func(): shot("13_morte_texto")],
		# campanha: morte volta ao mob 1; vencer mostra XP e leva à próxima batalha
		[13.6, func(): key(KEY_ENTER)],
		[13.8, func(): b().enemy["timer"] = 1e9; b().enemy["hp"] = 1.0],
		[13.9, func(): key(KEY_W)],
		[15.6, func(): shot("14_vitoria_xp")],
		[15.8, func(): key(KEY_ENTER)],
		[16.3, func(): shot("15_proxima_batalha")],
		[16.4, func(): main.campaign.index = 17; main._new_battle(); main.campaign.progression.xp_centi = 0],
		[16.5, func(): b().enemy["timer"] = 1e9; b().enemy["hp"] = 1.0],
		[16.6, func(): key(KEY_W)],
		[18.3, func(): shot("16_campanha_concluida")],
		[19.2, func(): shot("16b_atributos_abriu_sozinho")],
		# atributos e pause
		[19.4, func(): _give_levels()],
		[19.6, func(): shot("17_titulo_botao_atributos")],
		[19.7, func(): main.menu.open_rewards(main.campaign.progression)],
		[19.9, func(): shot("18a_escolha_carta")],
		[19.95, func(): _pick_all()],
		[20.05, func(): shot("18_atributos")],
		[20.1, func(): main.menu._change("vit", 1); main.menu._change("dex", 1)],
		[20.2, func(): shot("19_atributos_rascunho")],
		[20.3, func(): main.menu._apply()],
		[20.5, func(): key(KEY_ENTER)],
		[21.2, func(): key(KEY_ESCAPE)],
		[21.4, func(): shot("20_pause")],
		[21.5, func(): main.menu.open_points(main.campaign.progression, false)],
		[21.7, func(): shot("21_pause_atributos")],
		[21.8, func(): main.menu.close_points(); key(KEY_ESCAPE)],
		[22.1, func(): shot("22_volta_da_pausa")],
		# números de dano e cura
		[22.2, func(): b().enemy["timer"] = 1e9; key(KEY_W)],
		[22.9, func(): shot("23_numero_dano_inimigo")],
		[23.0, func(): b().spawn_hazard({"kind": "beam", "angle": b().player["angle"], "width": 0.4})],
		[24.0, func(): shot("24_numero_dano_jogador")],
		[25.0, func(): key(KEY_Q)],
		[26.1, func(): shot("25_numero_cura")],
	]

func _pick_all() -> void:
	var p: Progression = main.campaign.progression
	while p.pending_cards > 0:
		main.menu._pick(p.get_card_offer()[0])
	if not main.menu.is_points_open():
		main.menu.open_points(p, true)

func _give_levels() -> void:
	# volta ao título com uma campanha que já venceu o estágio 1 e parte do 2 (nível 5)
	main.menu.close_points()
	main.campaign = Campaign.new()
	for i in range(9):
		main.campaign.win("A")
	main._new_battle()
	main.state = "title"
	main.end_t = 0.0

var _actions: Array

func _initialize() -> void:
	SaveGame.erase()  # roteiro sempre começa de um jogo novo
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_actions = script()

func _process(delta: float) -> bool:
	t += delta
	while step < _actions.size() and t >= _actions[step][0]:
		_actions[step][1].call()
		step += 1
	return step >= _actions.size()
