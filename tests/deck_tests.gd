extends SceneTree
## Testes do fim do baralho: só Especiais, só Pactos e baralho vazio (todas as cartas no nível III).
## Rodar:  godot --headless --path . --script res://tests/deck_tests.gd

const SEEDS := 2000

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

## Todas as cartas no nível III, menos as das raridades dadas (que ficam inteiras no baralho).
func _maxed(except: Array = []) -> Array:
	var out: Array = []
	for c in CartasConfig.CARDS:
		if not except.has(c["rarity"]):
			for i in range(CartasConfig.COPIES_PER_CARD):
				out.append(c["id"])
	return out

## Cópia do sorteio de antes de 23/12/2026, para provar que o baralho normal não mudou.
func _old_draw(owned: Array, grades: Array, rng: SeededRng) -> Array:
	var m := Cartas.mastery(grades)
	var ch := Cartas.rarity_chances(m)
	var offer: Array = []
	var has_pact := rng.next() * 100.0 < CartasConfig.PACT_CHANCE_PERCENT and not Cartas._pool("pact", owned, offer).is_empty()
	var slots: int = CartasConfig.OFFER_SIZE - (1 if has_pact else 0)
	for s in range(slots):
		var got_rare := false
		for id in offer:
			if CartasConfig.by_id(id)["rarity"] in ["rare", "special"]:
				got_rare = true
		var need_rare := m >= CartasConfig.GUARANTEE_RARE_FROM_MASTERY and s == slots - 1 and not got_rare
		var r := rng.next() * 100.0
		var rarity := "special" if r < ch["special"] else ("rare" if r < ch["special"] + ch["rare"] else "common")
		if need_rare and rarity == "common":
			rarity = "rare"
		var order: Array = ["special", "rare", "common"] if rarity == "special" else (["rare", "common"] if rarity == "rare" else ["common", "rare"])
		for rr in order:
			var c := Cartas._pick(Cartas._pool(rr, owned, offer), offer, rng)
			if not c.is_empty():
				offer.append(c["id"])
				break
	if offer.size() < CartasConfig.OFFER_SIZE:
		var p := Cartas._pick(Cartas._pool("pact", owned, offer), offer, rng)
		if not p.is_empty():
			offer.append(p["id"])
	return offer

func _test_draw() -> void:
	var specials := _maxed(["special"])
	var pacts := _maxed(["pact"])
	var one := _maxed()
	one.erase("brasa_eterna")
	var bad := {"especiais": 0, "pactos": 0, "uma especial": 0}
	for sd in range(1, SEEDS + 1):
		for g in [[], ["C"], ["S"]]:
			var offer := Cartas.draw_offer(specials, g, SeededRng.new(sd))
			var ids := {}
			for id in offer:
				if CartasConfig.by_id(id)["rarity"] == "special":
					ids[id] = true
			if offer.size() != 3 or ids.size() != 3:
				bad["especiais"] += 1
			if Cartas.draw_offer(pacts, g, SeededRng.new(sd)).size() != 1:  # no máximo 1 Pacto por escolha
				bad["pactos"] += 1
			if Cartas.draw_offer(one, g, SeededRng.new(sd)) != ["brasa_eterna"]:
				bad["uma especial"] += 1
	_eq("ofertas erradas no fim do baralho", bad, {"especiais": 0, "pactos": 0, "uma especial": 0})
	_eq("baralho vazio: oferta vazia", Cartas.draw_offer(_maxed(), ["S"], SeededRng.new(1)), [])

	# baralho normal (sobram pelo menos 3 comuns ou raras): mesmas cartas e mesmo consumo do sorteio
	var diffs := 0
	var compared := 0
	for sd in range(1, SEEDS + 1):
		var deck := _maxed(["special"]) + _maxed(["common", "rare", "pact"])  # as 99 cópias
		var pick := SeededRng.new(sd + 50000)
		var owned: Array = []
		for i in range(sd % 6):
			owned.append(deck.pop_at(int(pick.next() * deck.size())))
		var normal := {}
		for id in deck:
			if CartasConfig.by_id(id)["rarity"] in ["common", "rare"]:
				normal[id] = true
		if normal.size() < 3 or Cartas.hand_full(owned):  # mão cheia: sorteio novo, testado no JS e no golden
			continue
		compared += 1
		var g: Array = [[], ["C"], ["B", "A"], ["S"]][sd % 4]
		var a := SeededRng.new(sd)
		var b := SeededRng.new(sd)
		if Cartas.draw_offer(owned, g, a) != _old_draw(owned, g, b) or a.next() != b.next():
			diffs += 1
	_eq("baralho normal: ofertas diferentes de antes", diffs, 0)
	_eq("baralho normal: comparou muitas", compared > SEEDS * 0.9, true)

