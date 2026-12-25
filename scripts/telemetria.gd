class_name Telemetria
extends Node
## Registro anônimo de cada luta terminada, para o balanceamento (25/12/2026, pedido do usuário).
## Só observa: não muda regra nenhuma. O que não foi enviado fica numa fila no aparelho e vai na próxima vez.
## "jogador" é um código sorteado no aparelho, só para não confundir 1 pessoa jogando 100 lutas com 100 pessoas.
## Desligar em OPÇÕES apaga a fila e o código.

const PATH := "user://telemetria.json"

var ativa := false  # só o jogo aberto de verdade liga; testes, capturas e o editor da Godot não enviam
var ligada := true  # opção do jogador
var path := PATH  # os testes trocam
var url := TelemetriaConfig.URL
var chave := TelemetriaConfig.CHAVE
var luta := {}  # contadores da luta em andamento; vão junto no save para sobreviver a sair e voltar
var fila: Array = []
var jogador := ""
var _http: HTTPRequest
var _enviando := ""  # id do registro no ar

func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = TelemetriaConfig.ESPERA
	_http.request_completed.connect(_resposta)
	add_child(_http)

func valendo() -> bool:
	return ativa and ligada and url != "" and chave != ""

func iniciar() -> void:
	ativa = true
	_carregar()
	enviar()

func ligar(on: bool) -> void:
	if ligada == on:
		return
	ligada = on
	if not on:
		_http.cancel_request()
		_enviando = ""
		fila = []
		jogador = ""
		luta = {}
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

# ---------- durante a luta ----------
## salva: contadores de uma luta que continua (vazio = luta nova).
func nova(b: Battle, salva: Variant = {}) -> void:
	luta = {"duracao": 0.0, "vida_inicial": b.player["hp"], "atordoamentos": 0, "dano_causado": 0.0, "ultimo": "",
		"golpes": {}, "completa": true}
	if salva is Dictionary and not salva.is_empty():
		for k in ["duracao", "vida_inicial", "atordoamentos", "dano_causado"]:
			if salva.get(k) is float or salva.get(k) is int:
				luta[k] = salva[k]
		if salva.get("golpes") is Dictionary:
			luta["golpes"] = salva["golpes"].duplicate(true)
		luta["ultimo"] = str(salva.get("ultimo", ""))
		luta["completa"] = salva.get("completa") == true

## A luta continuou de um save sem contadores: o começo dela se perdeu.
func marcar_incompleta() -> void:
	luta["completa"] = false

func passou(dt: float) -> void:
	if not luta.is_empty():
		luta["duracao"] += dt

func evento(e: Dictionary) -> void:
	if luta.is_empty():
		return
	if e["type"] == "stun":
		luta["atordoamentos"] += 1
	elif e["type"] == "enemyHit":
		luta["dano_causado"] += float(e["damage"])
	elif e["type"] == "playerHit":
		# "padrão:tipo", como em GameConfig.MOB_DAMAGE. Ex.: "13:sweep"
		var k := "%d:%s" % [int(e.get("combo", -1)), e["kind"]]
		var g: Dictionary = luta["golpes"].get(k, {"vezes": 0, "dano": 0.0})
		g["vezes"] += 1
		g["dano"] += float(e["damage"])
		luta["golpes"][k] = g
		luta["ultimo"] = k

# ---------- fim da luta ----------
## Chame ANTES de campaign.win()/lose(), que mudam o nível, os pontos e o inimigo atual.
## Luta ainda em andamento = desistência (NOVO JOGO com luta salva). Quem fecha o jogo e não volta não aparece.
func terminou(b: Battle, c: Campaign, nota: String) -> void:
	if not valendo() or luta.is_empty():
		return
	_guardar(TelemetriaConfig.LUTAS, registro(b, c, nota))
	luta = {}

## Escolha de carta: o que foi oferecido e o que saiu (escolhida vazia = ficou com as suas). before: cartas de antes.
func escolheu(c: Campaign, offer: Array, id: String, out_id: String, before: Array) -> void:
	if not valendo():
		return
	_guardar(TelemetriaConfig.ESCOLHAS, {"volta": c.cycle, "batalha": c.index, "nivel_personagem": c.progression.level,
		"oferecidas": offer, "escolhida": id if id != "" else null, "trocada": out_id if out_id != "" else null, "cartas": before})

