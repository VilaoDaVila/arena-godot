class_name DicaPulo
extends RefCounted
## "PULE" com a seta subindo na onda baixa (25/12/2026, pedido do usuário). Só ensina: nenhuma regra muda.
## Aparece até a pessoa pular PARA_APRENDER ondas. Se ela levar VOLTA_COM ondas na mesma luta, volta a aparecer.
##
## O momento importa: o pulo dura 0,55 s, e só passa pela onda quem pula entre a saída dela e 0,38 s depois
## (tests/dica_tests.gd confere). Por isso o PULE aparece ANTES s antes da saída, contando a reação, e não no começo do aviso.

const PARA_APRENDER := 3
const VOLTA_COM := 2
const ANTES := 0.15  # s antes de a onda sair
const DEPOIS := 0.40  # s depois de ela sair: a partir daqui o pulo já não salva
const PASSOU := 0.5  # s depois de sair, a onda já cruzou o arqueiro

var puladas := 0  # ondas puladas até hoje; gravado nas opções
var _levou := 0  # ondas levadas nesta luta

func ativa() -> bool:
	return puladas < PARA_APRENDER

func nova_luta() -> void:
	_levou = 0

## Chame a cada evento da luta. Devolve true se mudou algo para gravar.
func evento(e: Dictionary) -> bool:
	if e["type"] != "playerHit" or e["kind"] != "ring":
		return false
	_levou += 1
	if _levou < VOLTA_COM or puladas == 0:
		return false
	puladas = 0
	return true

## Chame a cada quadro da luta: conta as ondas que passaram por baixo do pulo. Devolve true se mudou algo para gravar.
func quadro(b: Battle) -> bool:
	if not ativa():
		return false
	var mudou := false
	for h in b.hazards:
		if h["kind"] == "ring" and not h["done"] and not h.has("contada") and h["age"] >= h["telegraph"] + PASSOU:
			h["contada"] = true
			if b.player["jump_t"] > 0.0:
				puladas += 1
				mudou = true
	return mudou

## Segundos desde que o PULE entrou na tela, ou -1 se não é hora dele.
func idade(b: Battle) -> float:
	if not ativa() or b.state != "play" or b.player["jump_t"] > 0.0:  # já pulou: some
		return -1.0
	var t := -1.0
	for h in b.hazards:
		if h["kind"] != "ring" or h["done"]:
			continue
		var d: float = h["age"] - (h["telegraph"] - ANTES)
		if d >= 0.0 and d <= ANTES + DEPOIS:
			t = maxf(t, d)
	return t
