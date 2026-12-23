class_name SomLuta
extends RefCounted
## Transforma a luta em som (só lê o estado da Battle, nunca muda). main.gd chama:
## nova() ao trocar de luta, evento() a cada evento e quadro() depois de cada atualização.

var sfx: Sfx
var musica: Musica
var _b: Battle
var _golpes: Array = []  # [{"h": ataque, "final": tocou o fim do aviso, "bateu": tocou o golpe}]
var _antes := {}
var _perfeitos := 0
var _coracao := true  # pode tocar

func _init(sons: Sfx, trilha: Musica) -> void:
	sfx = sons
	musica = trilha

func nova(b: Battle) -> void:
	_b = b
	_golpes = []
	_perfeitos = 0
	_coracao = b.player["hp"] >= b.player["max_hp"] * SonsConfig.VIDA_BAIXA
	_antes = _corpo()
	sfx.limpar_fila()

func _corpo() -> Dictionary:
	var p := _b.player
	return {"rolando": p["rolling"], "roll_t": p["roll_t"], "pulando": p["jump_t"] > 0.0, "bebendo": p["drink_t"] > 0.0}

func _chefe() -> int:
	return int(String(_b.enemy_def["id"]).substr(1, 1)) if _b.enemy_def.get("kind", "") == "boss" else 0

func quadro() -> void:
	var agora := _corpo()
	if agora["rolando"] and (not _antes["rolando"] or agora["roll_t"] < _antes["roll_t"]):
		sfx.play("rolar")
	if agora["pulando"] and not _antes["pulando"]:
		sfx.play("pulo")
	elif _antes["pulando"] and not agora["pulando"] and _b.state == "play":
		sfx.play("pouso")
	if agora["bebendo"] and not _antes["bebendo"]:
		sfx.play("beber")
	_antes = agora
	var vida: float = _b.player["hp"] / _b.player["max_hp"]
	if _coracao and vida > 0.0 and vida < SonsConfig.VIDA_BAIXA:
		_coracao = false
		sfx.depois("coracao", 0.35)
	elif vida >= SonsConfig.VIDA_REARMA:
		_coracao = true
	_quadro_golpes()

func _quadro_golpes() -> void:
	_golpes = _golpes.filter(func(g): return _b.hazards.any(func(h): return is_same(h, g["h"])))
	for h in _b.hazards:
		var falta: float = h["telegraph"] - h["age"]
		var g := {}
		for x in _golpes:
			if is_same(x["h"], h):
				g = x
		if g.is_empty():
			g = {"h": h, "final": falta < SonsConfig.AVISO_FINAL - 0.1, "bateu": falta < -0.1}  # luta retomada no meio de um golpe
			_golpes.append(g)
		if not g["final"] and falta <= SonsConfig.AVISO_FINAL:
			g["final"] = true
			sfx.play("aviso_%s_final" % SonsConfig.FORMA[h["kind"]])
		if not g["bateu"] and falta <= 0.0:
			g["bateu"] = true
			sfx.play(SonsConfig.golpe(_b.enemy_def["id"], h["kind"]))
			if _chefe() > 0 and h["kind"] != "orb":
				sfx.play("peso_chefe%d" % _chefe())

func evento(e: Dictionary) -> void:
	match e["type"]:
		"shot":
			sfx.play("tiro", -4.0 if e.get("extra", false) else 0.0)
		"telegraph":
			sfx.play("aviso_%s_cabeca" % SonsConfig.FORMA[e["kind"]])
		"enemyHit":
			sfx.play(SonsConfig.corpo(_b.enemy_def["id"]))
			if e.get("crit", false):
				sfx.play("critico")
				musica.mergulho(3.0, 0.15)
			elif e["weak"]:
				sfx.play("acerto_forte")
		"playerHit":
			_perfeitos = 0
			sfx.parar("beber")
			sfx.play("dano")
			musica.mergulho(4.0, 0.2)
		"heal":
			if not e.get("lifesteal", false):
				sfx.play("pocao")
		"shieldBlock":
			sfx.play("escudo")
		"revive":
			_coracao = false  # o som da Brasa já tem batimento
			sfx.play("brasa_reacende")
			musica.mergulho(8.0, 1.4)
		"enemyHeal":
			sfx.play("cura_inimigo")
		"perfect":
			_perfeitos = mini(_perfeitos + 1, SonsConfig.PERFEITO_DEGRAUS)
			sfx.play("perfeito", 0.0, _perfeitos)
			musica.mergulho(5.0, 0.25)
		"stun":
			sfx.parar("aviso")
			sfx.play("atordoado")
			musica.mergulho(5.0, 0.4)
		"fury":
			sfx.play("furia_chefe%d" % _chefe() if _chefe() > 0 else "furia_mob")
			musica.mergulho(5.0, 0.8)

## Fim da luta. Mob: cai, quinta curta, selo da nota. Chefe: silêncio, gongo e virada para maior; a nota S soma no auge.
func fim(ganhou: bool, nota: String, fogueira: bool) -> void:
	sfx.limpar_fila()
	sfx.parar("aviso")
	if not ganhou:
		sfx.parar("coracao")
		sfx.play("morte")
		return
	if _chefe() == 0:
		sfx.play("inimigo_morre")
		sfx.depois("vitoria_mob", 0.2)
		sfx.depois("nota_" + nota.to_lower(), 0.6)
		return
	sfx.play("vitoria_chefe")
	if nota == "S":
		sfx.depois("nota_s", 1.78, -3.0)
	if fogueira:
		sfx.depois("fogueira", 3.6)