func _guardar(tabela: String, dados: Dictionary) -> void:
	if jogador == "":
		jogador = _codigo()
	dados.merge({"id": _codigo(), "jogador": jogador, "plataforma": _plataforma(),
		"versao": str(ProjectSettings.get_setting("application/config/version", "?"))})
	fila.append({"tabela": tabela, "dados": dados})
	while fila.size() > TelemetriaConfig.FILA_MAX:
		fila.pop_front()
	_gravar()
	enviar()

func registro(b: Battle, c: Campaign, nota: String) -> Dictionary:
	var p := c.progression
	var golpes := {}
	for k in luta["golpes"]:
		golpes[k] = {"vezes": int(luta["golpes"][k]["vezes"]), "dano": roundi(luta["golpes"][k]["dano"])}
	return {
		"inimigo": c.order[c.index], "nivel": c.stage(), "estagio": c.battle_in_stage(), "volta": c.cycle,
		"resultado": {"win": "vitoria", "dead": "derrota"}.get(b.state, "desistencia"), "nota": nota if nota != "" else null,
		"duracao": snappedf(luta["duracao"], 0.1), "completa": luta["completa"],
		"vida_inicial": roundi(luta["vida_inicial"]), "vida_final": roundi(b.player["hp"]), "vida_max": roundi(b.player["max_hp"]),
		"inimigo_vida_final": roundi(b.enemy["hp"]), "inimigo_vida_max": roundi(b.enemy["max_hp"]),
		"golpes_levados": int(b.player["hits_taken"]), "dano_por_golpe": golpes,
		"golpe_fatal": luta["ultimo"] if b.state == "dead" and luta["ultimo"] != "" else null,
		"dano_causado": roundi(luta["dano_causado"]),
		"pocoes": int(b.player["potions_used"]), "perfeitos": int(b.player["perfects"]),
		"atordoamentos": int(luta["atordoamentos"]), "reviveu": b.revived,
		"nivel_personagem": p.level, "atributos": p.points.duplicate(), "cartas": p.cards.duplicate(),
	}

# ---------- envio ----------
func enviar() -> void:
	if not valendo() or _enviando != "" or fila.is_empty():
		return
	var r: Dictionary = fila[0]
	var err := _http.request("%s/rest/v1/%s" % [url, r["tabela"]],
		["Content-Type: application/json", "Prefer: return=minimal", "apikey: " + chave],
		HTTPClient.METHOD_POST, JSON.stringify(r["dados"]))
	if err == OK:
		_enviando = str(r["dados"]["id"])

func _resposta(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	var id := _enviando
	_enviando = ""
	# 409 = já estava lá (a resposta anterior se perdeu). 400 e 422 = registro que nunca vai entrar: descarta.
	# O resto (sem internet, servidor fora) fica na fila até o fim da próxima luta ou a próxima abertura.
	if result != HTTPRequest.RESULT_SUCCESS or not ((code >= 200 and code < 300) or code in [400, 409, 422]):
		return
	fila = fila.filter(func(r): return str(r["dados"]["id"]) != id)
	_gravar()
	enviar()

# ---------- arquivo ----------
func _gravar() -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"jogador": jogador, "fila": fila}))

func _carregar() -> void:
	if not ligada or not FileAccess.file_exists(path):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (d is Dictionary):
		return
	jogador = str(d.get("jogador", ""))
	var lista: Variant = d.get("fila")
	if lista is Array:
		fila = lista.filter(func(r): return r is Dictionary and r.get("tabela") is String and r.get("dados") is Dictionary and r["dados"].has("id"))

static func _plataforma() -> String:
	if not OS.has_feature("web"):
		return OS.get_name().to_lower()  # "android" = APK
	return "web_celular" if OS.has_feature("web_android") or OS.has_feature("web_ios") else "web_pc"

## UUID v4 sorteado: não vem de nada do aparelho.
static func _codigo() -> String:
	var b := Crypto.new().generate_random_bytes(16)
	b[6] = (b[6] & 0x0f) | 0x40
	b[8] = (b[8] & 0x3f) | 0x80
	var h := b.hex_encode()
	return "%s-%s-%s-%s-%s" % [h.substr(0, 8), h.substr(8, 4), h.substr(12, 4), h.substr(16, 4), h.substr(20)]
