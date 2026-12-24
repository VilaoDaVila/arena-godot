class_name Sfx
extends Node
## Toca os efeitos sonoros por nome: sfx.play("tiro"). Tabela em config/sons_config.gd.
## Tudo em AudioStreamPlayer simples, com variação e prioridade feitas aqui: no navegador a Godot não aplica
## efeitos de canal nem AudioStreamRandomizer, e assim o som é o mesmo no celular e no site.

const VOZES := 16
const INTERVALO := 0.06  # s: o mesmo som não repete antes disto (ex.: 8 pedras lançadas juntas soam uma vez)

var volume_db := Opcoes.db(Opcoes.PADRAO["efeitos"])  # escolha do jogador (Opcoes); vale a partir do próximo som
var historico: Array = []  # últimos sons pedidos (para os testes)
var _streams := {}  # nome -> variações
var _players: Array = []
var _uso: Array = []  # por voz: {"nome", "prioridade", "em"}
var _ultima := {}  # nome -> última variação, para não repetir
var _tocou_em := {}
var _fila: Array = []  # sons marcados para daqui a pouco: {"nome", "em", "db", "n"}
var _agora := 0.0

func _ready() -> void:
	for nome in SonsConfig.SONS:
		var lista: Array = []
		while ResourceLoader.exists("res://assets/sfx/%s_%d.wav" % [nome, lista.size() + 1]):
			lista.append(load("res://assets/sfx/%s_%d.wav" % [nome, lista.size() + 1]))
		_streams[nome] = lista
	for i in range(VOZES):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
		_uso.append({"nome": "", "prioridade": 0, "em": -1.0})
	if not OS.has_feature("web") and AudioServer.get_bus_effect_count(0) == 0:  # muitos sons juntos não estouram
		var limite := AudioEffectHardLimiter.new()
		limite.ceiling_db = -0.5
		AudioServer.add_bus_effect(0, limite)

func _process(delta: float) -> void:
	_agora += delta
	for f in _fila.filter(func(x): return x["em"] <= _agora):
		_fila.erase(f)
		play(f["nome"], f["db"], f["n"])

## n = 0 sorteia a variação; n >= 1 escolhe uma (escadas de notas, como PERFEITO e pontos).
func play(nome: String, db: float = 0.0, n: int = 0) -> void:
	var lista: Array = _streams.get(nome, [])
	if lista.is_empty() or _agora - float(_tocou_em.get(nome, -1.0)) < INTERVALO:
		return
	var g := SonsConfig.grupo(nome)
	var voz := _escolher_voz(nome, g[2], g[3])
	if voz < 0:
		return
	_tocou_em[nome] = _agora
	historico.append(nome)
	if historico.size() > 64:
		historico.pop_front()
	var qual := clampi(n - 1, 0, lista.size() - 1)
	if n == 0 and lista.size() > 1:
		qual = randi() % lista.size()
		if qual == _ultima.get(nome, -1):
			qual = (qual + 1) % lista.size()
	_ultima[nome] = qual
	_uso[voz] = {"nome": nome, "prioridade": g[3], "em": _agora}
	var p: AudioStreamPlayer = _players[voz]
	p.stream = lista[qual]
	p.volume_db = g[0] + db + volume_db
	p.pitch_scale = 1.0 + randf_range(-g[1], g[1])
	p.play()

## Voz livre; se o som já usa todas as dele, a mais antiga dele; senão a mais antiga de menor prioridade (-1 = nenhuma cede).
func _escolher_voz(nome: String, maximo: int, prioridade: int) -> int:
	var minhas: Array = []
	var livre := -1
	var cede := -1
	for i in range(VOZES):
		if not _players[i].playing:
			livre = i
			continue
		if _uso[i]["nome"] == nome:
			minhas.append(i)
		if _uso[i]["prioridade"] <= prioridade and (cede < 0 or _antes(_uso[i], _uso[cede])):
			cede = i
	if minhas.size() >= maximo:
		minhas.sort_custom(func(a, b): return _uso[a]["em"] < _uso[b]["em"])
		return minhas[0]
	return livre if livre >= 0 else cede

static func _antes(a: Dictionary, b: Dictionary) -> bool:
	return a["em"] < b["em"] if a["prioridade"] == b["prioridade"] else a["prioridade"] < b["prioridade"]

## Toca daqui a `segundos`. limpar_fila() cancela.
func depois(nome: String, segundos: float, db: float = 0.0, n: int = 0) -> void:
	_fila.append({"nome": nome, "em": _agora + segundos, "db": db, "n": n})

func limpar_fila() -> void:
	_fila.clear()

## Para os sons que começam com o prefixo (avisos de um golpe cancelado, gole interrompido).
func parar(prefixo: String) -> void:
	for i in range(VOZES):
		if _players[i].playing and String(_uso[i]["nome"]).begins_with(prefixo):
			_players[i].stop()
