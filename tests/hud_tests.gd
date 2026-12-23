extends SceneTree
## Testes do HUD: um frasco por poção que o jogador tem com as cartas, sem encostar na barra de vida nem na pausa.
## Rodar:  godot --headless --path . --script res://tests/hud_tests.gd

const FLASK_W := 14.0  # largura do desenho (UIStyle.flask)
const LIFE_BAR_END := 200.0  # _draw_hud: Rect2(30, top, 170, 9)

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

func _fight(cards: Array, potion_cd: Array = []) -> Battle:
	var c := Campaign.new()
	c.progression.cards = cards.duplicate()
	c.potion_cd = potion_cd.duplicate()
	main.campaign = c
	main._new_battle()
	main.state = "play"
	return main.view.battle

## Cheio/vazio de cada frasco desenhado.
func _full() -> Array:
	return main.view.flasks().map(func(f): return f["full"])

func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.save_path = "user://teste_hud.json"
	root.add_child(main)
	await process_frame
	main.set_process(false)

	var tf := "terceiro_frasco"
	for t in [
		["sem cartas", [], 2],
		["Terceiro Frasco I", [tf], 3],
		["Terceiro Frasco II", [tf, tf], 4],
		["Terceiro Frasco III", [tf, tf, tf], 5],
		["Sede Seca", ["sede_seca"], 1],
		["Sede Seca III", ["sede_seca", "sede_seca", "sede_seca"], 1],
		["Terceiro Frasco + Sede Seca", [tf, "sede_seca"], 2],
	]:
		var b := _fight(t[1])
		var want: Array = []
		want.resize(t[2])
		want.fill(true)
		_eq("%s: frascos cheios" % t[0], _full(), want)
		_eq("%s: igual às poções da luta" % t[0], main.view.flasks().size(), b.player["potions"])
		var last := LIFE_BAR_END
		for f in main.view.flasks():
			_eq("%s: não encosta no que vem antes" % t[0], f["x"] > last, true)
			last = f["x"] + FLASK_W
		_eq("%s: termina antes da pausa" % t[0], last < main.menu.pause_button.position.x, true)

	# poção bebida vira frasco vazio, não some
	var b := _fight([tf, tf, tf])
	b.player["hp"] = 10.0
	b.drink()
	_eq("bebeu 1 de 5", _full(), [true, true, true, true, false])
	b.player["potions"] = 0
	_eq("bebeu todas", _full(), [false, false, false, false, false])
	# poção ainda recarregando de outra batalha: entra vazia
	_fight([tf], [2, 0, 0])
	_eq("recarregando", _full(), [true, true, false])

	SaveGame.erase(main.save_path)
	print("\n%d verificações, %d falhas" % [checks, failures])
	quit(1 if failures > 0 else 0)
