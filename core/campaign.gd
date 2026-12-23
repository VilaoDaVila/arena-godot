class_name Campaign
extends RefCounted
## Fluxo da campanha (porta de core/campaign.js): qual batalha vem agora, vitória e morte.
## Lógica pura. A cena cria o Battle com current_enemy() e progression.stats().

var order: Array = []  # ids na ordem de GameConfig.enemies()
var index := 0
var progression: Progression
var revive_used := false  # Brasa que Não Apaga: uma vez por estágio (volta ao entrar ou recomeçar o estágio)
var hp := -1.0  # vida que passa de um estágio pro outro (< 0 = cheia) (14/12/2026)
var potion_cd: Array = []  # por poção do frasco: estágios que faltam para voltar (0 = pronta)
var fight := {}  # luta em andamento (Battle.snapshot); vazio = a próxima luta começa do zero (22/12/2026)
var cycle := 0  # 0 = primeira volta; 1 = NG+1; ... (20/12/2026)

func _init(prog: Progression = null) -> void:
	progression = prog if prog != null else Progression.new()
	for e in GameConfig.enemies():
		order.append(e["id"])

## Nota da vitória a partir do desempenho na luta (porta de gradeFor).
## Salvo pela Brasa que Não Apaga = no máximo B.
static func grade_for(hits_taken: int, potions_used: int, revived: bool = false, perfects: int = 0) -> String:
	var penalty := hits_taken + GameConfig.GRADE_POTION_WEIGHT * potions_used
	var order := ["S", "A", "B", "C"]
	var grade := "C"
	for g in ["S", "A", "B"]:
		if penalty <= GameConfig.GRADE_MAX_PENALTY[g]:
			grade = g
			break
	if grade == "S" and perfects < GameConfig.GRADE_S_MIN_PERFECTS:
		grade = "A"
	if revived and order.find(grade) < order.find(CartasConfig.REVIVE_MAX_GRADE):
		grade = CartasConfig.REVIVE_MAX_GRADE
	return grade

## A Brasa ainda pode salvar nesta luta? (passe para o Battle)
func can_revive() -> bool:
	return progression.mods()["revive"] > 0.0 and not revive_used

## Chame quando o Battle emitir o evento "revive".
func use_revive() -> void:
	revive_used = true

func finished() -> bool:
	return index >= order.size()

## Inimigo da luta atual. No NG+, com vida e dano ajustados ao nível do jogador (ng_plus_factors).
func current_enemy() -> Dictionary:
	if finished():
		return {}
	var e: Dictionary = GameConfig.enemy_by_id(order[index])
	if cycle <= 0:
		return e
	var f := ng_plus_factors(index, progression.level, cycle)
	var out := e.duplicate(true)
	out["hp"] = float(e["hp"]) * f["hp"]
	var max_hit: float = GameConfig.NG_MAX_HIT[e["kind"]] * float(normal_stats(progression.level)["hp"])
	var dmg := {}
	for k in e["damage"]:
		dmg[k] = minf(float(e["damage"][k]) * f["damage"], max_hit)
	out["damage"] = dmg
	return out

func stage() -> int:
	return 0 if finished() else int(GameConfig.enemy_by_id(order[index])["stage"])

## Recomeça a campanha zerada como NG+: mantém nível, XP, pontos e cartas.
func start_new_game_plus() -> void:
	if not finished():
		push_error("A campanha ainda não terminou")
		return
	cycle += 1
	fight = {}
	index = 0
	revive_used = false
	_rest()
	progression.start_cycle()

# ---- NG+ (espelha normalStats / normalPower / expectedLevels / ngPlusFactors de core/campaign.js) ----

## Stats do jogador "normal" de um nível (pontos divididos como em NG_NORMAL_SHARE, sem cartas).
static func normal_stats(level: int) -> Dictionary:
	var total := 0.0
	for k in GameConfig.NG_NORMAL_SHARE:
		total += GameConfig.NG_NORMAL_SHARE[k]
	var pts := {}
	for k in GameConfig.NG_NORMAL_SHARE:
		pts[k] = GameConfig.NG_NORMAL_SHARE[k] / total * maxi(0, level - 1)
	return Stats.compute(pts)

## Poder de ataque do jogador normal: dano x tiros/s x ganho médio do crítico.
static func normal_power(level: int) -> float:
	var s := normal_stats(level)
	return float(s["damage"]) * float(s["aps"]) * (1.0 + float(s["crit"]) / 100.0 * (float(s["crit_mult"]) - 1.0))

