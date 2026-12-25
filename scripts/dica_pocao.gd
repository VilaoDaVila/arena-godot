class_name DicaPocao
extends RefCounted
## "BEBA" com a seta descendo e o frasco piscando (25/12/2026, pedido do usuário). Só ensina: nenhuma regra muda.
## O frasco pisca sempre que a vida está baixa e há poção pronta. O BEBA só aparece até a pessoa beber PARA_APRENDER poções,
## e só quando o gole cabe na pausa do inimigo, porque levar dano no meio do gole perde a poção.
## Morrer com poção pronta faz o BEBA voltar.

const PARA_APRENDER := 2
const VIDA_BAIXA := 0.5  # parte da vida máxima
const REACAO := 0.35  # s entre ver o BEBA e o dedo deslizar: some da tela quando já não dá para reagir e beber inteiro
const NA_TELA := 0.4  # s mínimos de leitura; pausa menor que isso não mostra (mob em fúria): fica só o frasco piscando

var bebidas := 0  # goles completos até hoje; gravado nas opções
var _desde := -1.0  # battle.time em que o BEBA entrou na tela

func ativa() -> bool:
	return bebidas < PARA_APRENDER

func nova_luta() -> void:
	_desde = -1.0

## Vida baixa, com poção pronta e sem estar bebendo.
static func precisa(b: Battle) -> bool:
	return b.state == "play" and b.player["potions"] > 0 and b.player["drink_t"] <= 0.0 \
		and b.player["hp"] <= b.player["max_hp"] * VIDA_BAIXA

## Tempo mínimo até o próximo golpe poder acertar (o aviso mais curto conta). 0 com golpe na tela.
static func calma(b: Battle) -> float:
	if not b.hazards.is_empty() or not b.enemy["mode"] in ["idle", "recover"]:
		return 0.0
	var aviso: float = GameConfig.TELEGRAPH["ring"]
	return b.enemy["timer"] + (maxf(aviso * GameConfig.FURY_SPEED, GameConfig.FURY_MIN_TELEGRAPH) if b.enemy["fury"] else aviso)

## Chame a cada evento da luta. Devolve true se mudou algo para gravar.
func evento(e: Dictionary, b: Battle) -> bool:
	if e["type"] == "heal" and not e.get("lifesteal", false) and ativa():
		bebidas += 1
		return true
	if e["type"] == "dead" and b.player["potions"] > 0 and bebidas > 0:
		bebidas = 0
		return true
	return false

## Chame a cada quadro da luta.
func quadro(b: Battle) -> void:
	if not (ativa() and precisa(b) and calma(b) >= GameConfig.DRINK_DURATION + REACAO + (NA_TELA if _desde < 0.0 else 0.0)):
		_desde = -1.0
	elif _desde < 0.0:
		_desde = b.time

## Segundos desde que o BEBA entrou na tela, ou -1 se não é hora dele.
func idade(b: Battle) -> float:
	return -1.0 if _desde < 0.0 or b.state != "play" else b.time - _desde
