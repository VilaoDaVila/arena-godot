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

static func linha(fmt: Dictionary, id: String) -> int:
	var ls: Array = fmt["linhas"]
	for i in range(ls.size()):
		if ls[i]["id"] == id:
			return i
	return -1

static func colunas(fmt: Dictionary) -> int:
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
