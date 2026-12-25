extends Node2D
## Fluxo do jogo + entrada (toque e teclado). As regras vivem em Battle e Campaign; o desenho em BattleView.
## Campanha: 18 batalhas em ordem (GameConfig.enemies()). Vencer avança; morrer volta ao 1º inimigo do estágio.

const SWIPE_MIN := 22.0
const BOSS_WIN_SILENCE := 3.6  # s sem música depois de vencer um chefe (o som da vitória toca sozinho)
const VIBRA_DANO := 70  # ms
const VIBRA_PERFEITO := 30
const VIBRA_MORTE := 300
const COUNTDOWN := 3.0  # s de "3, 2, 1" com a luta parada, ao continuar uma luta ou sair da pausa (23/12/2026)

@onready var view: BattleView = $View

var state := "title"  # "title" | "play" | "dead" | "win" | "done"
var campaign: Campaign = _load_or_new()
var save_path := SaveGame.PATH  # os testes trocam, para não mexer no save de quem roda
var paused := false
var countdown := 0.0  # > 0: contando para a luta voltar
var _save_in := 0.0  # > 0: há dano novo na luta para gravar daqui a tantos segundos
var _auto_points := false  # abre a tela de atributos sozinha depois de uma vitória com pontos novos
var menu: MenuUI
var aviso: Aviso  # aviso de arte provisória na abertura; depois que some, deixa de ser válido
var sfx: Sfx
var musica: Musica
var som: SomLuta
var opcoes := Opcoes.new()
var dica := DicaPulo.new()  # "PULE" na onda baixa, até a pessoa aprender (25/12/2026)
var dica_pocao := DicaPocao.new()  # "BEBA" com a vida baixa, idem
var telemetria: Telemetria  # registro anônimo de cada luta (25/12/2026)
var vibrou: Array = []  # últimas vibrações, em ms (para os testes)
var hitstop := 0.0  # congela a luta por um instante nos golpes fortes
var now := 0.0
var end_t := 0.0
var _ptr := {}
var _web_hide: JavaScriptObject  # guardado aqui: sem referência o ouvinte da página é apagado

func _ready() -> void:
	menu = MenuUI.new()
	add_child(menu)
	sfx = Sfx.new()
	add_child(sfx)
	musica = Musica.new()
	add_child(musica)
	som = SomLuta.new(sfx, musica)
	telemetria = Telemetria.new()
	add_child(telemetria)
	opcoes.carregar()
	dica.puladas = opcoes.ondas_puladas
	view.dica = dica
	dica_pocao.bebidas = opcoes.pocoes_bebidas
	view.dica_pocao = dica_pocao
	_apply_options()
	menu.set_opcoes(opcoes)
	menu.options_changed.connect(_apply_options)
	menu.vibration_sample.connect(func(): _vibrar(VIBRA_DANO))
	menu.som.connect(sfx.play)
	menu.pause_requested.connect(_pause)
	menu.resume_requested.connect(_resume)
	menu.points_button.pressed.connect(_open_points)
	menu.title_requested.connect(_back_to_title)
	menu.start_requested.connect(func():
		if state == "title":
			_menu_start())
	menu.progress_changed.connect(_save)
	menu.new_game_requested.connect(_new_game)
	menu.card_chosen.connect(func(offer: Array, id: String, out_id: String, before: Array):
		telemetria.escolheu(campaign, offer, id, out_id, before))
	_new_battle()
	_clear_title_attacks()
	_listen_page_hide()
	if get_tree().current_scene == self:  # só no jogo aberto de verdade: os testes e as capturas criam a cena à mão
		_show_aviso()
		if not OS.has_feature("editor"):  # F5 na Godot não conta como partida
			telemetria.iniciar()

func _show_aviso() -> void:
	aviso = Aviso.new()
	add_child(aviso)

