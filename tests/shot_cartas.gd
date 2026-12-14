extends SceneTree
## Captura da escolha de carta com Pacto (primeiro da lista, contorno e símbolo).
## OUT=/tmp/cartas xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tests/shot_cartas.gd

var main: Node
var t := 0.0
var step := 0
var out_dir := OS.get_environment("OUT") if OS.get_environment("OUT") != "" else "user://cartas"

func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func _show(offer: Array, symbols: Array) -> void:
	var p: Progression = main.campaign.progression
	p.pending_cards = 1
	p.card_offer = offer
	main.menu.open_cards(p)
	await process_frame
	var i := 0
	for b in main.menu._cards_box.get_children():
		if b.is_queued_for_deletion():
			continue
		for c in b.get_children():
			if c is MenuUI.PactFrame:
				c.symbol = symbols[i % symbols.size()]
				c.queue_redraw()
				i += 1

func _shot(name: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])

func _process(delta: float) -> bool:
	t += delta
	if step == 0 and t > 0.5:
		step = 1
		_show(["treino", "carrasco", "sangue_poder"], [0])
	elif step == 1 and t > 1.0:
		step = 2
		_shot("pacto_primeiro")
	elif step == 2 and t > 1.2:
		step = 3
		# só para revisar os 6 símbolos: três pactos por tela
		_show(["sangue_poder", "corpo_vidro", "sede_seca"], [1, 2, 3])
	elif step == 3 and t > 1.7:
		step = 4
		_shot("simbolos_a")
		_show(["arco_pesado", "ganancia", "sangue_poder"], [4, 5, 0])
	elif step == 4 and t > 2.2:
		_shot("simbolos_b")
		quit(0)
	return false
