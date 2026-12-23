class_name Efeito
extends RefCounted
## Base do efeito de um tipo de golpe. Só LÊ o golpe (dicionário de Battle.hazards): nunca muda regra, tempo ou área.
## m = {"vivo": já bate, "u": 0 a 1 do aviso, "depois": s desde o golpe (negativo no aviso),
##      "seguinte": aviso enquanto outro golpe está ativo (precisa chamar mais atenção), "sem": semente fixa do golpe}

var fx: Efeitos
var kit: FxKit

func _init(e: Efeitos) -> void:
	fx = e
	kit = e.kit

## Luta nova: apaga restos.
func limpar() -> void:
	pass

func tick(_dt: float) -> void:
	pass

func nasceu(_h: Dictionary) -> void:
	pass

## O golpe acabou de sair (uma vez): solte partículas e crie o resíduo aqui.
func bateu(_h: Dictionary) -> void:
	pass

## No plano do chão, atrás de todos os personagens.
func chao(_h: Dictionary, _m: Dictionary) -> void:
	pass

## De pé sobre o chão. Chamado 3 vezes por quadro: passe 0 = atrás do inimigo, 1 = entre inimigo e arqueiro,
## 2 = na frente do arqueiro. Desenhe em cada passe só a parte que está naquela profundidade (fx.passe_de(ponto)).
func em_pe(_h: Dictionary, _m: Dictionary, _passe: int) -> void:
	pass

## Restos no chão que continuam depois que o golpe some da regra (rachadura, mancha). Antes de chao().
func restos() -> void:
	pass