func _apply_options() -> void:
	musica.volume_db = opcoes.db_musica()
	sfx.volume_db = opcoes.db_efeitos()
	view.tremor = opcoes.tremor
	telemetria.ligar(opcoes.dados)
	if not opcoes.numeros:
		view.nums.clear()

## Vibração do celular: só em levar dano, PERFEITO e morte. Onde não há motor (PC, iPhone no navegador) não faz nada.
func _vibrar(ms: int) -> void:
	if opcoes.vibracao:
		vibrou.append(ms)
		if vibrou.size() > 16:
			vibrou.pop_front()
		Input.vibrate_handheld(ms)

# ---------- salvamento (SaveGame) ----------
static func _load_or_new() -> Campaign:
	var c := SaveGame.load_campaign()
	return c if c != null else Campaign.new()

func _save() -> void:
	SaveGame.save(campaign, save_path)

## Apaga o save e volta ao título com uma campanha nova.
func _new_game() -> void:
	if not campaign.fight.is_empty():  # abandonou a luta salva (no título, view.battle é ela)
		telemetria.terminou(view.battle, campaign, "")
	SaveGame.erase(save_path)
	campaign = Campaign.new()
	_save()
	_new_battle()
	state = "title"
	end_t = 0.0

## Guarda a luta em andamento no save: ao voltar (menu ou jogo fechado) ela continua de onde parou.
func _save_fight() -> void:
	_save_in = 0.0
	if state != "play" or view.battle.state != "play":
		return
	campaign.fight = view.battle.snapshot()
	if telemetria.valendo() and not telemetria.luta.is_empty():
		campaign.fight["registro"] = telemetria.luta.duplicate(true)
	_save()

## O app perdeu o foco, foi para segundo plano ou está fechando: pausa (e salva) a luta.
## No navegador só chega o WINDOW_FOCUS_OUT; trocar de aba ou de app vem por _listen_page_hide().
func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_GO_BACK_REQUEST] \
			and is_node_ready():
		_on_focus_lost()

func _on_focus_lost() -> void:
	if state == "play":  # fora da luta não mexe em nenhum painel
		_set_paused(true)

## 23/12/2026: a Godot não avisa quando a página do navegador some (aba ou app trocado, tela apagada).
func _listen_page_hide() -> void:
	if not OS.has_feature("web"):
		return
	var doc := JavaScriptBridge.get_interface("document")
	_web_hide = JavaScriptBridge.create_callback(func(args: Array):
		if args[0].type == "pagehide" or doc.hidden:
			_on_focus_lost()
		musica.set_away(args[0].type == "pagehide" or doc.hidden))
	doc.addEventListener("visibilitychange", _web_hide)
	JavaScriptBridge.get_interface("window").addEventListener("pagehide", _web_hide)

## MENU INICIAL na pausa (22/12/2026): a luta fica salva como está e LUTAR continua dela.
func _back_to_title() -> void:
	if state != "play":
		return
	_save_fight()
	_set_paused(false)
	hitstop = 0.0
	_ptr.clear()
	_new_battle()
	_clear_title_attacks()
	state = "title"
	end_t = 0.0

## O fundo do menu inicial mostra a luta salva, mas sem golpes nem flechas no ar (o save não muda).
func _clear_title_attacks() -> void:
	view.battle.hazards = []
	view.battle.arrows = []
	view.battle.enemy["mode"] = "idle"

## Pausa pela mão do jogador (perder o foco pausa em silêncio).
func _pause() -> void:
	sfx.play("pausa")
	_set_paused(true)

## Sai da pausa pela mão do jogador: a luta volta depois da contagem.
func _resume() -> void:
	if not paused:
		return
	sfx.play("despausa")
	_set_paused(false)
	_start_countdown()

func _start_countdown() -> void:
	countdown = COUNTDOWN
	view.battle.buffer = {}
	for p in _ptr.values():  # dedo que já estava na tela não vira golpe quando a contagem acaba
		p["used"] = true

