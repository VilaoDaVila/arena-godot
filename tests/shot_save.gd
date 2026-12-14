extends SceneTree
## Captura do título com um save existente (botão NOVO JOGO) e da confirmação.
## Rodar: OUT=/tmp/x godot --path . --rendering-driver opengl3 --script res://tests/shot_save.gd

var t := 0.0
var step := 0
var main: Node
var out_dir := OS.get_environment("OUT") if OS.get_environment("OUT") != "" else "user://shots"

func _initialize() -> void:
	var c := Campaign.new()
	c.index = 3
	c.progression.level = 4
	SaveGame.save(c)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func _shot(name: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("captura: ", name, " índice=", main.campaign.index, " nível=", main.campaign.progression.level)

func _process(delta: float) -> bool:
	t += delta
	if step == 0 and t > 0.5:
		step = 1
		_shot("titulo_com_save")
		main.menu.new_game_button.pressed.emit()
	elif step == 1 and t > 0.8:
		step = 2
		_shot("novo_jogo_confirmar")
		main.menu.new_game_button.pressed.emit()
	elif step == 2 and t > 1.2:
		_shot("depois_do_novo_jogo")
		SaveGame.erase()
		quit(0)
	return false
