extends SceneTree
## Capturas das animações de acabamento (entrada, rolar, pular, atirar, golpe, cansado, fúria, morte).
## OUT=/tmp/anim xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tests/shot_anim.gd

var t := 0.0
var main: Node
var step := 0
var out_dir := OS.get_environment("OUT") if OS.get_environment("OUT") != "" else "user://anim"
var _actions: Array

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
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("captura: ", name)

func b() -> Battle:
	return main.view.battle

func script() -> Array:
	var id := OS.get_environment("ENEMY")
	return [
		[0.2, func():
			if id != "":
				main.campaign.index = main.campaign.order.find(id)
			key(KEY_ENTER)],
		[0.25, func(): b().enemy["timer"] = 1e9],
		[0.3, func(): shot("a01_entrada")],
		[1.0, func(): shot("a02_parado")],
		[1.1, func(): key(KEY_A)],
		[1.22, func(): shot("a03_rolando")],
		[1.6, func(): key(KEY_SPACE)],
		[1.66, func(): shot("a04_impulso")],
		[1.9, func(): shot("a05_no_ar")],
		[2.19, func(): shot("a06_pouso")],
		[2.6, func(): key(KEY_W)],
		[2.85, func(): shot("a07_disparo")],
		[3.25, func(): shot("a08_acerto")],
		[3.6, func(): b().spawn_hazard({"kind": "beam", "angle": b().player["angle"] + 1.2, "width": 0.3})],
		[4.1, func(): shot("a09_preparo")],
		[4.42, func(): shot("a10_golpe")],
		[5.0, func(): b().enemy["mode"] = "recover"; b().enemy["timer"] = 1e9],
		[5.4, func(): shot("a11_cansado")],
		[5.5, func(): b().enemy["mode"] = "idle"; b().enemy["timer"] = 1e9; b().enemy["hp"] = b().enemy["max_hp"] * 0.4],
		[5.6, func(): key(KEY_W)],
		[6.4, func(): shot("a12_furia")],
		[6.5, func(): b().spawn_hazard({"kind": "beam", "angle": b().player["angle"], "width": 0.4})],
		[7.33, func(): shot("a13_dano_jogador")],
		[8.6, func(): b().enemy["hp"] = 1.0; key(KEY_W)],
		[9.4, func(): shot("a14_morte_inicio")],
		[9.75, func(): shot("a15_morte_fim")],
	]

func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_actions = script()

func _process(delta: float) -> bool:
	t += delta
	while step < _actions.size() and t >= _actions[step][0]:
		_actions[step][1].call()
		step += 1
	return step >= _actions.size()
