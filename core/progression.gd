class_name Progression
extends RefCounted
## XP, níveis, pontos e escolhas especiais (níveis 5 e 10). Sem UI.
## A nota (C/B/A/S) chega pronta; o cálculo dela é decisão pendente.

var xp_centi: int = 0
var level: int = 1
var points := {"vit": 0, "vig": 0, "str": 0, "dex": 0}
var weapon_bonuses: int = 0
var unspent_points: int = 0
var pending_special: Array = []
var defeated: Array = []

static func thresholds_centi() -> Array:
	var t: Array = [0, 0]
	var acc := 0
	for need in GameConfig.XP_TO_NEXT:
		acc += need * GameConfig.XP_PRECISION
		t.append(acc)
	return t

static func level_for_xp_centi(x: int) -> int:
	var t := thresholds_centi()
	var lv := 1
	for l in range(2, GameConfig.MAX_LEVEL + 1):
		if x >= t[l]:
			lv = l
	return lv

static func xp_for_victory_centi(enemy: Dictionary, grade: String) -> int:
	if not GameConfig.GRADE_PERCENT.has(grade):
		push_error("Nota inválida: " + grade)
		return 0
	var base: int = GameConfig.XP_BASE[enemy["stage"]][enemy["kind"]]
	return base * GameConfig.GRADE_PERCENT[grade] * GameConfig.XP_PRECISION / 100

func xp() -> float:
	return float(xp_centi) / GameConfig.XP_PRECISION

func stats() -> Dictionary:
	return Stats.compute(points, weapon_bonuses)

## Retorna {"first_victory": bool, "xp_awarded": float, "levels_gained": Array}
func award_victory(enemy_id: String, grade: String) -> Dictionary:
	var enemy := GameConfig.enemy_by_id(enemy_id)
	if enemy.is_empty():
		push_error("Inimigo desconhecido: " + enemy_id)
		return {"first_victory": false, "xp_awarded": 0.0, "levels_gained": []}
	if defeated.has(enemy_id):
		return {"first_victory": false, "xp_awarded": 0.0, "levels_gained": []}
	var gain := xp_for_victory_centi(enemy, grade)
	defeated.append(enemy_id)
	xp_centi += gain
	var gained: Array = []
	var target := level_for_xp_centi(xp_centi)
	while level < target:
		level += 1
		gained.append(level)
		if GameConfig.SPECIAL_LEVELS.has(level):
			pending_special.append(level)  # substitui o ponto normal
		else:
			unspent_points += GameConfig.POINTS_PER_LEVEL
	return {"first_victory": true, "xp_awarded": float(gain) / GameConfig.XP_PRECISION, "levels_gained": gained}

func allocate_point(attr: String) -> bool:
	if not points.has(attr) or unspent_points <= 0:
		return false
	unspent_points -= 1
	points[attr] += 1
	return true

## option: "weapon" (+15% de dano) ou "attribute" (1 ponto livre)
func choose_special(lv: int, option: String) -> bool:
	var i := pending_special.find(lv)
	if i < 0 or (option != "weapon" and option != "attribute"):
		return false
	if option == "weapon":
		weapon_bonuses += 1
	else:
		unspent_points += GameConfig.POINTS_PER_LEVEL
	pending_special.remove_at(i)
	return true

func total_attribute_points() -> int:
	return points["vit"] + points["vig"] + points["str"] + points.get("dex", 0) + unspent_points

func snapshot() -> Dictionary:
	return {"xp_centi": xp_centi, "level": level, "points": points.duplicate(), "weapon_bonuses": weapon_bonuses,
		"unspent_points": unspent_points, "pending_special": pending_special.duplicate(), "defeated": defeated.duplicate()}

static func from_snapshot(s: Dictionary) -> Progression:
	var p := Progression.new()
	p.xp_centi = s["xp_centi"]; p.level = s["level"]; p.points = s["points"].duplicate()
	p.weapon_bonuses = s["weapon_bonuses"]; p.unspent_points = s["unspent_points"]
	p.pending_special = s["pending_special"].duplicate(); p.defeated = s["defeated"].duplicate()
	return p
