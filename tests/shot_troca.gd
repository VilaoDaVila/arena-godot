extends SceneTree
## Captura da mão cheia: oferta com melhorias e troca, e a tela que pergunta qual carta sai.
## OUT=/tmp/troca xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tests/shot_troca.gd

var main: Node
var t := 0.0
var step := 0
var out_dir := OS.get_environment("OUT") if OS.get_environment("OUT") != "" else "user://troca"

func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func _shot(name: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])

func _process(delta: float) -> bool:
	t += minf(delta, 0.05)
	if step == 0 and t > 0.5:
		step = 1
		t = 0.0
		var p: Progression = main.campaign.progression
		p.cards = ["ponta_afiada", "ponta_afiada", "carrasco", "treino", "corpo_forte", "fonte_viva", "sangue_poder"]
		p.pending_cards = 1
		p.card_offer = ["ponta_afiada", "corpo_forte", "flecha_dupla"]
		main.menu.open_cards(p)
	elif step == 1 and t > 0.5:
		step = 2
		t = 0.0
		_shot("oferta_mao_cheia")
		main.menu._pick("flecha_dupla")
	elif step == 2 and t > 0.5:
		_shot("qual_carta_sai")
		quit(0)
	return false
