extends SceneTree
## Captura cada um dos 18 inimigos (revisão do visual provisório).
## OUT=/tmp/inimigos xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tests/shot_inimigos.gd

var main: Node
var t := 0.0
var idx := -1
var out_dir := OS.get_environment("OUT") if OS.get_environment("OUT") != "" else "user://inimigos"

func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func _process(delta: float) -> bool:
	t += delta
	if t < 1.0:
		return false
	t = 0.0
	if idx >= 0:
		DirAccess.make_dir_recursive_absolute(out_dir)
		root.get_texture().get_image().save_png("%s/%02d_%s.png" % [out_dir, idx, main.campaign.order[idx]])
	idx += 1
	if idx >= 18:
		return true
	main.campaign.index = idx
	main._new_battle()
	main.state = "play"
	main.view.battle.enemy["timer"] = 0.3  # começa um padrão logo, para a captura mostrar o ataque
	main.view.battle.player["perfect_guard"] = 1e9
	if OS.get_environment("IDLE") != "":  # só o modelo parado, sem ataques
		main.view.battle.enemy["timer"] = 1e9
		main.view.battle.player["perfect_guard"] = 0.0
		return false
	if main.campaign.order[idx].ends_with("mob3"):  # mostra o anel com brecha
		main.view.battle.enemy["timer"] = 1e9
		main.view.battle.spawn_hazard({"kind": "gapring", "gap": main.view.battle.player["angle"] + 0.6, "gap_width": 0.45})
	return false
