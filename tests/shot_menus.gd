extends SceneTree
## Capturas da pausa, das cartas do jogador, dos atributos e da escolha com melhoria.
## OUT=/tmp/menus xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tests/shot_menus.gd

var out_dir := OS.get_environment("OUT") if OS.get_environment("OUT") != "" else "user://menus"

func _initialize() -> void:
	_run()

func _shot(name: String) -> void:
	for i in range(8):
		await process_frame
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.save_path = "user://teste_capturas.json"
	main.opcoes.path = "user://teste_capturas.cfg"
	main.campaign = Campaign.new()  # não mostra nem altera o save de quem roda
	var p: Progression = main.campaign.progression
	p.level = 12
	p.unspent_points = 3
	p.cards = ["ponta_afiada", "ponta_afiada", "corpo_vidro", "terceiro_frasco", "pe_leve", "pe_leve", "pe_leve", "equilibrio", "arco_pesado"]
	main._new_battle()
	main.state = "play"
	await _shot("luta")
	main._set_paused(true)
	await _shot("pausa-menu-inicial")
	main.menu.open_options()
	await _shot("opcoes")
	main.menu._on_toggle("som")
	main.menu._on_toggle("vibracao")
	await _shot("opcoes-desligado")
	main.menu._on_toggle("som")
	main.menu._on_toggle("vibracao")
	main.menu.close_options()
	main.menu.open_points(p, false)
	await _shot("atributos-na-pausa")
	main.menu.close_points()
	main.menu.open_owned(p)
	await _shot("cartas-leitura")
	main.menu._owned_scroll.scroll_vertical = 9999
	await _shot("cartas-leitura-fim")
	main.menu.close_owned()
	main.view.battle.player["hp"] = 230.0
	main.view.battle.enemy["hp"] = 120.0
	main._back_to_title()
	await _shot("menu-continuar")
	main._menu_start()
	await _shot("luta-continuada")
	main.state = "title"
	main.menu.open_points(p, true)
	main.menu._change("vit", 1)
	await _shot("atributos-cartas")
	main.menu.close_points()
	p.pending_cards = 1
	p.card_offer = ["ponta_afiada", "arco_pesado", "equilibrio"]
	main.menu.open_cards(p)
	await _shot("carta-melhoria")
	p.cards = ["pe_leve", "arco_pesado", "arco_pesado", "corpo_vidro"]
	p.card_offer = ["pe_leve", "arco_pesado", "carrasco"]
	main.menu._refresh_cards()
	await _shot("carta-melhoria-longa")
	SaveGame.erase(main.save_path)
	SaveGame.erase(main.opcoes.path)
	quit(0)
