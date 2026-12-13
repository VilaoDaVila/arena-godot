extends SceneTree
## Compara o port GDScript com os vetores gerados pelo núcleo JS (tools/gen_golden.js).
## Rodar:  godot --headless --path godot --script res://tests/run_tests.gd
## Sai com código 0 se tudo passar, 1 se algo falhar.

var failures := 0
var checks := 0

func _init() -> void:
	var f := FileAccess.open("res://tests/golden.json", FileAccess.READ)
	if f == null:
		printerr("golden.json não encontrado. Rode: node tools/gen_golden.js")
		quit(1)
		return
	var g: Dictionary = JSON.parse_string(f.get_as_text())
	_test_progression(g["progression"])
	_test_stats(g["stats"])
	_test_rng(g["rng"]["seed42"])
	_test_battles(g["battles"])
	print("\n%d verificações, %d falhas" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _near(a: float, b: float) -> bool:
	return absf(a - b) <= 1e-6 * maxf(1.0, absf(b))

func _eq(label: String, got, want) -> void:
	checks += 1
	var ok := false
	if (got is float or got is int) and (want is float or want is int):
		ok = _near(float(got), float(want))
	else:
		ok = (got == want)
	if not ok:
		failures += 1
		printerr("FALHOU %s: obtido=%s esperado=%s" % [label, str(got), str(want)])

func _test_progression(cases: Array) -> void:
	for c in cases:
		var p := Progression.new()
		for e in GameConfig.enemies():
			if c["upToBoss3"] and e["id"] == "s3_boss":
				break
			p.award_victory(e["id"], c["grade"])
		var tag := "prog %s%s" % [c["grade"], " até boss3" if c["upToBoss3"] else ""]
		_eq(tag + " xp", p.xp(), c["xp"])
		_eq(tag + " nível", p.level, int(c["level"]))
		_eq(tag + " pontos", p.unspent_points, int(c["unspent"]))
		_eq(tag + " especiais", p.pending_special.size(), c["pending"].size())
	# regras pontuais
	var q := Progression.new()
	_eq("1ª vitória", q.award_victory("s1_mob1", "A")["xp_awarded"], 59.4)
	_eq("repetida sem XP", q.award_victory("s1_mob1", "S")["first_victory"], false)
	var s := Progression.new()
	for e in GameConfig.enemies():
		s.award_victory(e["id"], "S")
	s.choose_special(5, "attribute")
	s.choose_special(10, "weapon")
	_eq("pontos totais nível 10 (misto)", s.total_attribute_points(), 8)
	var r := Progression.from_snapshot(s.snapshot())
	_eq("snapshot", r.snapshot(), s.snapshot())

func _test_stats(cases: Array) -> void:
	for c in cases:
		var pts := {}
		for k in c["points"]:
			pts[k] = int(c["points"][k])
		var got := Stats.compute(pts, int(c["weapon"]))
		for k in ["hp", "stamina", "damage"]:
			_eq("stats %s %s" % [str(c["points"]), k], got[k], c["result"][k])

func _test_rng(want: Array) -> void:
	var r := SeededRng.new(42)
	for i in range(want.size()):
		_eq("rng[%d]" % i, r.next(), want[i])

func _test_battles(cases: Array) -> void:
	for c in cases:
		var rng := SeededRng.new(int(c["seed"]))
		var stats := Stats.compute({}, 0)
		var b := Battle.new(GameConfig.enemy_by_id("s1_boss"), stats, rng)
		var types: Array = []
		for o in c["ops"]:
			match o["op"]:
				"calm":
					b.enemy["timer"] = 1e9
				"set":
					_set_key(b, o["key"], o["value"])
				"roll":
					b.roll(int(o["dir"]))
				"jump":
					b.jump()
				"shoot":
					b.shoot()
				"drink":
					b.drink()
				"spawn":
					var s := {"kind": o["kind"]}
					if o.has("width"):
						s["width"] = o["width"]
					if o.has("dir"):
						s["dir"] = int(o["dir"])
					if o.has("rel_angle"):
						s["angle"] = b.player["angle"] + o["rel_angle"]
					b.spawn_hazard(s)
				"run":
					var dt := 1.0 / 60.0
					var t := 0.0
					while t < o["secs"]:
						for e in b.update(dt):
							types.append("combo%d" % e["index"] if e["type"] == "combo" else e["type"])
						t += dt
		var w: Dictionary = c["expected"]
		var n: String = "batalha " + c["name"]
		_eq(n + " estado", b.state, w["state"])
		_eq(n + " hp jogador", b.player["hp"], w["player_hp"])
		_eq(n + " estamina", b.player["stamina"], w["stamina"])
		_eq(n + " poções", b.player["potions"], int(w["potions"]))
		_eq(n + " ângulo", b.player["angle"], w["angle"])
		_eq(n + " hp inimigo", b.enemy["hp"], w["enemy_hp"])
		_eq(n + " fúria", b.enemy["fury"], w["fury"])
		_eq(n + " modo", b.enemy["mode"], w["enemy_mode"])
		_eq(n + " eventos", types, w["events"])

func _set_key(b: Battle, key: String, value) -> void:
	var parts := key.split(".")
	var target: Dictionary = b.player if parts[0] == "player" else b.enemy
	if parts[1] == "mode":
		target[parts[1]] = value
	elif target[parts[1]] is int:
		target[parts[1]] = int(value)
	else:
		target[parts[1]] = float(value)
