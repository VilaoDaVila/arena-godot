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

func current_enemy() -> Dictionary:
	return {} if finished() else GameConfig.enemy_by_id(order[index])

func stage() -> int:
	return 0 if finished() else int(current_enemy()["stage"])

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
	var id: String = order[index]
	var pos := battle_in_stage()
	var r := progression.award_victory(id, grade)
	var card_granted := false
	if r.get("first_victory", false) and GameConfig.CARD_AFTER_BATTLES.has(pos):
		progression.grant_card()
		card_granted = true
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
	if GameConfig.RESTART_STAGE_ON_DEATH:
		index = stage_start_index()
	revive_used = false
	_rest()
