class_name GameConfig
extends RefCounted
## Balanceamento centralizado. Espelha config/*.js (a referência com testes).
## Valores vindos do documento do projeto, exceto os marcados PROVISÓRIO.

# ---- XP (documento, seção 4) ----
const XP_BASE := {
	1: {"mob": 44, "boss": 100},
	2: {"mob": 50, "boss": 130},
	3: {"mob": 64, "boss": 180},
}
const GRADE_PERCENT := {"C": 100, "B": 140, "A": 190, "S": 300}  # 14/12/2026 (antes 100/120/135/150)
# Passo do nível n para o n+1 = XP_STEP_BASE + XP_STEP_GROW x (n - 1). 23/12/2026: sem nível máximo (era 30).
const XP_STEP_BASE := 68
const XP_STEP_GROW := 4
const XP_PRECISION := 100  # centi-XP: tudo inteiro, sem arredondar

# ---- Atributos (documento, seções 5 e 6, escala 5x) ----
const BASE_HP := 500
const BASE_STAMINA := 500
const BASE_DAMAGE := 35.0  # documento: 100; 35 por pedido do usuário (13/12/2026)
# 14/12/2026: 1 ponto por nível até o 30, então cada ponto vale mais ou menos metade (antes 30 / 25 / 7% / 13%).
const VIT_HP := 40  # 23/12/2026 (era 30; 15 até 22/12): com o dano maior, investir em vida precisa valer a pena
const VIG_STAMINA := 25  # 22/12/2026 (era 13); também acelera a recuperação, que acompanha a estamina máxima
const STR_DAMAGE_PERCENT := 4.5  # 22/12/2026 (era 3,5)
const POINTS_PER_LEVEL := 1
# Velocidade de ataque (flechas/s): base 0,7, só a Destreza aumenta, máximo 1,7 (confirmados).
# Destreza: +13% da base por ponto (PROVISÓRIO); 11 pontos chegam a 1,7.
const APS_BASE := 0.7
const DEX_APS_PERCENT := 11.0  # 22/12/2026 (era 9)
const APS_MAX := 2.0  # 14/12/2026 (pedido do usuário), era 1,5
# Crítico (14/12/2026): novo atributo. 5% + 6% por ponto, máximo 65%; o crítico causa o dobro do dano.
const CRIT_BASE_PERCENT := 5.0
const CRI_CRIT_PERCENT := 6.0
const CRIT_MAX_PERCENT := 65.0
const CRIT_DAMAGE_MULT := 2.0
const SPECIAL_LEVELS := []  # a escolha especial dos níveis 5 e 10 saiu (cartas, 13/12/2026)
const WEAPON_BONUS_PERCENT := 15.0
# PROVISÓRIO: "multiplicative" ou "additive"
const WEAPON_STACKING := "multiplicative"

# ---- Inimigos (documento, seção 7) ----
const MOB_HP := {
	1: [300, 400, 300, 350, 400],
	2: [400, 500, 450, 400, 500],
	3: [500, 600, 550, 500, 600],
}
# Dano dos mobs (23/12/2026, pedido do usuário): cada mob tem o dano dele, e cada ataque também.
# Referência: o golpe comum mata quem tem 500 de vida em 5 / 4 / 3 golpes nos níveis I / II / III (110 / 140 / 180);
# golpe rápido ou em sequência tira menos, golpe lento e anunciado tira mais.
# {id: {padrão (índice do MOVESETS): {tipo do ataque: dano}}}
const MOB_DAMAGE := {
	"s1_mob1": {5: {"beam": 90}, 0: {"beam": 105}},  # Sentinela: golpe duplo rápido, estocada
	"s1_mob2": {6: {"orb": 75}, 0: {"beam": 95}},  # Musgo: pedrinhas em fila, o mais fraco
	"s1_mob3": {7: {"gapring": 150}, 1: {"ring": 110}},  # Anel de Pedra: a onda com brecha esmaga
	"s1_mob4": {8: {"sweep": 90}, 4: {"sweep": 90, "beam": 115}},  # Asa Sanguínea: asas leves, o mergulho dói
	"s1_mob5": {9: {"ring": 100}, 3: {"beam": 135}},  # Totem: ondas curtas, pilares de osso
	"s2_mob1": {10: {"beam": 145}, 5: {"beam": 110}},  # Lâmina Gêmea: cruz pesada, golpe duplo rápido
	"s2_mob2": {11: {"orb": 110}, 6: {"orb": 90}},  # Enxame: muitas brasas fracas
	"s2_mob3": {12: {"beam": 175}, 0: {"beam": 130}},  # Olho Vigia: o raio de mira lenta é o mais forte do nível
	"s2_mob4": {13: {"sweep": 130, "ring": 110}, 8: {"sweep": 125}},  # Serpente: cauda
	"s2_mob5": {14: {"gapring": 190, "orb": 160}, 9: {"ring": 130}},  # Gárgula: pedra pesada
	"s3_mob1": {15: {"beam": 180}, 12: {"beam": 220}},  # Cavaleiro Oco: leque, estocada lenta
	"s3_mob2": {16: {"ring": 170, "orb": 145}, 11: {"orb": 145}},  # Flor: muitos espinhos
	"s3_mob3": {17: {"beam": 160}, 7: {"gapring": 215}},  # Espectro: rajada, grito
	"s3_mob4": {18: {"sweep": 150}, 13: {"sweep": 170, "ring": 150}},  # Sanguessuga Rainha: chicotadas que curam
	"s3_mob5": {19: {"ring": 185, "gapring": 260}, 14: {"gapring": 260, "orb": 220}},  # Colosso: o mais pesado de todos
}
# Dano dos chefes: sobe junto com o dos mobs (23/12/2026; antes 90/125/165, 115/155/200, 140/190/240).
const BOSSES := {
	1: {"hp": 2500, "damage": {"normal": 125, "strong": 160, "special": 200}},
	2: {"hp": 3500, "damage": {"normal": 155, "strong": 200, "special": 250}},
	3: {"hp": 4500, "damage": {"normal": 190, "strong": 245, "special": 300}},
}

