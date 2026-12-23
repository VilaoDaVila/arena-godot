class_name Folhas
extends RefCounted
## Formato das folhas de sprite desenhadas à mão (só apresentação, separado do combate).
## Fonte única: o exportador (tools/exportar_sprites.gd) gera as folhas-base com este formato
## e o jogo (scripts/folha_desenhada.gd) lê as folhas desenhadas com ele.
## Uma linha por animação, uma coluna por quadro, da esquerda para a direita.
##
## Onde colocar a arte desenhada (mesmo nome do zip):
##   res://arte/personagens/arqueiro.png
##   res://arte/inimigos/<id>_<nome>.png   (ex.: s1_mob1_sentinela-cinzenta.png)
## Se o arquivo não existir, o jogo continua desenhando por código.
## Linha deixada em branco (transparente) = o jogo usa a reserva daquela animação.

const PASTA := "res://arte"

## Arqueiro: célula 160x160, pés em (80,150); na morte, pés em (112,150) (cai para a esquerda).
## "laco" = repete; senão a animação acompanha o tempo da ação (u de 0 a 1).
## "inicios" (opcional) = em que u cada quadro começa; sem ele, os quadros duram todos o mesmo tempo.
const ARQUEIRO := {
	"celula": Vector2i(160, 160),
	"pes": Vector2(80, 150),
	"pes_morte": Vector2(112, 150),
	"escala": 1.3,  # pixels da folha por unidade do desenho por código
	"linhas": [
		{"id": "idle", "nome": "parado (respirando)", "n": 6, "laco": true, "fps": 5.0},
		{"id": "shoot", "nome": "tiro: pega a flecha, encaixa, puxa, segura e solta (a flecha sai no 5º quadro)", "n": 8},
		{"id": "jump", "nome": "pulo: agacha, sobe, topo, desce e pousa", "n": 8},
		{"id": "roll", "nome": "rolar para a direita (uma volta; o jogo espelha para a esquerda)", "n": 8,
			"inicios": [0.0, 0.05, 0.10, 0.21, 0.31, 0.42, 0.57, 0.73]},
		{"id": "hurt", "nome": "dano", "n": 3},
		{"id": "drink", "nome": "beber poção", "n": 6},
		{"id": "dead", "nome": "morte (cai de lado)", "n": 8},
	],
}

## Inimigos: célula 320x400, pés em (160,384). Chefes desenhados na escala 0,92.
## preparando + golpe = 8 quadros de ataque, com a pausa clara no fim do preparo.
const INIMIGO := {
	"celula": Vector2i(320, 400),
	"pes": Vector2(160, 384),
	"escala": 1.0,
	"escala_chefe": 0.92,
	"golpe_dur": 0.4,  # segundos que a linha "golpe" leva para tocar
	"linhas": [
		{"id": "idle", "nome": "parado", "n": 6, "laco": true, "fps": 6.0},
		{"id": "cast", "nome": "preparando o ataque (o último quadro é a pausa antes do golpe)", "n": 4},
		{"id": "strike", "nome": "golpe", "n": 4},
		{"id": "rec", "nome": "cansado (hora de acertar com mais dano)", "n": 4, "laco": true, "fps": 4.0},
		{"id": "fury", "nome": "fúria, parado (abaixo de 50% de vida)", "n": 4, "laco": true, "fps": 8.0},
		{"id": "hit", "nome": "dano (opcional: em branco, o jogo faz um clarão)", "n": 1},
		{"id": "dead", "nome": "morte (opcional: em branco, o jogo derrete no chão)", "n": 6},
	],
}

## Folha completa dos inimigos (23/12/2026): um preparo e um golpe para cada tipo de ataque.
## 8 colunas. Linha 1: parado (6) + dano (1). Depois uma linha por tipo, na ordem de TIPOS_ATAQUE:
## preparando (4) + golpe (4). Depois cansado (4) + fúria (4). Última: morte (6).
## O último quadro do preparo é a pausa; o primeiro do golpe é o impacto.
## A folha antiga, de 7 linhas (INIMIGO), continua valendo: o jogo reconhece pela proporção.
## Tipos: beam = feixe, ring = onda (com ou sem brecha), orb = pedra, sweep = giro. Seguem MOVESETS.
const TIPOS_ATAQUE := {
	"s1_mob1": ["beam"], "s1_mob2": ["orb", "beam"], "s1_mob3": ["ring"], "s1_mob4": ["sweep", "beam"],
	"s1_mob5": ["ring", "beam"], "s1_boss": ["beam", "ring", "orb", "sweep"],
	"s2_mob1": ["beam"], "s2_mob2": ["orb"], "s2_mob3": ["beam"], "s2_mob4": ["sweep", "ring"],
	"s2_mob5": ["ring", "orb"], "s2_boss": ["ring", "orb", "beam", "sweep"],
	"s3_mob1": ["beam"], "s3_mob2": ["ring", "orb"], "s3_mob3": ["beam", "ring"], "s3_mob4": ["sweep", "ring"],
	"s3_mob5": ["ring", "orb"], "s3_boss": ["beam", "ring", "orb", "sweep"],
}
## Giro desenhado da esquerda para a direita, sem arma na mão: o jogo espelha conforme o lado do ataque.
const GIRO_ESPELHA := ["s1_mob4", "s2_mob4", "s3_mob4"]

static func inimigo_completo(id: String) -> Dictionary:
	var ls: Array = [
		{"id": "idle", "n": 6, "lin": 0, "laco": true, "fps": 6.0},
		{"id": "hit", "n": 1, "lin": 0, "col": 6},
	]
	var lin := 1
	for tipo in TIPOS_ATAQUE.get(id, []):
		ls.append({"id": "cast_" + tipo, "n": 4, "lin": lin, "inicios": [0.0, 0.25, 0.5, 0.7]})
		ls.append({"id": "strike_" + tipo, "n": 4, "lin": lin, "col": 4, "inicios": [0.0, 0.15, 0.4, 0.7]})
		lin += 1
	ls.append({"id": "rec", "n": 4, "lin": lin, "laco": true, "fps": 4.0})
	ls.append({"id": "fury", "n": 4, "lin": lin, "col": 4, "laco": true, "fps": 8.0})
	ls.append({"id": "dead", "n": 6, "lin": lin + 1})
	return {"celula": INIMIGO["celula"], "pes": INIMIGO["pes"], "colunas": 8, "total_linhas": lin + 2, "linhas": ls}

static func linha(fmt: Dictionary, id: String) -> int:
	var ls: Array = fmt["linhas"]
	for i in range(ls.size()):
		if ls[i]["id"] == id:
			return i
	return -1

static func colunas(fmt: Dictionary) -> int:
	if fmt.has("colunas"):
		return fmt["colunas"]
	var c := 0
	for l in fmt["linhas"]:
		c = maxi(c, int(l["n"]))
	return c

## Nome do arquivo de um inimigo, igual ao do zip (sem acento, com hífen).
static func arquivo_inimigo(id: String) -> String:
	var nm := EnemyVisuals.name_for(id).to_lower().replace(" ", "-")
	var de := "ãâáàçêéíóôõú"
	var para := "aaaaceeiooou"
	for i in range(de.length()):
		nm = nm.replace(de[i], para[i])
	return "inimigos/%s_%s" % [id, nm]

static func arquivo_arqueiro() -> String:
	return "personagens/arqueiro"
