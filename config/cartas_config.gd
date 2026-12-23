class_name CartasConfig
extends RefCounted
## Cartas (aprovado em 13/12/2026). Espelha config/cards.js (a referência com testes).
## 14/12/2026: cada nível dá 1 ponto (máximo 30); a carta sai depois das batalhas 1 e 4 de cada estágio
## (GameConfig.CARD_AFTER_BATTLES), 6 no jogo todo. A raridade usa a maestria média de todas as notas.
## As cartas ficam ao morrer. Números PROVISÓRIOS.
## Efeitos: "points" (pontos presos), "unspent" (pontos livres), "mods" (combate).
## Nos mods, chaves que terminam em "_mult" multiplicam; as outras somam (ver Cartas.combine_mods).

## Baralho (22/12/2026, pedido do usuário): 3 cópias de cada carta. Cada escolha tira uma cópia do baralho;
## a 2ª e a 3ª cópia são melhorias da mesma carta (níveis II e III). "up_texts": texto nos níveis II e III.
## "up_mods": efeito TOTAL nos níveis II e III (sem ele, o efeito da carta soma a cada cópia).
const COPIES_PER_CARD := 3
# 23/12/2026 (pedido do usuário): no máximo HAND_LIMIT cartas diferentes. Com a mão cheia a oferta traz até
# FULL_HAND_UPGRADES melhorias das suas cartas, e o resto são cartas novas: pegar uma tira outra, e a nova entra no nível I.
const HAND_LIMIT := 6
const FULL_HAND_UPGRADES := 2
const LEVEL_NAMES := ["I", "II", "III"]

const POINTS_PER_LEVEL := 1  # 14/12/2026 (antes 2 nos níveis pares)
const OFFER_SIZE := 3
const GRADE_VALUE := {"C": 0, "B": 1, "A": 2, "S": 3}
## % de comum / rara / especial por vaga, para maestria 0 (C), 1 (B), 2 (A) e 3 (S); média quebrada interpola.
const RARITY_BY_MASTERY := [
	{"common": 80.0, "rare": 18.0, "special": 2.0},
	{"common": 65.0, "rare": 31.0, "special": 4.0},
	{"common": 50.0, "rare": 43.0, "special": 7.0},
	{"common": 35.0, "rare": 53.0, "special": 12.0},
]
const GUARANTEE_RARE_FROM_MASTERY := 2.0  # média A ou melhor: pelo menos 1 rara ou Especial
const PACT_CHANCE_PERCENT := 30.0  # no máximo 1 Pacto, no lugar de uma vaga
const LOW_HP_THRESHOLD := 30.0  # Misericórdia
const DOUBLE_SHOT_DAMAGE := 50.0  # Flecha Dupla
const REVIVE_PERCENT := 30.0  # Brasa que Não Apaga
const REVIVE_MAX_GRADE := "B"

const CATEGORY_NAMES := {"atributos": "Atributos", "ataque": "Ataque", "defesa": "Defesa", "especial": "Especial", "pacto": "Pacto"}
const RARITY_NAMES := {"common": "Comum", "rare": "Rara", "special": "Especial", "pact": "Pacto"}