func _set_paused(on: bool) -> void:
	countdown = 0.0  # pausar cancela a contagem; sair da pausa começa outra
	paused = on and state == "play"
	if paused:
		_save_fight()
	menu.show_pause(paused)

## Botão ATRIBUTOS fora da luta. Com luta salva é só leitura, como na pausa (23/12/2026).
func _open_points() -> void:
	if campaign.fight.is_empty():
		menu.open_rewards(campaign.progression)
	else:
		menu.open_points(campaign.progression, false)

## Mostra os botões certos para o estado atual (pause só na luta; atributos fora dela).
func _update_menu() -> void:
	menu.set_progression(campaign.progression)
	menu.set_points_badge(campaign.progression)
	var overlay := menu.is_points_open()
	menu.pause_button.visible = state == "play" and not paused and not overlay
	var between := state == "title" or ((state == "win" or state == "dead") and end_t > 1.2)
	menu.points_button.visible = between and not overlay
	menu.set_title_mode(state == "title" and not overlay)
	menu.start_button.text = "LUTAR" if campaign.fight.is_empty() else "CONTINUAR"
	menu.new_game_button.visible = state == "title" and not overlay and (campaign.index > 0 or campaign.progression.level > 1)

func _new_battle() -> void:
	if campaign.finished():
		# 14/12/2026: depois de zerar não existe próxima luta; sem isto abria uma luta vazia (um mob que não ataca)
		# 20/12/2026: em vez de recomeçar do zero, entra no NG+ (mantém nível e cartas)
		campaign.start_new_game_plus()
		_save()
	var enemy := campaign.current_enemy()
	# 14/12/2026: a vida e o frasco passam de um estágio pro outro (Campaign.battle_setup); a fogueira enche.
	var prog := campaign.progression
	var setup := campaign.battle_setup()
	view.battle = Battle.new(enemy, prog.stats(), null, prog.mods(), campaign.can_revive(),
		float(setup["start_hp"]), int(setup["potions"]))
	if not campaign.fight.is_empty():
		view.battle.restore(campaign.fight)
	telemetria.nova(view.battle, campaign.fight.get("registro", {}))
	if not campaign.fight.is_empty() and not campaign.fight.has("registro"):
		telemetria.marcar_incompleta()
	som.nova(view.battle)
	dica.nova_luta()
	dica_pocao.nova_luta()
	view.enemy_name = _enemy_label(enemy)
	view.is_boss = enemy["kind"] == "boss"
	view.campaign_line = "%sEstágio %s · batalha %d de %d · nível %d" % [_ng_prefix(), ["I", "II", "III"][campaign.stage() - 1],
		campaign.battle_in_stage(), campaign.battles_in_stage(), campaign.progression.level]
	view.result_lines = []
	view.result_grade = ""
	_update_title_info()
	_auto_points = false
	countdown = 0.0
	view.cam.ca = view.battle.player["angle"]
	view.nums.clear()
	view.boss_flash = 0.0
	view.shake = 0.0
	view.msg_t = 0.0

## Dados do menu inicial: quais batalhas já foram vencidas e qual é a próxima.
func _update_title_info() -> void:
	var cleared: Array = []
	for i in range(campaign.order.size()):
		if campaign.progression.defeated.has(campaign.order[i]):
			cleared.append(i)
	var p := campaign.progression
	view.title_info = {"cleared": cleared, "current": campaign.index,
		"next": EnemyVisuals.name_for(campaign.current_enemy()["id"]),
		"level_line": "%sNível %d  ·  %s XP" % [_ng_prefix(), p.level, _xp_text(p.xp())]}

## "NG+1 · " no NG+ (vazio na primeira volta).
func _ng_prefix() -> String:
	return "NG+%d · " % campaign.cycle if campaign.cycle > 0 else ""

## Nome exibido no topo (tabela em config/enemy_visuals.gd).
func _enemy_label(enemy: Dictionary) -> String:
	return EnemyVisuals.name_for(enemy["id"]).to_upper()

