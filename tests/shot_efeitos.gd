extends SceneTree
## Captura os efeitos ao longo do tempo (o jogo roda de verdade, a 60 quadros por segundo).
## OUT=/tmp/efeitos xvfb-run -a godot --path . --rendering-driver opengl3 --fixed-fps 60 --script res://tests/shot_efeitos.gd
## Cada cena: SO="feixe:s1_boss,onda:s2_mob5,acerto:s1_mob1". Sem SO, tira um conjunto padrão.
## TEMPOS="-0.5,-0.1,0.03,0.2" (opcional): segundos em relação ao golpe (ou ao evento, nos estados).
## Imagens: <cena>_<inimigo>_<ordem>_<tempo>.png

const GOLPES := {"feixe": "beam", "giro": "sweep", "onda": "ring", "brecha": "gapring", "pedra": "orb"}
const T_GOLPE := [-0.6, -0.3, -0.06, 0.03, 0.1, 0.2, 0.32, 0.5, 0.9]
const T_ESTADO := [0.02, 0.07, 0.13, 0.22, 0.35, 0.55, 0.9]
## acerto, critico, cansado (acerto no inimigo atordoado), exausto (entrada e estado de atordoado), dano, perfeito, cura (regeneração), roubo,
## furia, morte, rolar, pular, pocao, escudo
var main: Node
var cenas: Array = []
var i := -1
var t := 0.0        # tempo do jogo desde o começo da cena
var alvo := 0.0     # instante do golpe/evento
var tempos: Array = []
var n := 0
var golpe: Dictionary
var disparou := false
var espera := 10
var pico := 0
var out_dir := OS.get_environment("OUT") if OS.get_environment("OUT") != "" else "user://efeitos"

func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.save_path = "user://save_shot_efeitos.json"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var so := OS.get_environment("SO")
	if so == "":
		so = "feixe:s1_boss,giro:s2_mob1,onda:s2_mob5,brecha:s2_boss,pedra:s1_mob5,acerto:s1_mob1,critico:s1_mob1,dano:s1_mob4,perfeito:s1_mob1,furia:s3_boss,morte:s2_mob2"
	for c in so.split(","):
		cenas.append(c.split(":"))

func _comecar() -> bool:
	i += 1
	if i >= cenas.size():
		print("pico de triângulos: ", pico)
		return false
	seed(7)
	var cena: String = cenas[i][0]
	main.campaign.index = main.campaign.order.find(cenas[i][1])
	main.campaign.fight = {}
	main._new_battle()
	main.state = "play"
	main.end_t = 0.0
	main.hitstop = 0.0
	main.now = 0.0
	var b: Battle = main.view.battle
	b.enemy["timer"] = 1e9
	b.enemy["mode"] = "wait"
	main.view.cam.ca = b.player["angle"]
	t = 0.0
	n = 0
	disparou = false
	golpe = {}
	tempos = []
	var ts := OS.get_environment("TEMPOS")
	if ts != "":
		for x in ts.split(","):
			tempos.append(float(x))
	else:
		tempos = (T_GOLPE if GOLPES.has(cena) else T_ESTADO).duplicate()
	alvo = 1.6
	return true

func _disparar(cena: String) -> void:
	var b: Battle = main.view.battle
	var pa: float = b.player["angle"]
	match cena:
		"acerto", "critico", "cansado":
			if cena == "cansado":
				b.enemy["mode"] = "recover"
			b.enemy["hp"] -= 40.0
			main._on_event({"type": "enemyHit", "damage": 40.0 if cena == "acerto" else 82.0, "weak": cena == "cansado", "crit": cena == "critico"})
		"exausto":
			b.enemy["mode"] = "recover"
			b.enemy["timer"] = GameConfig.STUN_TIME
			main._on_event({"type": "stun"})
		"dano", "roubo":
			if cena == "roubo":  # cheio de vida, ele não rouba nada
				b.enemy["hp"] *= 0.6
			b._damage_player({"kind": "ring", "angle": pa})
			for e in b.events:
				main._on_event(e)
			b.events = []
		"perfeito":
			b.roll(1)
			b.player["perfect_guard"] = GameConfig.PERFECT_GUARD
			main._on_event({"type": "perfect"})
		"cura":
			main._on_event({"type": "enemyHeal", "amount": 24.0})
		"furia":
			b.enemy["hp"] = b.enemy["max_hp"] * 0.45
			b.enemy["fury"] = true
			main._on_event({"type": "fury"})
		"morte":
			b.enemy["hp"] = 0.0
			main._on_event({"type": "enemyHit", "damage": 40.0, "weak": false, "crit": false})
			main._on_event({"type": "win"})
			main.state = "win"
			main.end_t = 0.0
		"rolar":
			b.roll(1)
		"pular":
			b.jump()
		"pocao":
			b.player["hp"] *= 0.4
			main._on_event({"type": "heal", "amount": 200.0})
		"escudo":
			b.player["invulnerable"] = GameConfig.INVULN_AFTER_HIT
			main._on_event({"type": "shieldBlock", "kind": "beam"})
		"revive":
			main._on_event({"type": "revive"})

func _process(d: float) -> bool:
	if espera > 0:  # primeiros quadros: tudo carregar
		espera -= 1
		return false
	if i < 0 or n >= tempos.size():
		return not _comecar()
	pico = maxi(pico, main.view.efeitos.kit.triangulos)
	var cena: String = cenas[i][0]
	var b: Battle = main.view.battle
	# o quadro na tela é o de t; salva se ele acabou de alcançar o próximo tempo pedido
	var rel := t - alvo
	if GOLPES.has(cena) and not golpe.is_empty():
		rel = golpe["age"] - golpe["telegraph"] if rel < 0.0 else rel
	if rel >= tempos[n] - 0.001 and (disparou or not golpe.is_empty()):
		root.get_texture().get_image().save_png("%s/%s_%s_%d_%+.2f.png" % [out_dir, cena, cenas[i][1], n, tempos[n]])
		n += 1
	if GOLPES.has(cena):
		var tel: float = GameConfig.TELEGRAPH[GOLPES[cena]]
		if golpe.is_empty() and t >= alvo - tel:
			var pa: float = b.player["angle"]
			golpe = b.spawn_hazard({"kind": GOLPES[cena], "angle": pa + (0.0 if cena == "feixe" else 0.3), "width": 0.3, "dir": 1, "gap": pa + 0.6, "gap_width": 0.45})
			golpe["done"] = true  # não machuca, para a captura mostrar só o golpe
	elif not disparou and t >= alvo:
		disparou = true
		_disparar(cena)
	t += minf(0.05, d)
	return false
