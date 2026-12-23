extends SceneTree
## Captura, para cada inimigo, o preparo (pausa) e o golpe de cada tipo de ataque, mais parado, cansado e morte.
## OUT=/tmp/ataques xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tests/shot_ataques.gd

var main: Node
var fila: Array = []
var i := 0
var quadros := 0
var out_dir := OS.get_environment("OUT") if OS.get_environment("OUT") != "" else "user://ataques"

func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	DirAccess.make_dir_recursive_absolute(out_dir)

func _montar() -> void:
	for idx in range(18):
		var id: String = main.campaign.order[idx]
		fila.append([idx, id, "parado", ""])
		for t in Folhas.TIPOS_ATAQUE[id]:
			fila.append([idx, id, "preparo", t])
			fila.append([idx, id, "golpe", t])
		fila.append([idx, id, "cansado", ""])
		fila.append([idx, id, "morte", ""])

func _process(_d: float) -> bool:
	quadros += 1
	if fila.is_empty():
		if quadros > 30:
			_montar()
		return false
	if i >= fila.size():
		return true
	var c: Array = fila[i]
	if quadros % 3 == 0:
		main.campaign.index = c[0]
		main._new_battle()
		main.state = "play"
		var b: Battle = main.view.battle
		b.enemy["timer"] = 1e9
		b.player["invulnerable"] = 0.0
		if c[3] != "":
			var h := b.spawn_hazard({"kind": c[3], "angle": b.player["angle"] + 2.0, "width": 0.3, "dir": 1})
			h["age"] = h["telegraph"] * 0.85 if c[2] == "preparo" else h["telegraph"] + 0.001
		elif c[2] == "cansado":
			b.enemy["mode"] = "recover"
		elif c[2] == "morte":
			main.state = "win"
			main.end_t = 0.45
	elif quadros % 3 == 1:
		main.view.juice.t = 5.0  # pula a animação de entrada
	else:
		if quadros < 33:
			return false
		root.get_texture().get_image().save_png("%s/%02d_%s_%s%s.png" % [out_dir, c[0], c[1], c[2], c[3]])
		i += 1
	return false