# Pedido do usuário (13/12/2026): HP dos mobs da tabela x4. Chefes não mudam. Espelha MOB_HP_MULTIPLIER.
const MOB_HP_MULTIPLIER := 1  # o usuário preferiu reduzir o dano do jogador
const BOSS_HP_MULTIPLIER := 0.6  # chefes com 60% do HP do documento (13/12/2026)
# Cartas (13/12/2026): vida dos inimigos dos estágios 2 e 3 sobe (mobs e chefes). Espelha STAGE_HP_MULTIPLIER.
const STAGE_HP_MULTIPLIER := {1: 1.0, 2: 1.2, 3: 1.35}  # 22/12/2026 (era 1,15 / 1,25): compensa as builds que melhoraram

## Dano de um mob como {"padrão:tipo": dano}. Ex.: {"5:beam": 90, "0:beam": 105}.
static func mob_damage(id: String) -> Dictionary:
	var out := {}
	for combo in MOB_DAMAGE[id]:
		for kind in MOB_DAMAGE[id][combo]:
			out["%d:%s" % [combo, kind]] = MOB_DAMAGE[id][combo][kind]
	return out

static func enemies() -> Array:
	var list: Array = []
	for stage in [1, 2, 3]:
		for i in range(5):
			list.append({"id": "s%d_mob%d" % [stage, i + 1], "stage": stage, "kind": "mob",
				"hp": MOB_HP[stage][i] * MOB_HP_MULTIPLIER * STAGE_HP_MULTIPLIER[stage], "damage": mob_damage("s%d_mob%d" % [stage, i + 1])})
		list.append({"id": "s%d_boss" % stage, "stage": stage, "kind": "boss",
			"hp": BOSSES[stage]["hp"] * BOSS_HP_MULTIPLIER * STAGE_HP_MULTIPLIER[stage], "damage": BOSSES[stage]["damage"]})
	return list

static func enemy_by_id(id: String) -> Dictionary:
	for e in enemies():
		if e["id"] == id:
			return e
	return {}

