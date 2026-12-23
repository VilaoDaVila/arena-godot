extends SceneTree
## Folhas dos inimigos: os tipos de ataque de cada folha têm que seguir os padrões do combate,
## e as 18 folhas têm que carregar no formato completo.
## godot --headless --path . --script res://tests/folhas_tests.gd

var _n := 0
var _falhas := 0

func ok(c: bool, msg: String) -> void:
	_n += 1
	if not c:
		_falhas += 1
		print("FALHOU: ", msg)

func _initialize() -> void:
	for id in GameConfig.MOVESETS:
		var b := Battle.new(GameConfig.enemy_by_id(id), Progression.new().stats(), SeededRng.new(7))
		var tipos := {}
		for p in GameConfig.MOVESETS[id]:
			for s in b._make_combo(p):
				tipos["ring" if s["kind"] == "gapring" else s["kind"]] = true
		var da_folha: Array = Folhas.TIPOS_ATAQUE.get(id, []).duplicate()
		var do_combate: Array = tipos.keys()
		da_folha.sort()
		do_combate.sort()
		ok(da_folha == do_combate, "%s: folha %s, combate %s" % [id, da_folha, do_combate])
		var f := FolhaDesenhada.carregar_inimigo(id)
		ok(f != null and f.fmt.has("total_linhas"), "%s: folha completa" % id)
		if f == null:
			continue
		for t in do_combate:
			ok(f.tem("cast_" + t) and f.tem("strike_" + t), "%s: poses de %s" % [id, t])
			ok(f.indice("cast_" + t, 0.0, 0.0) == 0 and f.indice("cast_" + t, 0.99, 0.0) == 3, "%s: pausa no fim do preparo" % id)
			ok(f.indice("strike_" + t, 0.0, 0.0) == 0, "%s: impacto no 1o quadro do golpe" % id)
		ok(f.tex.get_width() <= 4096 and f.tex.get_height() <= 4096, "%s: textura cabe em celular antigo" % id)
	print("%d verificações, %d falhas" % [_n, _falhas])
	quit(1 if _falhas > 0 else 0)
