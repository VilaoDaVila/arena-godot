class_name Progression
extends RefCounted
## XP, níveis, pontos e cartas. Sem UI. Porta de core/progression.js.
## 14/12/2026: cada nível dá 1 ponto (máximo 30). A escolha de carta vem da campanha (grant_card),
## depois das batalhas 1 e 4 de cada estágio. Maestria média = média da última nota de cada estágio.
## A nota (C/B/A/S) chega pronta; o cálculo dela é decisão pendente.

var xp_centi: int = 0
var level: int = 1
var points := {"vit": 0, "vig": 0, "str": 0, "dex": 0, "cri": 0}
var weapon_bonuses: int = 0  # não é mais ganho (a escolha especial saiu)
var unspent_points: int = 0
var defeated: Array = []
var cards: Array = []  # ids das cartas escolhidas (repetida = nível II / III)
var pending_cards: int = 0  # escolhas de carta ainda não feitas
var card_offer: Array = []  # cartas sorteadas da escolha atual (vazio = ainda não sorteou)
var grades := {}  # última nota de cada estágio (id do inimigo -> nota); a média é a maestria média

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
	if not GameConfig.GRADE_PERCENT.has(grade):
		push_error("Nota inválida: " + grade)
		return {"first_victory": false, "xp_awarded": 0.0, "levels_gained": []}
	grades[enemy_id] = grade  # vale a última nota de cada estágio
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
		unspent_points += CartasConfig.POINTS_PER_LEVEL
	return {"first_victory": true, "xp_awarded": float(gain) / GameConfig.XP_PRECISION, "levels_gained": gained}

## NG+: as notas e os inimigos vencidos zeram (o XP e as cartas do ciclo voltam). O resto fica.
func start_cycle() -> void:
	defeated = []
	grades = {}

## Uma escolha de carta a mais (a campanha chama depois dos estágios 1 e 4).
## Devolve false, sem dar nada, se as escolhas pendentes já esgotam o baralho (23/12/2026).
func grant_card() -> bool:
	if pending_cards >= Cartas.deck_left(cards):
		return false
	pending_cards += 1
	return true

## Baralho vazio: não há o que escolher, as escolhas pendentes somem.
func discard_pending_cards() -> void:
	pending_cards = 0
	card_offer = []

## Maestria média (0 = C ... 3 = S).
func average_mastery() -> float:
	return Cartas.mastery(grades.values())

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
		card_offer = Cartas.draw_offer(cards, grades.values(), rng if rng != null else SeededRng.new(randi()))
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
	return true

func total_attribute_points() -> int:
	return points["vit"] + points["vig"] + points["str"] + points.get("dex", 0) + points.get("cri", 0) + unspent_points

func snapshot() -> Dictionary:
	return {"xp_centi": xp_centi, "level": level, "points": points.duplicate(), "weapon_bonuses": weapon_bonuses,
		"unspent_points": unspent_points, "defeated": defeated.duplicate(), "cards": cards.duplicate(),
		"pending_cards": pending_cards, "card_offer": card_offer.duplicate(), "grades": grades.duplicate()}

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
	p.pending_cards = mini(int(s.get("pending_cards", 0)), Cartas.deck_left(p.cards))  # saves antigos: escolhas sem carta no baralho
	p.card_offer = _strings(s.get("card_offer", [])).filter(func(id): return not CartasConfig.by_id(id).is_empty())
	var gs: Variant = s.get("grades", {})
	if gs is Dictionary:
		for k in gs:
			if CartasConfig.GRADE_VALUE.has(str(gs[k])) and not GameConfig.enemy_by_id(str(k)).is_empty():
				p.grades[str(k)] = str(gs[k])
	return p

static func _strings(a: Variant) -> Array:
	var out: Array = []
	if a is Array:
		for x in a:
			out.append(str(x))
	return out