## Abre pela tela, como o botão ATRIBUTOS, e confere que há saída e que ficou salvo.
func _open_empty(label: String, p: Progression, unspent: int) -> void:
	var menu: MenuUI = main.menu
	menu.hide_all()
	p.unspent_points = unspent
	menu.open_rewards(p)
	_eq(label + ": sem tela de carta, pontos abertos se houver", [menu._cards_panel.visible, menu._points_panel.visible], [false, unspent > 0])
	_eq(label + ": nada pendente", [p.pending_cards, p.card_offer], [0, []])
	_eq(label + ": gravado", int(_saved()["pending_cards"]), 0)
	menu.set_points_badge(p)
	_eq(label + ": contador", menu.points_button.text, "ATRIBUTOS (%d)" % unspent if unspent > 0 else "ATRIBUTOS")
	menu.hide_all()

func _saved() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(main.save_path))["progression"]

func _test_screen() -> void:
	var menu: MenuUI = main.menu
	var closed := [0]
	menu.points_closed.connect(func(): closed[0] += 1)
	for unspent in [0, 2]:
		var c := Campaign.new()
		c.progression.cards = _maxed()
		c.progression.pending_cards = 2
		main.campaign = c
		main._save()
		_open_empty("baralho vazio, %d pontos" % unspent, c.progression, unspent)
	_eq("sem pontos: avisa que fechou", closed[0], 1)

	# save antigo com escolhas pendentes e o baralho vazio
	var old := Campaign.new()
	old.progression.cards = _maxed()
	var d: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.to_dict(old)))
	d["progression"]["pending_cards"] = 3
	d["progression"]["unspent_points"] = 1
	main.campaign = SaveGame.from_dict(d)
	menu.set_points_badge(main.campaign.progression)
	_eq("save antigo: contador só com os pontos", menu.points_button.text, "ATRIBUTOS (1)")
	main._save()
	menu.open_rewards(main.campaign.progression)
	_eq("save antigo: abre os pontos", [menu._cards_panel.visible, menu._points_panel.visible, int(_saved()["pending_cards"])], [false, true, 0])
	menu.hide_all()

	# save antigo que já estava travado só com Especiais: volta a oferecer
	d["progression"]["cards"] = _maxed(["special"])
	main.campaign = SaveGame.from_dict(d)
	menu.open_rewards(main.campaign.progression)
	_eq("save antigo só com Especiais", [main.campaign.progression.pending_cards, main.campaign.progression.card_offer.size(), menu._cards_panel.visible], [3, 3, true])
	menu.hide_all()

	# última cópia escolhida com outra escolha pendente
	var last := Campaign.new()
	last.progression.cards = _maxed()
	last.progression.cards.erase("carrasco")
	last.progression.pending_cards = 2
	main.campaign = last
	menu.open_rewards(last.progression)
	_eq("última cópia oferecida", last.progression.card_offer, ["carrasco"])
	menu._pick("carrasco")
	_eq("última cópia: fecha a tela", [menu._cards_panel.visible, last.progression.pending_cards], [false, 0])
	menu.hide_all()

## Vencer com o baralho vazio não promete carta.
func _test_grant() -> void:
	for full in [true, false]:
		var c := Campaign.new()
		c.progression.cards = _maxed()
		if not full:
			c.progression.cards.erase("carrasco")
		main.campaign = c
		main._new_battle()
		main.state = "play"
		main._on_battle_end("win")
		_eq("vitória, baralho vazio=%s" % full, [c.progression.pending_cards, main.view.result_lines.has("Nova carta para escolher!")], [0, false] if full else [1, true])
	var p := Progression.new()
	p.cards = _maxed()
	p.cards.erase("carrasco")
	p.grant_card()
	p.grant_card()
	_eq("escolhas pendentes não passam das cópias", p.pending_cards, 1)

func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.save_path = "user://teste_baralho.json"
	root.add_child(main)
	await process_frame
	main.set_process(false)
	_test_draw()
	_test_screen()
	_test_grant()
	SaveGame.erase(main.save_path)
	print("\n%d verificações, %d falhas" % [checks, failures])
	quit(1 if failures > 0 else 0)