const CARDS := [
	{"id": "treino", "name": "Treino", "category": "atributos", "rarity": "common", "text": "+4 pontos de atributo livres", "unspent": 4,
		"up_texts": ["+4 pontos de atributo livres (8 no total)", "+4 pontos de atributo livres (12 no total)"]},
	{"id": "corpo_forte", "name": "Corpo Forte", "category": "atributos", "rarity": "common", "text": "+2 Vitalidade (+80 HP)", "points": {"vit": 2},
		"up_texts": ["+4 Vitalidade (+160 HP)", "+6 Vitalidade (+240 HP)"]},
	{"id": "pulmao_ferro", "name": "Pulmão de Ferro", "category": "atributos", "rarity": "common", "text": "+6 Vigor (+150 de estamina)", "points": {"vig": 6},
		"up_texts": ["+12 Vigor (+300 de estamina)", "+18 Vigor (+450 de estamina)"]},
	{"id": "braco_firme", "name": "Braço Firme", "category": "atributos", "rarity": "common", "text": "+4 Força (+18% de dano)", "points": {"str": 4},
		"up_texts": ["+8 Força (+36% de dano)", "+12 Força (+54% de dano)"]},
	{"id": "olho_rapido", "name": "Olho Rápido", "category": "atributos", "rarity": "common", "text": "+3 Destreza (+33% de velocidade)", "points": {"dex": 3},
		"up_texts": ["+6 Destreza (+66% de velocidade)", "+9 Destreza (+99% de velocidade)"]},
	{"id": "instinto", "name": "Instinto", "category": "atributos", "rarity": "common", "text": "+2 Crítico (+12% de chance)", "points": {"cri": 2},
		"up_texts": ["+4 Crítico (+24% de chance)", "+6 Crítico (+36% de chance)"]},
	{"id": "equilibrio", "name": "Equilíbrio", "category": "atributos", "rarity": "common", "text": "+2 em Vitalidade, Vigor, Força e Destreza", "points": {"vit": 2, "vig": 2, "str": 2, "dex": 2},
		"up_texts": ["+4 em Vitalidade, Vigor, Força e Destreza", "+6 em Vitalidade, Vigor, Força e Destreza"]},
	{"id": "ponta_afiada", "name": "Ponta Afiada", "category": "ataque", "rarity": "common", "text": "+12% de dano das flechas", "mods": {"damage_mult": 1.12}, "up_mods": [{"damage_mult": 1.25}, {"damage_mult": 1.4}],
		"up_texts": ["+25% de dano das flechas", "+40% de dano das flechas"]},
	{"id": "corda_leve", "name": "Corda Leve", "category": "ataque", "rarity": "common", "text": "Atirar custa 70 de estamina em vez de 100", "mods": {"shoot_cost_add": -30.0},
		"up_texts": ["Atirar custa 40 de estamina em vez de 100", "Atirar custa 10 de estamina em vez de 100"]},
	{"id": "misericordia", "name": "Misericórdia", "category": "ataque", "rarity": "common", "text": "+40% de dano em inimigo abaixo de 30% da vida", "mods": {"low_hp_bonus": 40.0},
		"up_texts": ["+80% de dano em inimigo abaixo de 30% da vida", "+120% de dano em inimigo abaixo de 30% da vida"]},
	{"id": "carrasco", "name": "Carrasco", "category": "ataque", "rarity": "rare", "text": "Dano no inimigo atordoado passa de x2,33 para x3", "mods": {"recover_mult_add": 3.0 - 7.0 / 3.0},
		"up_texts": ["Dano no inimigo atordoado passa de x2,33 para x3,5", "Dano no inimigo atordoado passa de x2,33 para x4"], "up_mods": [{"recover_mult_add": 3.5 - 7.0 / 3.0}, {"recover_mult_add": 4.0 - 7.0 / 3.0}]},
	{"id": "flecha_dupla", "name": "Flecha Dupla", "category": "ataque", "rarity": "rare", "text": "A cada 3 tiros, sai uma 2ª flecha com 50% do dano", "mods": {"double_shot": 3.0},
		"up_texts": ["A cada 2 tiros, sai uma 2ª flecha com 50% do dano", "Todo tiro solta uma 2ª flecha com 50% do dano"], "up_mods": [{"double_shot": 2.0}, {"double_shot": 1.0}]},
	{"id": "olho_atento", "name": "Olho Atento", "category": "ataque", "rarity": "common", "text": "+12% de chance de crítico", "mods": {"crit_add": 12.0},
		"up_texts": ["+24% de chance de crítico", "+36% de chance de crítico"]},
	{"id": "dedos_ageis", "name": "Dedos Ágeis", "category": "ataque", "rarity": "common", "text": "+15% de velocidade de ataque", "mods": {"aps_mult": 1.15},
		"up_texts": ["+32% de velocidade de ataque", "+52% de velocidade de ataque"]},
	{"id": "ponta_serrilhada", "name": "Ponta Serrilhada", "category": "ataque", "rarity": "special", "text": "O crítico causa o triplo do dano", "mods": {"crit_damage_add": 1.0},
		"up_texts": ["O crítico causa x3,5 de dano", "O crítico causa x4 de dano"], "up_mods": [{"crit_damage_add": 1.5}, {"crit_damage_add": 2.0}]},
	{"id": "contra_ataque", "name": "Contra-ataque", "category": "ataque", "rarity": "rare", "text": "Depois de um PERFEITO, o próximo tiro dá +35% de dano", "mods": {"counter_bonus": 35.0},
		"up_texts": ["Depois de um PERFEITO, o próximo tiro dá +45% de dano", "Depois de um PERFEITO, o próximo tiro dá +60% de dano"], "up_mods": [{"counter_bonus": 45.0}, {"counter_bonus": 60.0}]},
	{"id": "couro_grosso", "name": "Couro Grosso", "category": "defesa", "rarity": "common", "text": "+60 de HP máximo", "mods": {"hp_flat": 60.0},
		"up_texts": ["+120 de HP máximo", "+180 de HP máximo"]},
	{"id": "pocao_encorpada", "name": "Poção Encorpada", "category": "defesa", "rarity": "common", "text": "A poção cura 50% em vez de 40%", "mods": {"potion_heal_add": 10.0},
		"up_texts": ["A poção cura 60% em vez de 40%", "A poção cura 70% em vez de 40%"]},
	{"id": "folego_brasa", "name": "Fôlego de Brasa", "category": "defesa", "rarity": "common", "text": "A estamina recupera 20% mais rápido", "mods": {"stamina_regen_mult": 1.2},
		"up_texts": ["A estamina recupera 44% mais rápido", "A estamina recupera 73% mais rápido"]},
	{"id": "fonte_viva", "name": "Fonte Viva", "category": "defesa", "rarity": "rare", "text": "A poção usada volta depois de 1 batalha (em vez de 2)", "mods": {"potion_recharge_add": -1.0},
		"up_texts": ["A poção usada volta depois de 1 batalha e cura 10% a mais", "A poção usada volta depois de 1 batalha e cura 20% a mais"], "up_mods": [{"potion_recharge_add": -1.0, "potion_heal_add": 10.0}, {"potion_recharge_add": -1.0, "potion_heal_add": 20.0}]},
	{"id": "escudo_cinzas", "name": "Escudo de Cinzas", "category": "defesa", "rarity": "special", "text": "Anula o primeiro golpe de cada batalha", "mods": {"shield": 1.0},
		"up_texts": ["Anula o primeiro golpe de cada batalha; +60 de HP máximo", "Anula o primeiro golpe de cada batalha; +120 de HP máximo"], "up_mods": [{"shield": 1.0, "hp_flat": 60.0}, {"shield": 1.0, "hp_flat": 120.0}]},
	{"id": "pe_leve", "name": "Pé Leve", "category": "defesa", "rarity": "rare", "text": "A rolagem inteira vale como PERFEITO e devolve 175 de estamina", "mods": {"perfect_window_mult": 1.5, "perfect_refund_add": 50.0},
		"up_texts": ["A rolagem inteira vale como PERFEITO e devolve 250 de estamina", "A rolagem inteira vale como PERFEITO e devolve 325 de estamina"], "up_mods": [{"perfect_window_mult": 1.5, "perfect_refund_add": 125.0}, {"perfect_window_mult": 1.5, "perfect_refund_add": 200.0}]},
	{"id": "sanguessuga", "name": "Sanguessuga", "category": "defesa", "rarity": "rare", "text": "Cada flecha que acerta cura 4 HP", "mods": {"lifesteal_flat": 4.0},
		"up_texts": ["Cada flecha que acerta cura 7 HP", "Cada flecha que acerta cura 10 HP"], "up_mods": [{"lifesteal_flat": 7.0}, {"lifesteal_flat": 10.0}]},
	{"id": "terceiro_frasco", "name": "Terceiro Frasco", "category": "especial", "rarity": "special", "text": "+1 poção no frasco", "mods": {"potions_add": 1.0},
		"up_texts": ["+2 poções no frasco", "+3 poções no frasco"], "up_mods": [{"potions_add": 2.0}, {"potions_add": 3.0}]},
	{"id": "brasa_eterna", "name": "Brasa que Não Apaga", "category": "especial", "rarity": "special", "text": "Uma vez por estágio, ao morrer, volta com 30% da vida", "mods": {"revive": 1.0},
		"up_texts": ["Uma vez por estágio, ao morrer, volta com 60% da vida", "Uma vez por estágio, ao morrer, volta com 100% da vida"], "up_mods": [{"revive": 1.0, "revive_percent_add": 30.0}, {"revive": 1.0, "revive_percent_add": 70.0}]},
	{"id": "olho_falcao", "name": "Olho do Falcão", "category": "especial", "rarity": "special", "text": "+15% de chance de crítico e o teto vai a 75%", "mods": {"crit_add": 15.0, "crit_cap_add": 10.0},
		"up_texts": ["+25% de chance de crítico e o teto vai a 80%", "+35% de chance de crítico e o teto vai a 85%"], "up_mods": [{"crit_add": 25.0, "crit_cap_add": 15.0}, {"crit_add": 35.0, "crit_cap_add": 20.0}]},
	{"id": "olho_tempestade", "name": "Olho da Tempestade", "category": "especial", "rarity": "special", "text": "Todo PERFEITO dispara uma flecha sozinho", "mods": {"perfect_shot": 1.0},
		"up_texts": ["Todo PERFEITO dispara uma flecha com +50% de dano", "Todo PERFEITO dispara uma flecha com +100% de dano"], "up_mods": [{"perfect_shot": 1.0, "perfect_shot_bonus": 50.0}, {"perfect_shot": 1.0, "perfect_shot_bonus": 100.0}]},
	{"id": "sangue_poder", "name": "Sangue por Poder", "category": "pacto", "rarity": "pact", "text": "+30% de dano; −25% de HP máximo", "mods": {"damage_mult": 1.3, "hp_mult": 0.75},
		"up_texts": ["+40% de dano; −25% de HP máximo", "+50% de dano; −25% de HP máximo"], "up_mods": [{"damage_mult": 1.4, "hp_mult": 0.75}, {"damage_mult": 1.5, "hp_mult": 0.75}]},
	{"id": "corpo_vidro", "name": "Corpo de Vidro", "category": "pacto", "rarity": "pact", "text": "+35% de dano; você leva +30% de dano", "mods": {"damage_mult": 1.35, "damage_taken_mult": 1.3},
		"up_texts": ["+50% de dano; você leva +30% de dano", "+65% de dano; você leva +30% de dano"], "up_mods": [{"damage_mult": 1.5, "damage_taken_mult": 1.3}, {"damage_mult": 1.65, "damage_taken_mult": 1.3}]},
	{"id": "sede_seca", "name": "Sede Seca", "category": "pacto", "rarity": "pact", "text": "+25% de dano; 1 poção a menos no frasco", "mods": {"damage_mult": 1.25, "potions_add": -1.0},
		"up_texts": ["+35% de dano; 1 poção a menos no frasco", "+45% de dano; 1 poção a menos no frasco"], "up_mods": [{"damage_mult": 1.35, "potions_add": -1.0}, {"damage_mult": 1.45, "potions_add": -1.0}]},
	{"id": "arco_pesado", "name": "Arco Pesado", "category": "pacto", "rarity": "pact", "text": "+40% de dano por flecha; −30% de velocidade de ataque", "mods": {"damage_mult": 1.4, "aps_mult": 0.7},
		"up_texts": ["+60% de dano por flecha; −30% de velocidade de ataque", "+80% de dano por flecha; −30% de velocidade de ataque"], "up_mods": [{"damage_mult": 1.6, "aps_mult": 0.7}, {"damage_mult": 1.8, "aps_mult": 0.7}]},
	{"id": "maos_febris", "name": "Mãos Febris", "category": "pacto", "rarity": "pact", "text": "+40% de velocidade de ataque; −10% de HP máximo", "mods": {"aps_mult": 1.4, "hp_mult": 0.9},
		"up_texts": ["+55% de velocidade de ataque; −10% de HP máximo", "+70% de velocidade de ataque; −10% de HP máximo"], "up_mods": [{"aps_mult": 1.55, "hp_mult": 0.9}, {"aps_mult": 1.7, "hp_mult": 0.9}]},
	{"id": "ganancia", "name": "Ganância", "category": "pacto", "rarity": "pact", "text": "+50% de XP; inimigos com +15% de vida", "mods": {"xp_mult": 1.5, "enemy_hp_mult": 1.15},
		"up_texts": ["+75% de XP; inimigos com +15% de vida", "+100% de XP; inimigos com +15% de vida"], "up_mods": [{"xp_mult": 1.75, "enemy_hp_mult": 1.15}, {"xp_mult": 2.0, "enemy_hp_mult": 1.15}]},
]

static func by_id(id: String) -> Dictionary:
	for c in CARDS:
		if c["id"] == id:
			return c
	return {}

## Nível da carta (0 = não tem; máximo COPIES_PER_CARD) numa lista de ids com repetição.
static func level_of(id: String, owned: Array) -> int:
	return mini(COPIES_PER_CARD, owned.count(id))

## "Ponta Afiada", "Ponta Afiada II"...
static func name_at(card: Dictionary, level: int) -> String:
	return card["name"] if level <= 1 else "%s %s" % [card["name"], LEVEL_NAMES[level - 1]]

static func text_at(card: Dictionary, level: int) -> String:
	return card["text"] if level <= 1 else card["up_texts"][level - 2]
