class_name Progression
extends RefCounted
## XP, níveis, pontos e cartas. Sem UI. Porta de core/progression.js.
## Cartas (13/12/2026): níveis pares dão 2 pontos; níveis 3, 5, 7 e 9 dão uma escolha de carta.
## A escolha especial dos níveis 5 e 10 saiu.
## A nota (C/B/A/S) chega pronta; o cálculo dela é decisão pendente.

var xp_centi: int = 0
var level: int = 1
var points := {"vit": 0, "vig": 0, "str": 0, "dex": 0}
var weapon_bonuses: int = 0  # não é mais ganho (a escolha especial saiu)
var unspent_points: int = 0
var defeated: Array = []
var cards: Array = []  # ids das cartas escolhidas (comuns podem repetir)
var pending_cards: int = 0  # escolhas de carta ainda não feitas
var card_offer: Array = []  # cartas sorteadas da escolha atual (vazio = ainda não sorteou)
var round_grades: Array = []  # notas das lutas vencidas desde a última escolha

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

## Modificadores de combate somados de todas as cartas.
func mods() -> Dictionary:
	return Cartas.combine_mods(cards)

func stats() -> Dictionary:
	return Stats.compute(points, weapon_bonuses, mods())

## Retorna {"first_victory": bool, "xp_awarded": float, "levels_gained": Array}
func award_victory(enemy_id: String, grade: String) -> Dictionary:
	var enemy := GameConfig.enemy_by_id(enemy_id)
	if enemy.is_empty():
		push_error("Inimigo desconhecido: " + enemy_id)
		return {"first_victory": false, "xp_awarded": 0.0, "levels_gained": []}
	round_grades.append(grade)  # toda vitória conta para a maestria da próxima carta
	if defeated.has(enemy_id):
		return {"first_victory": false, "xp_awarded": 0.0, "levels_gained": []}
	var gain := int(round(xp_for_victory_centi(enemy, grade) * float(mods()["xp_mult"])))
	defeated.append(enemy_id)
	xp_centi += gain
	var gained: Array = []
	var target := level_for_xp_centi(xp_centi)
	while level < target:
		level += 1
		gained.append(level)
		if level % 2 == 0:
			unspent_points += CartasConfig.POINTS_ON_EVEN_LEVEL
		if CartasConfig.CARD_LEVELS.has(level):
			pending_cards += 1
	return {"first_victory": true, "xp_awarded": float(gain) / GameConfig.XP_PRECISION, "levels_gained": gained}

func allocate_point(attr: String) -> bool:
	if not points.has(attr) or unspent_points <= 0:
		return false
	unspent_points -= 1
	points[attr] += 1
	return true

## Cartas da escolha atual. Sorteia na primeira chamada e guarda (reabrir mostra as mesmas).
func get_card_offer(rng: SeededRng = null) -> Array:
	if pending_cards <= 0:
		return []
	if card_offer.is_empty():
		card_offer = Cartas.draw_offer(cards, round_grades, rng if rng != null else SeededRng.new(randi()))
	return card_offer.duplicate()

## Escolhe uma carta da oferta atual e aplica o efeito.
func pick_card(id: String) -> bool:
	if not card_offer.has(id):
		return false
	var c := CartasConfig.by_id(id)
	cards.append(id)
	var pts: Dictionary = c.get("points", {})
	for attr in pts:
		points[attr] += pts[attr]
	unspent_points += int(c.get("unspent", 0))
	card_offer = []
	pending_cards -= 1
	if pending_cards == 0:
		round_grades = []
	return true

func total_attribute_points() -> int:
	return points["vit"] + points["vig"] + points["str"] + points.get("dex", 0) + unspent_points

func snapshot() -> Dictionary:
	return {"xp_centi": xp_centi, "level": level, "points": points.duplicate(), "weapon_bonuses": weapon_bonuses,
		"unspent_points": unspent_points, "defeated": defeated.duplicate(), "cards": cards.duplicate(),
		"pending_cards": pending_cards, "card_offer": card_offer.duplicate(), "round_grades": round_grades.duplicate()}

## Reconstrói a partir de snapshot() (também de um JSON lido do disco, onde todo número vira float).
static func from_snapshot(s: Dictionary) -> Progression:
	var p := Progression.new()
	p.xp_centi = int(s.get("xp_centi", 0))
	p.level = clampi(int(s.get("level", 1)), 1, GameConfig.MAX_LEVEL)
	var pts: Dictionary = s.get("points", {})
	for k in p.points:
		p.points[k] = int(pts.get(k, 0))
	p.weapon_bonuses = int(s.get("weapon_bonuses", 0))
	p.unspent_points = int(s.get("unspent_points", 0))
	p.defeated = _strings(s.get("defeated", []))
	p.cards = _strings(s.get("cards", [])).filter(func(id): return not CartasConfig.by_id(id).is_empty())
	p.pending_cards = int(s.get("pending_cards", 0))
	p.card_offer = _strings(s.get("card_offer", [])).filter(func(id): return not CartasConfig.by_id(id).is_empty())
	p.round_grades = _strings(s.get("round_grades", [])).filter(func(g): return CartasConfig.GRADE_VALUE.has(g))
	return p

static func _strings(a: Variant) -> Array:
	var out: Array = []
	if a is Array:
		for x in a:
			out.append(str(x))
	return out