# ---- Combate (protótipo; tudo PROVISÓRIO). Tempos em s, ângulos em rad ----
const ARENA_RADIUS := 235.0
const ORBIT_RADIUS := 200.0
const START_ANGLE := PI / 2.0
const ROLL_DURATION := 0.32
const ROLL_DISTANCE := 0.7
# Estamina em VALOR FIXO (P1, 13/12/2026): antes fração da máxima, o Vigor não fazia nada.
const ROLL_COST := 150.0
const ROLL_REGEN_DELAY := 0.6
const PERFECT_MIN := 0.04
const PERFECT_MAX := 0.28
const PERFECT_REFUND := 125.0
const PERFECT_GUARD := 0.5  # s de imunidade a tudo depois de um PERFEITO (14/12/2026, estilo Dark Souls)
# 24/12/2026, aprovado pelo usuário: golpes que só o pulo evita. Rolar por eles não dá PERFEITO e leva o dano
# (a imunidade de um PERFEITO feito em outro golpe continua valendo). Espelha jump.only em config/combat.js.
const JUMP_ONLY := ["ring"]
const JUMP_DURATION := 0.55
const JUMP_HEIGHT := 60.0
const JUMP_CLEAR := 14.0
const JUMP_COST := 100.0
const JUMP_REGEN_DELAY := 0.6
const SHOOT_DURATION := 0.4
const SHOOT_RELEASE_AT := 0.2
const ARROW_FLIGHT := 0.4
const SHOOT_COST := 100.0
const SHOOT_REGEN_DELAY := 0.35  # 22/12/2026 (era 0,7): a estamina nunca voltava entre tiros rápidos e anulava a Destreza
const DRINK_DURATION := 1.0
const DRINK_REGEN_DELAY := 0.4
const STAMINA_REGEN := 170.0  # por segundo com a estamina base; cresce com a estamina máxima (22/12/2026, era 225 fixo)
const INPUT_BUFFER := 0.3
const POTIONS_PER_BATTLE := 2  # poções no frasco
# 14/12/2026: a poção usada só volta depois de 2 estágios inteiros (usou no 1, volta no 4). Fonte Viva tira 1.
# A fogueira (depois do chefe) e a morte enchem o frasco.
const POTION_RECHARGE_BATTLES := 2
const POTION_HEAL_PERCENT := 40.0  # P9 (13/12/2026), era 50
const RECOVER_MULTIPLIER := 7.0 / 3.0  # dano no inimigo atordoado (PROVISÓRIO)
# Atordoamento (23/12/2026, pedido do usuário; o cansaço depois de cada padrão saiu): tirar STUN_DAMAGE_PERCENT da vida
# máxima em STUN_WINDOW s interrompe o inimigo por STUN_TIME s. Depois, STUN_COOLDOWN s sem poder atordoar de novo
# (o dano desse tempo não conta). No núcleo e no visual o modo continua se chamando "recover".
# 24/12/2026, pedido do usuário: limite de 60% nos mobs (era 30, passou por 45) e 20% nos chefes (era 10, passou por 30).
const STUN_DAMAGE_PERCENT := {"mob": 60.0, "boss": 20.0}
const STUN_WINDOW := 2.0
const STUN_TIME := 2.0
const STUN_COOLDOWN := 5.0
# P4 (13/12/2026): giro e anel com brecha usam a faixa especial; o padrão-assinatura (1º do moveset)
# sobe de "normal" para SIGNATURE_TIER.
const HAZARD_TIER := {"beam": "normal", "ring": "normal", "orb": "normal", "sweep": "special", "gapring": "special"}
const SIGNATURE_TIER := "strong"
# Padrões de cada inimigo (todos diferentes, 13/12/2026). Espelha movesets em config/combat.js.
# Índices em core/battle.gd (_make_combo): 0-4 protótipo; 5-19 mobs; 20-25 chefes 2 e 3.
const MOVESETS := {
	"s1_mob1": [5, 0], "s1_mob2": [6, 0], "s1_mob3": [7, 1], "s1_mob4": [8, 4], "s1_mob5": [9, 3],
	"s2_mob1": [10, 5], "s2_mob2": [11, 6], "s2_mob3": [12, 0], "s2_mob4": [13, 8], "s2_mob5": [14, 9],
	"s3_mob1": [15, 12], "s3_mob2": [16, 11], "s3_mob3": [17, 7], "s3_mob4": [18, 13], "s3_mob5": [19, 14],
	"s1_boss": [0, 1, 2, 3, 4], "s2_boss": [20, 21, 22, 3, 10], "s3_boss": [23, 24, 25, 19, 17],
}
# Ritmo dos mobs (PROVISÓRIO, espelha mobPace): um padrão novo a cada ~2,4 s
# (~60% da velocidade inicial do jogador). Chefes mantêm o ritmo do protótipo.
const MOB_ATTACK_INTERVAL := 2.4
const MOB_MIN_PAUSE := 1.5  # pausa mínima entre padrões (sem cansaço: o inimigo só espera)
# Cura dos inimigos (PROVISÓRIO). Espelha traits em config/combat.js.
# 23/12/2026: lifesteal_percent baixou porque o dano subiu; a cura por golpe ficou parecida.
# regen_percent: % do HP máximo ao terminar cada padrão. lifesteal_percent: % do dano causado.
const TRAITS := {
	"s1_mob2": {"regen_percent": 6.0}, "s1_mob4": {"lifesteal_percent": 45.0}, "s1_mob5": {"lifesteal_percent": 30.0},
	"s2_mob2": {"regen_percent": 5.0}, "s2_mob4": {"lifesteal_percent": 40.0}, "s2_mob5": {"regen_percent": 4.0},
	"s3_mob2": {"regen_percent": 4.0, "lifesteal_percent": 20.0}, "s3_mob4": {"lifesteal_percent": 50.0},
	"s3_mob5": {"regen_percent": 4.0, "lifesteal_percent": 20.0},
	"s2_boss": {"regen_percent": 1.0}, "s3_boss": {"lifesteal_percent": 18.0},  # P5, P6, P7
}