## Nível com que se chega a cada luta da 1ª volta tirando NG_EXPECTED_GRADE em tudo.
static func expected_levels() -> Array:
	var out: Array = []
	var xp := 0
	for e in GameConfig.enemies():
		out.append(Progression.level_for_xp_centi(xp))
		xp += Progression.xp_for_victory_centi(e, GameConfig.NG_EXPECTED_GRADE)
	return out

## Valor da tabela na volta n (1 = NG+1); depois do fim cresce grow por volta, sem limite.
static func _by_cycle(table: Array, grow: float, n: int) -> float:
	return table[clampi(n, 1, table.size()) - 1] * pow(1.0 + grow, maxi(0, n - table.size()))

## {"hp", "damage"}: multiplicadores do NG+ para a luta de índice i, com o jogador no nível level, na volta n (1 = NG+1).
## Não olha a build nem as cartas reais: ficar mais forte que o esperado continua valendo.
static func ng_plus_factors(i: int, level: int, n: int = 1) -> Dictionary:
	var ref: int = expected_levels()[i]
	var st: int = GameConfig.enemies()[i]["stage"]
	return {"hp": _by_cycle(GameConfig.NG_HP, GameConfig.NG_HP_GROW, n) * GameConfig.NG_STAGE_HP[st] * normal_power(level) / normal_power(ref),
		"damage": _by_cycle(GameConfig.NG_DAMAGE, GameConfig.NG_DAMAGE_GROW, n) * GameConfig.NG_STAGE_DAMAGE[st] * float(normal_stats(level)["hp"]) / float(normal_stats(ref)["hp"])}

func stage_start_index() -> int:
	var s := stage()
	for i in range(order.size()):
		if GameConfig.enemy_by_id(order[i])["stage"] == s:
			return i
	return 0

## Posição dentro do estágio, a partir de 1.
func battle_in_stage() -> int:
	return index - stage_start_index() + 1

func battles_in_stage() -> int:
	var n := 0
	for id in order:
		if GameConfig.enemy_by_id(id)["stage"] == stage():
			n += 1
	return n

## Poções no frasco (2 + cartas).
func potion_charges() -> int:
	return maxi(0, GameConfig.POTIONS_PER_BATTLE + int(progression.mods()["potions_add"]))

func _fix_flask() -> void:
	var n := potion_charges()
	while potion_cd.size() < n:
		potion_cd.append(0)
	potion_cd.resize(n)

## Com que vida e quantas poções o jogador entra na luta atual: {"start_hp", "potions"} (passe para o Battle).
func battle_setup() -> Dictionary:
	_fix_flask()
	var max_hp: float = float(progression.stats()["hp"])
	var ready := 0
	for c in potion_cd:
		if int(c) == 0:
			ready += 1
	return {"start_hp": max_hp if hp < 0.0 else minf(max_hp, hp), "potions": ready}

## Fogueira / morte: vida cheia e frasco cheio.
func _rest() -> void:
	hp = -1.0
	potion_cd = []
	_fix_flask()

## Retorna o resultado de Progression.award_victory + "enemy_id", "grade", "card_granted", "bonfire", "finished".
## hp_left / potions_used: como o jogador saiu da luta (a vida passa pro próximo estágio).
func win(grade: String = GameConfig.PLACEHOLDER_GRADE, hp_left: float = -1.0, potions_used: int = 0) -> Dictionary:
	if finished():
		push_error("Campanha já terminou")
		return {}
	fight = {}
	var id: String = order[index]
	var pos := battle_in_stage()
	var r := progression.award_victory(id, grade)
	var card_granted := false
	if r.get("first_victory", false) and GameConfig.CARD_AFTER_BATTLES.has(pos):
		card_granted = progression.grant_card()
	# frasco: quem já estava recarregando anda 1 estágio; as usadas agora começam a recarregar
	_fix_flask()
	for i in range(potion_cd.size()):
		potion_cd[i] = maxi(0, int(potion_cd[i]) - 1)
	var wait := maxi(1, GameConfig.POTION_RECHARGE_BATTLES + int(progression.mods()["potion_recharge_add"]))
	var left := potions_used
	for i in range(potion_cd.size()):
		if left > 0 and int(potion_cd[i]) == 0:
			potion_cd[i] = wait
			left -= 1
	hp = hp_left
	var stage_before := stage()
	index += 1
	var bonfire := false
	if stage() != stage_before:
		revive_used = false
		_rest()
		bonfire = true
	r["enemy_id"] = id
	r["grade"] = grade
	r["card_granted"] = card_granted
	r["bonfire"] = bonfire
	r["finished"] = finished()
	return r

func lose() -> void:
	if finished():
		push_error("Campanha já terminou")
		return
	fight = {}
	if GameConfig.RESTART_STAGE_ON_DEATH:
		index = stage_start_index()
	revive_used = false
	_rest()
