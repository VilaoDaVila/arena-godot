class_name Efeitos
extends RefCounted
## Efeitos visuais da luta: chama cada tipo de golpe (feixe, giro, onda, pedra), as partículas e os estados.
## O BattleView chama os passes na ordem de profundidade.

var view: BattleView
var kit: FxKit
var part: Particulas
var estados: Estados
var tipos := {}  # kind -> Efeito
var _lista: Array[Efeito] = []
var _vistos: Array = []  # golpes do quadro anterior: [golpe, já bateu]
var _luta: Battle
var _d_inimigo := 0.0
var _d_jogador := 0.0

func _init(v: BattleView) -> void:
	view = v
	kit = FxKit.new(v)
	part = Particulas.new(self)
	estados = Estados.new(self)
	var onda := EfeitoOnda.new(self)
	_lista = [EfeitoFeixe.new(self), EfeitoGiro.new(self), onda, EfeitoPedra.new(self)]
	tipos = {"beam": _lista[0], "sweep": _lista[1], "ring": onda, "gapring": onda, "orb": _lista[3]}

## Cores e partícula do inimigo atual: {"nucleo", "corpo", "borda", "forma"}.
func tema() -> Dictionary:
	return EfeitosConfig.MATERIAIS[EfeitosConfig.material(id_inimigo())]

func id_inimigo() -> String:
	return str(view.battle.enemy_def.get("id", ""))

# ---------- tempo ----------
func tick(dt: float) -> void:
	var b := view.battle
	if b != _luta:
		_luta = b
		_vistos = []
		part.limpar()
		estados.limpar()
		for e in _lista:
			e.limpar()
	part.tick(dt)
	estados.tick(dt)
	for e in _lista:
		e.tick(dt)
	var agora: Array = []
	for h in b.hazards:
		var bateu := false
		var novo := true
		for v in _vistos:
			if is_same(v[0], h):
				bateu = v[1]
				novo = false
				break
		var t: Efeito = tipos[h["kind"]]
		if novo:
			t.nasceu(h)
		if not bateu and h["age"] >= h["telegraph"]:
			bateu = true
			t.bateu(h)
		agora.append([h, bateu])
	_vistos = agora

func evento(e: Dictionary) -> void:
	estados.evento(e)

func _momento(h: Dictionary, algum_vivo: bool) -> Dictionary:
	var vivo: bool = h["age"] >= h["telegraph"]
	return {"vivo": vivo, "u": minf(1.0, h["age"] / h["telegraph"]), "depois": h["age"] - h["telegraph"],
		"seguinte": algum_vivo and not vivo, "sem": hash([h["kind"], h["angle"] if h["kind"] != "sweep" else h["start"], h["telegraph"], h.get("gap", 0.0)]) & 0xffff}

func _golpes() -> Array:
	var algum := false
	for h in view.battle.hazards:
		if h["age"] >= h["telegraph"]:
			algum = true
	var out: Array = []
	for h in view.battle.hazards:
		out.append([h, _momento(h, algum)])
	return out

# ---------- desenho ----------
func chao() -> void:
	kit.triangulos = 0
	var ang: float = view.battle.player["angle"]
	_d_inimigo = kit.prof(Vector2(FakeCam.CX, FakeCam.CY))
	_d_jogador = kit.prof(kit.polar(ang, GameConfig.ORBIT_RADIUS))
	for e in _lista:
		e.restos()
	kit.soltar()
	for g in _golpes():
		tipos[g[0]["kind"]].chao(g[0], g[1])
	kit.soltar()
	estados.chao()
	kit.soltar()

## Profundidade de cada passe, para o BattleView ordenar com os personagens.
func prof_do_passe(passe: int) -> float:
	return _d_inimigo + 0.01 if passe == 0 else _d_jogador + 0.01

## Em qual passe um ponto do chão deve ser desenhado.
func passe_de(p: Vector2) -> int:
	var d := kit.prof(p)
	if d > _d_inimigo:
		return 0
	return 1 if d > _d_jogador else 2

func em_pe(passe: int) -> void:
	for g in _golpes():
		tipos[g[0]["kind"]].em_pe(g[0], g[1], passe)
	part.desenhar(passe)
	kit.soltar()

## Pedra no ar (o BattleView a coloca na ordem de profundidade).
func pedra_caindo(h: Dictionary) -> void:
	(tipos["orb"] as EfeitoPedra).caindo(h, _momento(h, false))
	kit.soltar()

# ---------- visual antigo (some quando os efeitos novos entrarem) ----------
func _pulso(h: Dictionary) -> float:
	return 0.5 + 0.5 * sin(h["age"] * 22.0)

func forca_antiga(h: Dictionary, m: Dictionary) -> float:
	return minf(1.0, 0.55 + 0.45 * m["u"]) * (0.75 + 0.25 * _pulso(h)) if m["seguinte"] else m["u"]

func grossura_antiga(h: Dictionary, m: Dictionary) -> float:
	return 1.6 + 0.4 * _pulso(h) if m["seguinte"] else 1.0
