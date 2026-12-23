extends SceneTree
## Testes da trilha: faixa certa em cada momento, virada abaixo de 50% de vida e uma música por chefe.
## Rodar:  godot --headless --path . --script res://tests/musica_tests.gd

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

func _at_hp(ratio: float) -> String:
	var p: Dictionary = main.view.battle.player
	p["hp"] = p["max_hp"] * ratio
	main._update_music()
	return main.musica.current

func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.save_path = "user://teste_musica.json"
	root.add_child(main)
	await process_frame
	main.set_process(false)
	main.campaign = Campaign.new()
	main._new_battle()
	main.state = "title"
	var m: Musica = main.musica
	for n in Musica.NAMES:
		_eq("faixa existe: " + n, m._players.has(n), true)
		_eq("faixa em loop: " + n, m._players[n].stream.loop, true)
	var d: AudioStream = m._players["luta_desespero"].stream
	_eq("o loop da virada cabe na faixa", d.get_length() > d.loop_offset + 50.0, true)

	main._update_music()
	_eq("título", m.current, "menu")
	main.state = "play"
	_eq("luta com vida cheia", _at_hp(1.0), "luta")
	_eq("exatamente 50%", _at_hp(0.5), "luta")
	_eq("abaixo de 50%", _at_hp(0.49), "luta_desespero")
	_eq("cura até 55% não volta", _at_hp(0.55), "luta_desespero")
	_eq("cura até 60% volta", _at_hp(0.6), "luta")
	_eq("cai de novo", _at_hp(0.3), "luta_desespero")
	m._process(5.0)
	_eq("só uma faixa toca", m._players.values().filter(func(p): return p.playing).size(), 1)

	main.paused = true
	main._update_music()
	_eq("pausa abaixa", m.ducked, true)
	main.paused = false
	main.state = "win"
	main._update_music()
	_eq("vitória comum mantém a música", m.current, "luta_desespero")
	main.state = "dead"
	main._update_music()
	_eq("morte silencia", m.current, "")

	for i in range(main.campaign.order.size()):
		main.campaign.index = i
		main._new_battle()
		main.state = "play"
		var boss: bool = main.view.is_boss
		var want: String = "chefe%d" % main.campaign.stage() if boss else "luta"
		_eq("luta %d" % (i + 1), _at_hp(1.0), want)
		_eq("luta %d com pouca vida" % (i + 1), _at_hp(0.2), want if boss else "luta_desespero")
		if boss:
			main.state = "win"
			main.end_t = 0.0
			main._update_music()
			_eq("a vitória do chefe toca sem música", m.current, "")
			main.end_t = main.BOSS_WIN_SILENCE
			main._update_music()
			_eq("fogueira depois do chefe", m.current, "menu")
	print("musica_tests: %d verificações, %d falhas" % [checks, failures])
	DirAccess.remove_absolute("user://teste_musica.json")
	quit(1 if failures > 0 else 0)
