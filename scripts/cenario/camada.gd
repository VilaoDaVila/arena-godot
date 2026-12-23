class_name CamadaCenario
extends Node2D
## Base das camadas de fundo (céu, montanhas, chão). Cada uma é filha do BattleView e é desenhada atrás dele,
## por isso pode ter shader próprio. O BattleView chama atualizar() a cada quadro, já com a câmera pronta.

var view: BattleView

func _init(v: BattleView) -> void:
	view = v
	show_behind_parent = true

func atualizar(xf: Transform2D) -> void:
	transform = xf
	queue_redraw()
