class_name Sfx
extends Node
## Efeitos sonoros (provisórios, gerados por síntese). Toca por nome: Sfx.play("hit").
## Troque os .wav em assets/sfx mantendo os nomes.

const NAMES := ["shoot", "hit", "hit_big", "hurt", "perfect", "heal", "enemy_heal", "telegraph", "win", "death", "fury"]
const VOLUME_DB := {"telegraph": -12.0, "shoot": -6.0}
const POOL := 8

var _streams := {}
var _players: Array = []
var _next := 0

func _ready() -> void:
	for n in NAMES:
		var path := "res://assets/sfx/%s.wav" % n
		if ResourceLoader.exists(path):
			_streams[n] = load(path)
	for i in range(POOL):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)

func play(n: String) -> void:
	if not _streams.has(n):
		return
	var p: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % POOL
	p.stream = _streams[n]
	p.volume_db = VOLUME_DB.get(n, 0.0)
	p.pitch_scale = randf_range(0.95, 1.05)
	p.play()
