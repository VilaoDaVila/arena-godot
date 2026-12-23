extends SceneTree
## Captura o cenário: vários ângulos da câmera, com e sem golpes, e o menu inicial.
## OUT=/tmp/cenario xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tests/shot_cenario.gd
## SO=ang0,feixe (opcional) tira só essas capturas.

# [nome, índice da luta, ângulo da câmera, golpe, inclinação da tela]
const CENAS := [
	["ang0", 0, 1.57, "", 0.0], ["ang1", 0, 2.8, "", 0.0], ["ang2", 4, 4.1, "", 0.0], ["ang3", 7, 5.4, "", 0.0],
	["inclinado", 0, 0.3, "", 0.9], ["chefe", 5, 1.57, "", 0.0], ["feixe", 5, 1.57, "beam", 0.0],
	["onda", 10, 2.8, "ring", 0.0], ["brecha", 11, 4.1, "gapring", 0.0], ["pedra", 5, 5.4, "orb", 0.0],
	["giro", 17, 0.3, "sweep", 0.0], ["rei", 17, 2.2, "", 0.0], ["titulo", 0, 1.57, "", 0.0],
]
var main: Node
var cenas: Array = []
var i := 0
var q := 0
var out_dir := OS.get_environment("OUT") if OS.get_environment("OUT") != "" else "user://cenario"

func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var so := OS.get_environment("SO")
	for c in CENAS:
		if so == "" or c[0] in so.split(","):
			cenas.append(c)

func _process(_d: float) -> bool:
	q += 1
	if q < 10:
		return false
	if i >= cenas.size():
		return true
	var c: Array = cenas[i]
	match q % 5:
		0:
			main.campaign.index = c[1]
			main._new_battle()
			main.state = "title" if c[0] == "titulo" else "play"
			var b: Battle = main.view.battle
			b.enemy["timer"] = 1e9
			b.hazards.clear()
			b.player["hp"] = b.player["max_hp"]
			b.enemy["hp"] = b.enemy["max_hp"]
			b.enemy["fury"] = false
			b.player["angle"] = c[2]
			main.view.cam.ca = c[2] - c[4]
			if c[3] != "":
				var h := b.spawn_hazard({"kind": c[3], "angle": c[2] + (0.0 if c[3] == "beam" else 0.5), "gap": c[2] + 0.6, "gap_width": 0.3, "width": 0.3, "dir": 1})
				h["age"] = h["telegraph"] * 0.8
		1:
			main.view.juice.t = 5.0
			main.view.cam.ca = c[2] - c[4]
		3:
			root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, c[0]])
			i += 1
	return false