const FURY_BELOW_HP_PERCENT := 50.0
const FURY_SPEED := 0.65  # 23/12/2026 (era 0,75): preparo, sequência e pausas mais curtos
const FURY_MIN_TELEGRAPH := 0.45  # s: na fúria nenhum aviso fica mais curto que isto, para dar tempo de reagir
const START_DELAY := 1.4
const BOSS_PAUSE := 3.0  # pausa entre padrões do chefe (antes 2,1 cansado + 0,9 de espera)
const TELEGRAPH := {"beam": 0.75, "ring": 0.7, "orb": 0.9, "sweep": 0.8, "gapring": 0.9}
const ACTIVE_BEAM := 0.18
const ACTIVE_ORB := 0.2
const RING_START_RADIUS := 50.0
const RING_EXPAND_TIME := 0.6
const RING_THICKNESS := 12.0
const ORB_HIT_DISTANCE := 40.0
const SWEEP_SPEED := 2.0
const SWEEP_HIT_ANGLE := 0.12

# ---- Campanha (espelha config/campaign.js) ----
const RESTART_STAGE_ON_DEATH := true  # aprovado: morrer reinicia o estágio
# 14/12/2026 (estilo Dark Souls): a vida NÃO volta entre os estágios de um nível; a fogueira depois do chefe enche tudo.
const FULL_HP_EACH_BATTLE := false
const CARD_AFTER_BATTLES := [1, 4]  # carta depois destes estágios de cada nível (só na primeira vitória)
const PLACEHOLDER_GRADE := "C"  # usado só quando a nota não é informada
# Nota da vitória (PROVISÓRIO, espelha grade em config/campaign.js):
# penalidade = golpes recebidos + 2 x poções bebidas; S até 0, A até 2, B até 4, acima disso C.
const GRADE_POTION_WEIGHT := 2
const GRADE_MAX_PENALTY := {"S": 0, "A": 1, "B": 3}  # 14/12/2026 (antes A 2, B 4)
const GRADE_S_MIN_PERFECTS := 1  # S também exige pelo menos 1 PERFEITO na luta
# NG+ (20/12/2026, "Jeito 2"; espelha newGamePlus em config/campaign.js). Depois de zerar, a campanha
# recomeça com nível, XP, pontos e cartas; notas e "já vencido" zeram. O inimigo segue o NÍVEL do jogador:
# vida x NG_HP x NG_STAGE_HP x (poder do jogador normal do seu nível / do nível esperado daquela luta),
# dano x NG_DAMAGE x NG_STAGE_DAMAGE x (vida do normal do seu nível / do nível esperado). Normal = NG_NORMAL_SHARE, sem cartas.
# 22/12/2026: cresce a cada volta e conta as cartas (antes NG+2 em diante era igual ao NG+1).
# 23/12/2026: com o limite de 6 cartas a força das cartas para de crescer por volta do NG+2, e o nível não tem mais teto.
# As tabelas valem para as primeiras voltas (índice 0 = NG+1). Depois delas o valor cresce sem fim: x (1 + NG_*_GROW) por volta.
# Medido por simulação com várias builds; se as cartas ou os atributos mudarem, medir de novo.
const NG_HP := [1.05, 1.25, 1.4]
const NG_HP_GROW := 0.04
const NG_DAMAGE := [1.0, 1.03, 1.06]
const NG_DAMAGE_GROW := 0.02
# Ajuste por nível do jogo: o I e o II ficavam fáceis demais para quem já volta com cartas.
const NG_STAGE_HP := {1: 1.3, 2: 1.2, 3: 1.05}
const NG_STAGE_DAMAGE := {1: 1.2, 2: 1.1, 3: 1.0}
# Maior golpe possível no NG+, em parte da vida do jogador normal do nível: com a vida cheia ele nunca morre de um golpe só.
const NG_MAX_HIT := {"mob": 0.9, "boss": 0.99}
const NG_EXPECTED_GRADE := "B"
const NG_NORMAL_SHARE := {"vit": 7, "vig": 4, "str": 6, "dex": 7, "cri": 5}
