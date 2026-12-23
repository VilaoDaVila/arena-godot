extends SceneTree
## Testes do botão ATRIBUTOS: com uma luta salva a tela é só leitura; sem luta, distribui pontos e escolhe carta.
## Rodar:  godot --headless --path . --script res://tests/points_tests.gd

var failures := 0
var checks := 0
var main: Node
var menu: MenuUI

func _initialize() -> void:
	_run()

func _eq(label: String, got, want) -> void:
	checks += 1
	if got != want:
		failures += 1
		printerr("FALHOU %s: obtido=%s esperado=%s" % [label, str(got), str(want)])

func _campaign(points: int, cards: int) -> Campaign:
	var c := Campaign.new()
	c.progression.unspent_points = points
	c.progression.pending_cards = cards
	return c

## Luta em andamento → pausa → MENU INICIAL.
func _leave_fight(c: Campaign) -> void:
	menu.hide_all()
	main.campaign = c
	main._new_battle()
	main.state = "play"
	main.view.battle.enemy["hp"] = 77.0
	main._set_paused(true)
	menu.title_requested.emit()
	main._update_menu()

func _press() -> void:
	main._update_menu()
	_eq("botão ATRIBUTOS à vista", menu.points_button.visible, true)
	menu.points_button.pressed.emit()

## Aperta o botão e confere que nada muda, nem pelos botões + e CONFIRMAR.
func _check_read_only(label: String) -> void:
	var p: Progression = main.campaign.progression
	_eq(label + ": há luta salva", main.campaign.fight.is_empty(), false)
	var before := p.snapshot()
	var file := FileAccess.get_file_as_string(main.save_path)
	_press()
	_eq(label + ": abre os atributos, não a carta", [menu._points_panel.visible, menu._cards_panel.visible], [true, false])
	_eq(label + ": sem + / − / CONFIRMAR", [menu._rows["vit"]["plus"].visible, menu._rows["vit"]["minus"].visible, menu._confirm.visible], [false, false, false])
	_eq(label + ": aviso", [menu._note.is_visible_in_tree(), menu._note.text], [true, "Durante a batalha só dá para ver. Distribua os pontos entre as batalhas."])
	for k in p.points:
		menu._rows[k]["plus"].pressed.emit()
		menu._change(k, 1)
	menu._change("vit", -1)
	_eq(label + ": rascunho vazio", menu._draft.values(), [0, 0, 0, 0, 0])
	menu._draft["str"] = 1  # nem com rascunho o CONFIRMAR aplica
	menu._confirm.pressed.emit()
	menu._apply()
	_eq(label + ": progressão igual", p.snapshot(), before)
	_eq(label + ": arquivo igual", FileAccess.get_file_as_string(main.save_path), file)
	_check_card_text(label)
	menu.close_points()

func _check_card_text(label: String) -> void:
	var pending: bool = main.campaign.progression.pending_cards > 0
	_eq(label + ": linha da carta", menu._owned.visible, pending)
	if pending:
		_eq(label + ": texto da carta", menu._owned.text, "Carta pendente: você escolhe depois desta batalha.")

## Sem luta: distribui 1 ponto pelos botões de verdade.
func _check_editable(label: String) -> void:
	var p: Progression = main.campaign.progression
	_eq(label + ": sem luta salva", main.campaign.fight.is_empty(), true)
	_press()
	_spend(label, p)

func _spend(label: String, p: Progression) -> void:
	var vit: int = p.points["vit"]
	var free := p.unspent_points
	_eq(label + ": editável", [menu._points_panel.visible, menu._rows["vit"]["plus"].visible, menu._confirm.visible], [true, true, true])
	menu._rows["vit"]["plus"].pressed.emit()
	menu._confirm.pressed.emit()
	_eq(label + ": ponto aplicado", [p.points["vit"], p.unspent_points], [vit + 1, free - 1])
	_eq(label + ": ponto gravado", SaveGame.load_campaign(main.save_path).progression.points["vit"], vit + 1)

## Sem luta e com carta pendente: a carta abre primeiro, depois os pontos.
func _check_card_opens(label: String) -> void:
	var p: Progression = main.campaign.progression
	_eq(label + ": sem luta salva", main.campaign.fight.is_empty(), true)
	_press()
	_eq(label + ": abre a carta", [menu._cards_panel.visible, menu._points_panel.visible, p.card_offer.size()], [true, false, 3])
	var n := p.pending_cards
	for i in range(n):
		menu._pick(p.card_offer[0])
	_eq(label + ": carta escolhida", [p.cards.size(), p.pending_cards, menu._cards_panel.visible], [n, 0, false])
	_spend(label + " depois da carta", p)

## CONTINUAR a luta salva e terminar com vitória ou morte.
func _finish(win: bool) -> void:
	menu.start_requested.emit()
	var b: Battle = main.view.battle
	_eq("CONTINUAR: mesma luta", [main.state, b.enemy["hp"]], ["play", 77.0])
	main.countdown = 0.0  # pula o "3, 2, 1" (testado em continue_tests)
	b.enemy["timer"] = 1e9
	if win:
		b.enemy["hp"] = 1.0
		b.shoot()
	else:
		b.player["hp"] = 1.0
		b.spawn_hazard({"kind": "beam", "track": true, "width": 0.3})
	for i in range(120):
		main._process(1.0 / 60.0)
		if main.state != "play":
			break
	_eq("fim da luta", main.state, "win" if win else "dead")
	menu.hide_all()
	main._auto_points = false  # aqui interessa o botão, não a abertura sozinha
	main.end_t = 2.0

func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.save_path = "user://teste_pontos.json"
	root.add_child(main)
	await process_frame
	await process_frame
	main.set_process(false)
	menu = main.menu

	for win in [true, false]:
		var how: String = "vitória" if win else "morte"
		# só pontos
		_leave_fight(_campaign(3, 0))
		_check_read_only("luta salva com pontos")
		_finish(win)
		main.campaign.progression.pending_cards = 0  # a 1ª vitória dá uma carta; aqui só interessam os pontos
		_check_editable("após " + how)
		# carta pendente
		_leave_fight(_campaign(3, 1))
		_check_read_only("luta salva com carta")
		_finish(win)
		_check_card_opens("após %s com carta" % how)

	# reaberta do arquivo
	_leave_fight(_campaign(3, 1))
	main.campaign = SaveGame.load_campaign(main.save_path)
	main._new_battle()
	_check_read_only("reaberta do arquivo")

	# pausa: a mesma tela e o mesmo texto
	menu.start_requested.emit()
	main._set_paused(true)
	main._update_menu()
	menu.open_points(main.campaign.progression, false)
	_check_card_text("pausa")
	menu.close_points()
	main._set_paused(false)

	# sem luta: como antes
	menu.hide_all()
	main.campaign = _campaign(2, 0)
	main._new_battle()
	main.state = "title"
	_check_editable("sem luta")
	main.campaign = _campaign(2, 1)
	main._new_battle()
	_check_card_opens("sem luta com carta")
	main.campaign.progression.pending_cards = 1
	menu.open_points(main.campaign.progression, true)
	_eq("editável: texto da carta de antes", menu._owned.text, "Carta para escolher: toque em VOLTAR e em ATRIBUTOS.")

	SaveGame.erase(main.save_path)
	print("\n%d verificações, %d falhas" % [checks, failures])
	quit(1 if failures > 0 else 0)