func _xp_text(x: float) -> String:
	# arredondamento do XP exibido ainda pendente: mostra o valor exato (até 2 casas)
	return str(int(x)) if is_equal_approx(x, roundf(x)) else "%.2f" % x

func _on_battle_end(result: String) -> void:
	var stage_before := campaign.stage()
	if result == "win":
		var bp: Dictionary = view.battle.player
		var grade := Campaign.grade_for(bp["hits_taken"], bp["potions_used"], view.battle.revived, bp["perfects"])
		telemetria.terminou(view.battle, campaign, grade)
		var r := campaign.win(grade, float(bp["hp"]), int(bp["potions_used"]))
		var p := campaign.progression
		var lines: Array = []
		if r["first_victory"]:
			lines.append("+%s XP" % _xp_text(r["xp_awarded"]))
		else:
			lines.append("Já vencido antes: sem XP")
		view.result_grade = r["grade"]
		som.fim(true, r["grade"], r["bonfire"])
		for lv in r["levels_gained"]:
			lines.append("SUBIU PARA O NÍVEL %d" % lv)
		lines.append("Nível %d · %s XP" % [p.level, _xp_text(p.xp())])
		_auto_points = p.unspent_points > 0 or p.pending_cards > 0
		if r["bonfire"] and not r["finished"]:
			lines.append("FOGUEIRA: vida e poções cheias")
		if p.pending_cards > 0:
			lines.append("Nova carta para escolher!")
		if p.unspent_points > 0:
			lines.append("Pontos a distribuir: %d" % p.unspent_points)
		if r["finished"]:
			lines.append("Próximo: NG+%d, com nível e cartas" % (campaign.cycle + 1))
		view.result_lines = lines
		state = "done" if r["finished"] else "win"
		_save()
	else:
		telemetria.terminou(view.battle, campaign, "")
		som.fim(false, "", false)
		_vibrar(VIBRA_MORTE)
		campaign.lose()
		_save()
		view.result_lines = ["De volta ao início do estágio %s" % ["I", "II", "III"][stage_before - 1]]
		view.result_grade = ""
		state = "dead"

func _gravar_dica() -> void:
	opcoes.ondas_puladas = dica.puladas
	opcoes.pocoes_bebidas = dica_pocao.bebidas
	opcoes.salvar()

func _num(v: float, kind: String, big: bool = false) -> void:
	if not opcoes.numeros:
		return
	view.nums.append({"v": v, "kind": kind, "a": 0.0, "dx": randf_range(-14.0, 14.0), "big": big})

func _say(t: String) -> void:
	view.msg = t
	view.msg_t = 1.1

func _menu_start() -> bool:
	if state == "done" and end_t > 1.2:
		campaign.start_new_game_plus()  # 20/12/2026: campanha concluída vira NG+ (mantém nível, XP, pontos e cartas)
		_save()
		_new_battle()
		state = "title"
		return true
	if state == "title" or ((state == "dead" or state == "win") and end_t > 1.2):
		var resuming := not campaign.fight.is_empty()
		_new_battle()
		state = "play"
		sfx.play("ui_lutar")
		if resuming:
			_start_countdown()
	return state != "play"

## Escolhe a música do momento (regras em Musica.track_for). Depois de uma vitória comum a da luta segue, mais baixa.
func _update_music() -> void:
	# nas opções a música toca no volume da luta, para o jogador acertar de ouvido
	musica.ducked = (paused and not menu.is_options_open()) or countdown > 0.0 or state == "win"
	if state == "play":
		var b := view.battle
		musica.cue(Musica.track_for(view.is_boss, campaign.stage(), b.player["hp"], b.player["max_hp"], musica.current))
	elif state == "dead":
		musica.cue("")
	elif view.is_boss and state in ["win", "done"] and end_t < BOSS_WIN_SILENCE:  # a vitória do chefe soa sozinha
		musica.cue("")
	elif state != "win" or view.is_boss:  # título, fogueira e campanha concluída
		musica.cue("menu")

