class_name Estados
extends RefCounted
## Efeitos que não são golpe: acerto no inimigo, dano no arqueiro, PERFEITO, curas, fúria, atordoamento, morte e poeira.
## Recebe os eventos da luta e chama EstadoInimigo e EstadoJogador na camada certa. Formas em EstadoFormas.

const CLARAO_INTERVALO := 0.55  # s entre clarões: no máximo 2 por segundo somando tudo

var fx: Efeitos
var kit: FxKit
var inimigo: EstadoInimigo
var jogador: EstadoJogador
var _t := 0.0
var _ultimo_clarao := -1.0
var _levou_dano := false  # playerHit neste quadro: a cura do inimigo que vier junto é roubo de vida
var _recebe_em := -1.0  # > 0: gotas a caminho do inimigo

func _init(e: Efeitos) -> void:
	fx = e
	kit = e.kit
	var f := EstadoFormas.new(kit)
	inimigo = EstadoInimigo.new(e, f)
	jogador = EstadoJogador.new(e, f)

func limpar() -> void:
	inimigo.limpar()
	jogador.limpar()
	_recebe_em = -1.0
	_levou_dano = false

func tick(dt: float) -> void:
	_t += dt
	_levou_dano = false
	inimigo.tick(dt)
	jogador.tick(dt)
	if _recebe_em > 0.0:
		_recebe_em -= dt
		if _recebe_em <= 0.0:
			inimigo.novo("recebe")

## Pede licença para um clarão opcional (silhueta clara do inimigo). false = houve outro há pouco.
func pode_clarear() -> bool:
	if _t - _ultimo_clarao < CLARAO_INTERVALO:
		return false
	_ultimo_clarao = _t
	return true

## Evento de Battle (mesmos de main.gd: "enemyHit" {damage, weak, crit}, "playerHit", "perfect", "heal", "enemyHeal",
## "fury", "stun", "shieldBlock", "revive", "win", ...).
func evento(e: Dictionary) -> void:
	match e["type"]:
		"enemyHit":
			inimigo.acerto(e)
		"playerHit":
			_levou_dano = true
			_ultimo_clarao = _t
			jogador.novo("dano")
		"perfect":
			jogador.perfeito()
		"heal":
			jogador.novo("gole" if e.get("lifesteal", false) else "cura")
		"shieldBlock":
			jogador.escudo()
		"revive":
			jogador.revive()
		"enemyHeal":
			if _levou_dano:
				jogador.novo("roubo")
				_recebe_em = 0.36
			else:
				inimigo.novo("regenera")
		"fury":
			_ultimo_clarao = _t
			inimigo.furia()
		"stun":
			inimigo.atordoa()
		"win":
			inimigo.morte()

## No chão, por cima dos golpes e atrás de todos os personagens.
func chao() -> void:
	inimigo.chao()
	if fx.view.game_state != "title":
		jogador.chao()

## Logo antes de desenhar o inimigo. c = pés na tela, k = escala (altura local ~200).
func atras_inimigo(c: Vector2, k: float, _cansado: bool) -> void:
	inimigo.atras(c, k)

## Por cima do inimigo.
func frente_inimigo(c: Vector2, k: float, _cansado: bool) -> void:
	inimigo.frente(c, k)

## Logo antes de desenhar o arqueiro.
func atras_jogador() -> void:
	jogador.atras()

## Por cima de tudo na arena, antes dos números e do HUD.
func tela() -> void:
	if fx.view.game_state != "title":
		jogador.tela()
