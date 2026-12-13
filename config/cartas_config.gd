class_name CartasConfig
extends RefCounted
## Cartas (aprovado em 13/12/2026). Espelha config/cards.js (a referência com testes).
## Níveis pares dão 2 pontos de atributo; níveis 3, 5, 7 e 9 dão uma escolha de carta (1 entre 3).
## As cartas ficam ao morrer. Números PROVISÓRIOS.
## Efeitos: "points" (pontos presos), "unspent" (pontos livres), "mods" (combate).
## Nos mods, chaves que terminam em "_mult" multiplicam; as outras somam (ver Cartas.combine_mods).

const POINTS_ON_EVEN_LEVEL := 2
const CARD_LEVELS := [3, 5, 7, 9]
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
	{"id": "treino", "name": "Treino", "category": "atributos", "rarity": "common", "text": "+2 pontos de atributo livres", "unspent": 2},
	{"id": "corpo_forte", "name": "Corpo Forte", "category": "atributos", "rarity": "common", "text": "+3 Vitalidade (+90 HP)", "points": {"vit": 3}},
	{"id": "pulmao_ferro", "name": "Pulmão de Ferro", "category": "atributos", "rarity": "common", "text": "+3 Vigor (+75 de estamina)", "points": {"vig": 3}},
	{"id": "braco_firme", "name": "Braço Firme", "category": "atributos", "rarity": "common", "text": "+3 Força (+21% de dano)", "points": {"str": 3}},
	{"id": "olho_rapido", "name": "Olho Rápido", "category": "atributos", "rarity": "common", "text": "+2 Destreza", "points": {"dex": 2}},
	{"id": "equilibrio", "name": "Equilíbrio", "category": "atributos", "rarity": "common", "text": "+1 em Vitalidade, Vigor, Força e Destreza", "points": {"vit": 1, "vig": 1, "str": 1, "dex": 1}},
	{"id": "ponta_afiada", "name": "Ponta Afiada", "category": "ataque", "rarity": "common", "text": "+12% de dano das flechas", "mods": {"damage_mult": 1.12}},
	{"id": "corda_leve", "name": "Corda Leve", "category": "ataque", "rarity": "common", "text": "Atirar custa 70 de estamina em vez de 100", "mods": {"shoot_cost_add": -30.0}},
	{"id": "misericordia", "name": "Misericórdia", "category": "ataque", "rarity": "common", "text": "+25% de dano em inimigo abaixo de 30% da vida", "mods": {"low_hp_bonus": 25.0}},
	{"id": "carrasco", "name": "Carrasco", "category": "ataque", "rarity": "rare", "text": "Dano no inimigo cansado passa de x2,33 para x3", "mods": {"recover_mult_add": 3.0 - 7.0 / 3.0}},
	{"id": "flecha_dupla", "name": "Flecha Dupla", "category": "ataque", "rarity": "rare", "text": "A cada 3 tiros, sai uma 2ª flecha com 50% do dano", "mods": {"double_shot": 3.0}},
	{"id": "contra_ataque", "name": "Contra-ataque", "category": "ataque", "rarity": "rare", "text": "Depois de um PERFEITO, o próximo tiro dá +60% de dano", "mods": {"counter_bonus": 60.0}},
	{"id": "couro_grosso", "name": "Couro Grosso", "category": "defesa", "rarity": "common", "text": "+60 de HP máximo", "mods": {"hp_flat": 60.0}},
	{"id": "pocao_encorpada", "name": "Poção Encorpada", "category": "defesa", "rarity": "common", "text": "A poção cura 50% em vez de 40%", "mods": {"potion_heal_add": 10.0}},
	{"id": "folego_brasa", "name": "Fôlego de Brasa", "category": "defesa", "rarity": "common", "text": "A estamina recupera 20% mais rápido", "mods": {"stamina_regen_mult": 1.2}},
	{"id": "escudo_cinzas", "name": "Escudo de Cinzas", "category": "defesa", "rarity": "rare", "text": "Anula o primeiro golpe de cada luta", "mods": {"shield": 1.0}},
	{"id": "pe_leve", "name": "Pé Leve", "category": "defesa", "rarity": "rare", "text": "A janela do PERFEITO cobre a rolagem toda e devolve 175 de estamina", "mods": {"perfect_window_mult": 1.5, "perfect_refund_add": 50.0}},
	{"id": "sanguessuga", "name": "Sanguessuga", "category": "defesa", "rarity": "rare", "text": "Cada flecha que acerta cura 8 HP", "mods": {"lifesteal_flat": 8.0}},
	{"id": "terceiro_frasco", "name": "Terceiro Frasco", "category": "especial", "rarity": "special", "text": "+1 poção por luta", "mods": {"potions_add": 1.0}},
	{"id": "brasa_eterna", "name": "Brasa que Não Apaga", "category": "especial", "rarity": "special", "text": "Uma vez por estágio, ao morrer, volta com 30% da vida", "mods": {"revive": 1.0}},
	{"id": "olho_tempestade", "name": "Olho da Tempestade", "category": "especial", "rarity": "special", "text": "Todo PERFEITO dispara uma flecha sozinho", "mods": {"perfect_shot": 1.0}},
	{"id": "sangue_poder", "name": "Sangue por Poder", "category": "pacto", "rarity": "pact", "text": "+35% de dano; −25% de HP máximo", "mods": {"damage_mult": 1.35, "hp_mult": 0.75}},
	{"id": "corpo_vidro", "name": "Corpo de Vidro", "category": "pacto", "rarity": "pact", "text": "+50% de dano; você leva +30% de dano", "mods": {"damage_mult": 1.5, "damage_taken_mult": 1.3}},
	{"id": "sede_seca", "name": "Sede Seca", "category": "pacto", "rarity": "pact", "text": "+30% de dano; 1 poção a menos por luta", "mods": {"damage_mult": 1.3, "potions_add": -1.0}},
	{"id": "arco_pesado", "name": "Arco Pesado", "category": "pacto", "rarity": "pact", "text": "+50% de dano por flecha; −30% de velocidade de ataque", "mods": {"damage_mult": 1.5, "aps_mult": 0.7}},
	{"id": "ganancia", "name": "Ganância", "category": "pacto", "rarity": "pact", "text": "+50% de XP; inimigos com +15% de vida", "mods": {"xp_mult": 1.5, "enemy_hp_mult": 1.15}},
]

static func by_id(id: String) -> Dictionary:
	for c in CARDS:
		if c["id"] == id:
			return c
	return {}
