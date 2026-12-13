extends SceneTree
## Quadros do arqueiro em sequência (parado, tiro, pulo, poção, dano, rolagem) para revisar a animação.
## OUT=/tmp/arq xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tests/shot_arqueiro.gd

var t := 0.0
var main: Node
var step := 0
var out_dir := OS.get_environment("OUT") if OS.get_environment("OUT") != "" else "user://arqueiro"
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

func b() -> Battle:
	return main.view.battle

func seq(t0: float, prefix: String, n: int, dt: float) -> Array:
	var out: Array = []
	for i in range(n):
		var nm := "%s_%02d" % [prefix, i]
		out.append([t0 + i * dt, func(): shot(nm)])
	return out

func script() -> Array:
	var a: Array = [
		[0.2, func(): key(KEY_ENTER)],
		[0.5, func(): b().enemy["timer"] = 1e9; b().enemy["hp"] = 1e6; b().enemy["max_hp"] = 1e6],
	]
	a.append_array(seq(1.0, "a_parado", 3, 0.3))
	a.append([2.0, func(): key(KEY_W)])
	a.append_array(seq(2.0, "b_tiro", 10, 0.05))
	a.append([3.2, func(): key(KEY_SPACE)])
	a.append_array(seq(3.22, "c_pulo", 6, 0.1))
	a.append([4.6, func(): b().player["hp"] = 200.0; key(KEY_Q)])
	a.append_array(seq(4.65, "d_pocao", 5, 0.2))
	a.append([6.2, func(): b().spawn_hazard({"kind": "beam", "angle": b().player["angle"], "width": 0.4})])
	a.append_array(seq(7.0, "e_dano", 4, 0.08))
	a.append([8.6, func(): b().player["invulnerable"] = 0.0; key(KEY_A)])
	a.append_array(seq(8.62, "f_rolar", 5, 0.06))
	a.append([9.6, func(): pass])
	return a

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
