class_name Musica
extends Node
## Trilha do jogo (só apresentação). Uma faixa por vez, com passagem suave entre elas.
## A luta comum começa na "luta" e vira "luta_desespero" quando a vida cai abaixo de 50% (pedido do usuário, 23/12/2026).
## Cada chefe tem a sua faixa. Os .ogg são gerados por entregas/musica/fonte/musica.py.

const VOLUME_DB := -1.0  # com o volume da música em 100%; no padrão das opções (80%) dá uns -5 dB
const DUCK_DB := -9.0  # pausa, contagem e telas de resultado
const SILENCE_DB := -60.0
const LOW_HP := 0.5  # abaixo disto entra a música de desespero
const CALM_HP := 0.6  # só volta à calma a partir daqui, para não ficar trocando na beira dos 50%
const NAMES := ["menu", "luta", "luta_desespero", "chefe1", "chefe2", "chefe3"]
## A faixa de desespero abre com um compasso de virada (2,14 s) que não entra no loop.
const LOOP_OFFSET := {"luta_desespero": 6.428571}
const FADE_OUT := 1.2  # s
const FADE_IN := {"menu": 1.5, "luta": 1.5, "luta_desespero": 0.05, "chefe1": 0.05, "chefe2": 0.05, "chefe3": 0.05}

var current := ""
var ducked := false
var _players := {}
var _level := {}  # volume de cada faixa, de 0 a 1
var volume_db := Opcoes.db(Opcoes.PADRAO["musica"])  # escolha do jogador (Opcoes)
var _duck := 0.0
var _dip := 0.0  # dB a menos por um instante, para um efeito importante aparecer
var _dip_hold := 0.0

func _ready() -> void:
	for n in NAMES:
		var path := "res://assets/musica/%s.ogg" % n
		if not ResourceLoader.exists(path):
			continue
		var s: AudioStreamOggVorbis = load(path)
		s.loop = true
		s.loop_offset = LOOP_OFFSET.get(n, 0.0)
		var p := AudioStreamPlayer.new()
		p.stream = s
		p.volume_db = SILENCE_DB
		add_child(p)
		_players[n] = p
		_level[n] = 0.0

## Faixa certa para uma luta. `now_playing` é a faixa atual (para a folga entre 50% e 60%).
static func track_for(is_boss: bool, stage: int, hp: float, max_hp: float, now_playing: String) -> String:
	if is_boss:
		return "chefe%d" % stage
	var limit := CALM_HP if now_playing == "luta_desespero" else LOW_HP
	return "luta_desespero" if hp < max_hp * limit else "luta"

## Pede uma faixa ("" = silêncio). Pedir a que já toca não faz nada.
func cue(n: String) -> void:
	if n == current:
		return
	current = n
	if _players.has(n):
		_level[n] = 0.0
		_players[n].play()

## Abaixa a música `db` por `segundos` e volta suave.
func mergulho(db: float, segundos: float) -> void:
	_dip = maxf(_dip, db)
	_dip_hold = maxf(_dip_hold, segundos)

## App em segundo plano ou aba escondida: a música para e depois continua do mesmo ponto.
func set_away(on: bool) -> void:
	for p in _players.values():
		p.stream_paused = on

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		set_away(true)
	elif what in [NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN]:
		set_away(false)

func _process(delta: float) -> void:
	_duck = move_toward(_duck, 1.0 if ducked else 0.0, delta / 0.4)
	_dip_hold -= delta
	if _dip_hold <= 0.0:
		_dip = move_toward(_dip, 0.0, delta * 20.0)
	for n in _players:
		var on: bool = n == current
		_level[n] = move_toward(_level[n], 1.0 if on else 0.0, delta / float(FADE_IN[n] if on else FADE_OUT))
		var p: AudioStreamPlayer = _players[n]
		if not on and _level[n] <= 0.0:
			if p.playing:
				p.stop()
			continue
		p.volume_db = Opcoes.MUDO_DB if volume_db <= Opcoes.MUDO_DB else maxf(SILENCE_DB, linear_to_db(maxf(_level[n], 0.0001)) + VOLUME_DB + volume_db + _duck * DUCK_DB - _dip)
