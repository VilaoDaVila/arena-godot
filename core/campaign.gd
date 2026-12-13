class_name Campaign
extends RefCounted
## Fluxo da campanha (porta de core/campaign.js): qual batalha vem agora, vitória e morte.
## Lógica pura. A cena cria o Battle com current_enemy() e progression.stats().

var order: Array = []  # ids na ordem de GameConfig.enemies()
var index := 0
var progression: Progression
var revive_used := false  # Brasa que Não Apaga: uma vez por estágio (volta ao entrar ou recomeçar o estágio)

func _init(prog: Progression = null) -> void:
	progression = prog if prog != null else Progression.new()
	for e in GameConfig.enemies():
		order.append(e["id"])

## Nota da vitória a partir do desempenho na luta (porta de gradeFor).
## Salvo pela Brasa que Não Apaga = no máximo B.
static func grade_for(hits_taken: int, potions_used: int, revived: bool = false) -> String:
	var penalty := hits_taken + GameConfig.GRADE_POTION_WEIGHT * potions_used
	var order := ["S", "A", "B", "C"]
	var grade := "C"
	for g in ["S", "A", "B"]:
		if penalty <= GameConfig.GRADE_MAX_PENALTY[g]:
			grade = g
			break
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

## Retorna o resultado de Progression.award_victory + "enemy_id", "grade", "finished".
func win(grade: String = GameConfig.PLACEHOLDER_GRADE) -> Dictionary:
	if finished():
		push_error("Campanha já terminou")
		return {}
	var id: String = order[index]
	var r := progression.award_victory(id, grade)
	var stage_before := stage()
	index += 1
	if stage() != stage_before:
		revive_used = false
	r["enemy_id"] = id
	r["grade"] = grade
	r["finished"] = finished()
	return r

func lose() -> void:
	if finished():
		push_error("Campanha já terminou")
		return
	if GameConfig.RESTART_STAGE_ON_DEATH:
		index = stage_start_index()
	revive_used = false