func _process(delta: float) -> void:
	_update_menu()
	_update_music()
	view.countdown = countdown
	if paused:
		view.queue_redraw()
		return
	var dt := minf(0.05, delta)
	now += dt
	view.now = now
	view.game_state = state
	view.end_t = end_t
	view.shake = maxf(0.0, view.shake - dt)
	view.msg_t = maxf(0.0, view.msg_t - dt)
	view.boss_flash = maxf(0.0, view.boss_flash - dt)
	view.tick(dt)
	for n in view.nums:
		n["a"] += dt
	view.nums = view.nums.filter(func(n): return n["a"] < BattleView.NUM_LIFE)

	var b := view.battle
	if state == "title":
		view.cam.spin(dt)
		b.player["angle"] = view.cam.ca
	else:
		view.cam.follow(b.player["angle"], dt)
	if state == "dead" or state == "win" or state == "done":
		end_t += dt
		if _auto_points and end_t > 1.2:
			_auto_points = false
			menu.open_rewards(campaign.progression)
			if campaign.progression.pending_cards == 0 and not view.is_boss:
				sfx.play("nivel")  # com carta para escolher, quem toca é a abertura das cartas; no chefe, a vitória ainda soa
	elif state == "play" and countdown > 0.0:
		if countdown == COUNTDOWN or (countdown > dt and ceilf(countdown) != ceilf(countdown - dt)):
			sfx.play("contagem")
		countdown = maxf(0.0, countdown - dt)
	elif state == "play" and hitstop > 0.0:
		hitstop -= dt
	elif state == "play":
		telemetria.passou(dt)
		for e in b.update(dt):
			_on_event(e)
		som.quadro()
		dica_pocao.quadro(b)
		if dica.quadro(b):
			_gravar_dica()
		if _save_in > 0.0:
			_save_in -= dt
			if _save_in <= 0.0:
				_save_fight()
		for h in b.hazards:  # tremor quando o feixe dispara
			if h["kind"] == "beam" and h["age"] >= h["telegraph"] and not h.has("shook"):
				h["shook"] = true
				view.shake = maxf(view.shake, 0.15)
		if b.state != "play":
			_save_in = 0.0
			_on_battle_end(b.state)
			_set_paused(false)
			end_t = 0.0
	view.game_state = state
	view.queue_redraw()

func _on_event(e: Dictionary) -> void:
	view.efeitos.evento(e)
	som.evento(e)
	telemetria.evento(e)
	var pulo := dica.evento(e)
	if dica_pocao.evento(e, view.battle) or pulo:
		_gravar_dica()
	# grava logo o que o jogador perde ou gasta; o dano no inimigo, no máximo 1 vez por segundo
	if e["type"] in ["playerHit", "shieldBlock", "revive"] or (e["type"] == "heal" and not e.get("lifesteal", false)):
		_save_in = 0.001
	elif e["type"] == "enemyHit" and _save_in <= 0.0:
		_save_in = 1.0
	match e["type"]:
		"enemyHit":
			if view.efeitos.estados.pode_clarear():  # com tiros rápidos, até 2 por segundo
				view.boss_flash = BattleView.BOSS_FLASH
			if e["weak"]:
				hitstop = 0.06
			view.shake = maxf(view.shake, 0.18 if e["weak"] else 0.07)
			if e.get("crit", false):
				_num(e["damage"], "crit", true)
				view.shake = maxf(view.shake, 0.12)
			else:
				_num(e["damage"], "enemy", e["weak"])
		"playerHit":
			view.shake = 0.35
			hitstop = 0.08
			_num(e["damage"], "player")
			_vibrar(VIBRA_DANO)
		"heal":
			_num(e.get("amount", 0.0), "heal")
			if not e.get("lifesteal", false):
				_say("POÇÃO")
		"shieldBlock":
			_say("ESCUDO")
			view.shake = maxf(view.shake, 0.12)
		"revive":
			campaign.use_revive()
			_say("A BRASA REACENDE")
		"enemyHeal":
			_num(e["amount"], "enemy_heal")
		"perfect":
			_say("PERFEITO")
			_vibrar(VIBRA_PERFEITO)
		"stun":
			_say("ATORDOADO")
			view.shake = maxf(view.shake, 0.2)
		"fury":
			_say("FÚRIA")
			view.shake = 0.5

