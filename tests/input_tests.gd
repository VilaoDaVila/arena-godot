extends SceneTree
## Testes do toque: um deslizar faz só uma ação, por mais longo que seja.
## Usa a cena principal e manda os eventos pelo Input, como o celular faz.
## Rodar:  godot --headless --path . --script res://tests/input_tests.gd

const START := Vector2(180, 420)

var failures := 0
var checks := 0
var main: Node

func _initialize() -> void:
	_run()

func _eq(label: String, got, want) -> void:
	checks += 1
	if got != want:
		failures += 1
		printerr("FALHOU %s: obtido=%s esperado=%s" % [label, str(got), str(want)])

func _send(e: InputEvent) -> void:
	e.position = root.get_final_transform() * e.position
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _touch(pressed: bool, pos: Vector2, index: int = 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.pressed = pressed
	e.position = pos
	_send(e)

func _drag(pos: Vector2, index: int = 0) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = pos
	_send(e)

func _new_fight() -> Battle:
	main._new_battle()
	main.state = "play"
	main._ptr.clear()
	return main.view.battle

func _advance(b: Battle, seconds: float) -> void:
	for i in range(roundi(seconds * 60.0)):
		b.update(1.0 / 60.0)

## Desliza em passos de 6 px, um por quadro, avançando a luta junto.
func _swipe(b: Battle, from: Vector2, delta: Vector2, index: int = 0) -> void:
	_touch(true, from, index)
	var steps := ceili(delta.length() / 6.0)
	for i in range(1, steps + 1):
		_drag(from + delta * (float(i) / steps), index)
		_advance(b, 1.0 / 60.0)
	_touch(false, from + delta, index)

## Quantas rolagens o jogador andou (positivo = deslizar para a esquerda).
func _rolls(b: Battle, start_angle: float) -> int:
	return roundi((b.player["angle"] - start_angle) / GameConfig.ROLL_DISTANCE)

func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main.set_process(false)  # o teste avança a luta sozinho

	for px in [30.0, 60.0, 100.0, 170.0]:
		for side in [-1.0, 1.0]:
			var b := _new_fight()
			var a: float = b.player["angle"]
			_swipe(b, START, Vector2(px * side, 0))
			_advance(b, 1.2)
			_eq("deslizar %d px: rola 1x" % int(px * side), _rolls(b, a), int(-side))

	# rola e o dedo volta ou desce antes de sair da tela: continua sendo um gesto só
	var b2 := _new_fight()
	var a2: float = b2.player["angle"]
	_touch(true, START)
	_drag(START + Vector2(-40, 0))
	_drag(START + Vector2(-40, 60))
	_drag(START + Vector2(40, 60))
	_touch(false, START + Vector2(40, 60))
	_eq("dedo voltando: nada guardado", b2.buffer.is_empty(), true)
	_advance(b2, 1.2)
	_eq("dedo voltando: rola 1x", _rolls(b2, a2), 1)

	# dois deslizes separados continuam valendo dois
	b2 = _new_fight()
	a2 = b2.player["angle"]
	_swipe(b2, START, Vector2(-60, 0))
	_swipe(b2, START, Vector2(-60, 0))
	_advance(b2, 1.2)
	_eq("dois deslizes: rola 2x", _rolls(b2, a2), 2)

	# pulo longo
	b2 = _new_fight()
	var st: float = b2.player["stamina"]
	_touch(true, START)
	for i in range(1, 6):
		_drag(START + Vector2(0, -30 * i))
	_touch(false, START + Vector2(0, -150))
	_eq("pulo longo: pula", b2.player["jump_t"] > 0.0, true)
	_eq("pulo longo: gasta 1 pulo", st - b2.player["stamina"], GameConfig.JUMP_COST)
	_eq("pulo longo: nada guardado", b2.buffer.is_empty(), true)

	# toque simples ainda atira
	b2 = _new_fight()
	_touch(true, START)
	_touch(false, START)
	_eq("toque: atira", b2.player["shoot_t"] > 0.0, true)

	print("\n%d verificações, %d falhas" % [checks, failures])
	quit(1 if failures > 0 else 0)
