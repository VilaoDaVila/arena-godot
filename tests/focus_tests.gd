extends SceneTree
## Testes do foco: sair do app (ou da janela) no meio da luta pausa e salva; fora da luta não mexe em nada.
## O aviso da página do navegador (visibilitychange/pagehide) só existe no export web e não é testado aqui.
## Rodar:  godot --headless --path . --script res://tests/focus_tests.gd

const EVENTS := {
	"app em segundo plano": Node.NOTIFICATION_APPLICATION_PAUSED,
	"app sem foco": Node.NOTIFICATION_APPLICATION_FOCUS_OUT,
	"janela sem foco": Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT,
	"voltar do Android": Node.NOTIFICATION_WM_GO_BACK_REQUEST,
	"fechando": Node.NOTIFICATION_WM_CLOSE_REQUEST,
}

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

func _new_fight() -> Battle:
	main._set_paused(false)
	main.campaign = Campaign.new()
	main._new_battle()
	main.state = "play"
	return main.view.battle

## Painéis abertos: pausa, qualquer tela de atributos/cartas, só a leitura das cartas.
func _panels() -> Array:
	return [main.menu.is_pause_open(), main.menu.is_points_open(), main.menu.is_owned_open()]

func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.save_path = "user://teste_foco.json"
	root.add_child(main)
	await process_frame
	await process_frame
	main.set_process(false)  # o teste avança a luta sozinho
	var menu: MenuUI = main.menu

	for label in EVENTS:
		var what: int = EVENTS[label]
		# na luta: pausa, grava e o tempo para
		var b := _new_fight()
		b.enemy["hp"] = 77.0
		SaveGame.erase(main.save_path)
		main.notification(what)
		_eq(label + ": pausa a luta", [main.paused, _panels()], [true, [true, false, false]])
		var saved := SaveGame.load_campaign(main.save_path)
		_eq(label + ": grava a luta", saved != null and saved.fight.get("hp") == b.player["hp"] and saved.fight.get("enemy_hp") == 77.0, true)
		var t: float = b.enemy["timer"]
		for i in range(30):
			main._process(1.0 / 60.0)
		_eq(label + ": luta parada", b.enemy["timer"], t)

		# já pausado, com CARTAS e ATRIBUTOS por cima: continuam abertos
		menu.open_owned(main.campaign.progression)
		main.notification(what)
		_eq(label + ": CARTAS na pausa continua", [main.paused, _panels()], [true, [true, true, true]])
		menu.close_owned()
		menu.open_points(main.campaign.progression, false)
		main.notification(what)
		_eq(label + ": ATRIBUTOS na pausa continua", [main.paused, _panels()], [true, [true, true, false]])
		menu.close_points()
		_eq(label + ": fecha e volta à pausa", [main.paused, _panels()], [true, [true, false, false]])

		# fora da luta: nada abre nem fecha
		_new_fight()
		for st in ["title", "win", "dead", "done"]:
			main.state = st
			main.notification(what)
			_eq("%s em %s: nada abre" % [label, st], [main.paused, _panels()], [false, [false, false, false]])
			menu.open_points(main.campaign.progression, true)
			main.notification(what)
			_eq("%s em %s: atributos continua aberto" % [label, st], [main.paused, _panels()], [false, [false, true, false]])
			menu.close_points()

	SaveGame.erase(main.save_path)
	print("\n%d verificações, %d falhas" % [checks, failures])
	quit(1 if failures > 0 else 0)
