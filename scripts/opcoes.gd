class_name Opcoes
extends RefCounted
## Opções do jogador (24/12/2026): som, tremor da tela, números de dano e vibração. Ficam num arquivo separado do save,
## então NOVO JOGO não apaga e um save antigo continua valendo.

const PATH := "user://opcoes.cfg"
## Mistura de base, medida em lutas gravadas: no alto-falante do celular os dois ficam na mesma altura,
## e só os golpes passam por cima. Sobra um pouco para aumentar qualquer um.
const PADRAO := {"musica": 0.8, "efeitos": 0.7}
const MUDO_DB := -80.0

var path := PATH  # os testes trocam, para não mexer nas opções de quem roda
var musica: float = PADRAO["musica"]  # 0 a 1
var efeitos: float = PADRAO["efeitos"]
var som := true  # false = tudo mudo, sem perder os dois volumes
var tremor := true
var numeros := true  # números de dano e cura que sobem na luta
var vibracao := true
var ondas_puladas := 0  # quanto a pessoa já aprendeu da onda baixa (DicaPulo) e da poção (DicaPocao); não aparece na tela
var pocoes_bebidas := 0
var dados := true  # enviar o registro anônimo das lutas (Telemetria, 25/12/2026)

## Posição do controle -> dB. A curva acompanha o ouvido: 80% = -3,9 dB, 50% = -12 dB, 0 = mudo.
static func db(v: float) -> float:
	return MUDO_DB if v <= 0.0 else maxf(MUDO_DB, 40.0 * log(v) / log(10.0))

func carregar() -> void:
	var c := ConfigFile.new()
	if c.load(path) != OK:
		return  # primeira vez, ou arquivo estragado: fica o padrão
	musica = _volume(c, "musica")
	efeitos = _volume(c, "efeitos")
	som = _liga(c, "som", "ligado")
	tremor = _liga(c, "tela", "tremor")
	numeros = _liga(c, "tela", "numeros")
	vibracao = _liga(c, "celular", "vibracao")
	dados = _liga(c, "dados", "enviar")
	ondas_puladas = _conta(c, "ondas_puladas")
	pocoes_bebidas = _conta(c, "pocoes_bebidas")

func salvar() -> void:
	var c := ConfigFile.new()
	c.set_value("som", "musica", musica)
	c.set_value("som", "efeitos", efeitos)
	c.set_value("som", "ligado", som)
	c.set_value("tela", "tremor", tremor)
	c.set_value("tela", "numeros", numeros)
	c.set_value("celular", "vibracao", vibracao)
	c.set_value("dados", "enviar", dados)
	c.set_value("dicas", "ondas_puladas", ondas_puladas)
	c.set_value("dicas", "pocoes_bebidas", pocoes_bebidas)
	if c.save(path) != OK:
		push_error("Não consegui salvar as opções em " + path)

func db_musica() -> float:
	return db(musica) if som else MUDO_DB

func db_efeitos() -> float:
	return db(efeitos) if som else MUDO_DB

static func _liga(c: ConfigFile, secao: String, nome: String) -> bool:
	var v: Variant = c.get_value(secao, nome, true)
	return v if v is bool else true

static func _conta(c: ConfigFile, nome: String) -> int:
	var v: Variant = c.get_value("dicas", nome, 0)
	return maxi(0, v) if v is int else 0

static func _volume(c: ConfigFile, nome: String) -> float:
	var v: Variant = c.get_value("som", nome, PADRAO[nome])
	return clampf(float(v), 0.0, 1.0) if v is float or v is int else float(PADRAO[nome])