# ---------- entrada ----------
func _input(event: InputEvent) -> void:
	if is_instance_valid(aviso):
		if (event is InputEventScreenTouch or event is InputEventKey) and event.pressed:
			aviso.pular()
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if paused or countdown > 0.0 or menu.blocks(event.position):
				_ptr[event.index] = {"pos": event.position, "used": true}  # toque de botão/menu ou na contagem, não é gesto
				return
			# no menu inicial só o botão LUTAR (ou Enter) começa; nas outras telas qualquer toque segue
			# e o toque que começa a próxima luta não é gesto: não atira
			var used := state != "play"
			if used and state != "title":
				_menu_start()
			_ptr[event.index] = {"pos": event.position, "used": used}
		elif _ptr.has(event.index):
			var p: Dictionary = _ptr[event.index]
			_ptr.erase(event.index)
			if not p["used"] and state == "play" and not paused and countdown <= 0.0:
				view.battle.shoot()
	elif event is InputEventScreenDrag:
		if not _ptr.has(event.index):
			return
		var p2: Dictionary = _ptr[event.index]
		if p2["used"]:
			return  # 22/12/2026: um deslizar = uma ação; só volta a valer quando o dedo sai da tela
		var d: Vector2 = event.position - p2["pos"]
		if maxf(absf(d.x), absf(d.y)) < SWIPE_MIN:
			return
		p2["used"] = true
		if state != "play" or paused or countdown > 0.0:
			return
		if absf(d.x) > absf(d.y):
			view.battle.roll(1 if d.x < 0.0 else -1)
		elif d.y < 0.0:
			view.battle.jump()
		else:
			view.battle.drink()
	elif event is InputEventKey and event.pressed:
		_on_key(event)

func _on_key(event: InputEventKey) -> void:
	var k := event.keycode
	if menu.is_owned_open():
		if k == KEY_ESCAPE and not event.echo:
			menu.close_owned()
			get_viewport().set_input_as_handled()
		return
	if menu.is_options_open():
		if k == KEY_ESCAPE and not event.echo:
			menu.close_options()
			get_viewport().set_input_as_handled()
		return
	if menu.is_points_open():
		if k == KEY_ESCAPE and not event.echo:
			menu.close_points()
			get_viewport().set_input_as_handled()
		return
	if (k == KEY_ESCAPE or k == KEY_P) and not event.echo:
		get_viewport().set_input_as_handled()
		if state == "play":
			if paused:
				_resume()
			else:
				_pause()
		return
	if paused or countdown > 0.0:
		return
	var known := [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D, KEY_UP, KEY_SPACE, KEY_W, KEY_J, KEY_ENTER, KEY_KP_ENTER, KEY_Q, KEY_DOWN]
	if not known.has(k):
		return
	get_viewport().set_input_as_handled()
	if state != "play":
		if not event.echo:
			_menu_start()
		return
	var b := view.battle
	match k:
		KEY_LEFT, KEY_A:
			b.roll(1)
		KEY_RIGHT, KEY_D:
			b.roll(-1)
		_:
			if event.echo:
				return
			match k:
				KEY_UP, KEY_SPACE:
					b.jump()
				KEY_W, KEY_J, KEY_ENTER, KEY_KP_ENTER:
					b.shoot()
				_:
					b.drink()
