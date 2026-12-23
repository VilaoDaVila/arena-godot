class_name SonsConfig
extends RefCounted
## Efeitos sonoros: volume, variação e prioridade de cada som, e qual material cada inimigo usa (só apresentação).
## Arquivos: assets/sfx/<nome>_<n>.wav (n = variações, a partir de 1). Gerados por entregas/sons-novos/fonte/.
## Guia: o AVISO é igual para todos os inimigos (diz o que fazer); o GOLPE tem o material de cada um.

## Quando faltam vozes, a de menor prioridade cede o lugar.
enum { ENFEITE, COMUM, GOLPE, VITAL }

## começo do nome: [volume em dB, variação de tom (0.04 = ±4%), vozes ao mesmo tempo, prioridade]. Vale o começo mais longo.
## Sons com nota não variam de tom, para não desafinar com a música.
const GRUPOS := {
	"tiro": [0.0, 0.04, 2, COMUM], "acerto": [0.0, 0.04, 3, COMUM], "acerto_forte": [-2.0, 0.03, 1, COMUM],
	"critico": [0.0, 0.01, 2, GOLPE], "rolar": [0.0, 0.04, 1, ENFEITE], "pulo": [0.0, 0.04, 1, ENFEITE], "pouso": [0.0, 0.04, 1, ENFEITE],
	"beber": [0.0, 0.02, 1, COMUM], "pocao": [0.0, 0.0, 1, GOLPE], "dano": [0.0, 0.03, 1, VITAL], "coracao": [0.0, 0.0, 1, VITAL],
	"perfeito": [0.0, 0.0, 2, VITAL], "escudo": [0.0, 0.03, 1, VITAL],
	"aviso": [0.0, 0.0, 2, VITAL], "golpe": [-5.0, 0.04, 2, GOLPE], "peso": [-5.0, 0.02, 1, GOLPE],
	"furia": [0.0, 0.0, 1, VITAL], "cura_inimigo": [0.0, 0.0, 1, COMUM], "atordoado": [0.0, 0.0, 1, VITAL], "inimigo_morre": [0.0, 0.03, 1, GOLPE],
	"": [0.0, 0.0, 1, VITAL],  # momentos: vitória, morte, notas, cartas...
	"ui": [0.0, 0.02, 2, ENFEITE], "ponto": [0.0, 0.0, 2, ENFEITE], "contagem": [0.0, 0.0, 1, COMUM], "pausa": [0.0, 0.0, 1, COMUM], "despausa": [0.0, 0.0, 1, COMUM],
}

## Todos os sons do jogo. O teste sons_tests.gd confere que cada um tem arquivo e que não sobra arquivo.
const SONS := ["tiro", "rolar", "pulo", "pouso", "beber", "pocao", "dano", "coracao",
	"aviso_feixe_cabeca", "aviso_feixe_final", "aviso_giro_cabeca", "aviso_giro_final", "aviso_onda_cabeca", "aviso_onda_final",
	"aviso_parede_cabeca", "aviso_parede_final", "aviso_pedra_cabeca", "aviso_pedra_final",
	"acerto_aco", "acerto_pedra", "acerto_osso", "acerto_carne", "acerto_planta", "acerto_espirito", "acerto_brasa", "acerto_areia",
	"acerto_forte", "critico", "perfeito", "escudo", "atordoado", "inimigo_morre",
	"golpe_aco_feixe", "golpe_aco_giro", "golpe_aco_onda", "golpe_aco_parede", "golpe_aco_pedra",
	"golpe_pedra_onda", "golpe_pedra_parede", "golpe_pedra_pedra", "golpe_osso_feixe", "golpe_osso_onda", "golpe_areia_giro", "golpe_areia_onda",
	"golpe_brasa_pedra", "golpe_sangue_feixe", "golpe_sangue_giro", "golpe_sangue_onda", "golpe_planta_feixe", "golpe_planta_onda", "golpe_planta_pedra",
	"golpe_espirito_feixe", "golpe_espirito_giro", "golpe_espirito_parede", "golpe_espirito_pedra",
	"peso_chefe1", "peso_chefe2", "peso_chefe3", "furia_mob", "furia_chefe1", "furia_chefe2", "furia_chefe3", "cura_inimigo",
	"vitoria_mob", "vitoria_chefe", "morte", "brasa_reacende", "nota_c", "nota_b", "nota_a", "nota_s", "fogueira", "nivel", "ponto",
	"carta_abre", "carta_comum", "carta_rara", "carta_especial", "carta_pacto", "carta_melhoria",
	"ui_toque", "ui_voltar", "ui_lutar", "pausa", "despausa", "contagem"]

## Tipo do ataque (Battle) -> forma no nome do som.
const FORMA := {"beam": "feixe", "sweep": "giro", "ring": "onda", "gapring": "parede", "orb": "pedra"}

## Material dos golpes, a partir do material visual (EfeitosConfig.POR_INIMIGO).
const GOLPE_POR_MATERIAL := {
	"aco": "aco", "oco": "aco", "real": "aco", "pedra": "pedra", "lava": "pedra", "cinza": "pedra", "osso": "osso", "areia": "areia",
	"brasa": "brasa", "sangue": "sangue", "musgo": "planta", "veneno": "planta", "espirito": "espirito", "arcano": "espirito", "eclipse": "espirito",
}

## Do que o corpo é feito: som da flecha acertando.
const CORPO := {
	"s1_mob1": "aco", "s1_mob2": "planta", "s1_mob3": "pedra", "s1_mob4": "carne", "s1_mob5": "osso", "s1_boss": "aco",
	"s2_mob1": "aco", "s2_mob2": "brasa", "s2_mob3": "carne", "s2_mob4": "areia", "s2_mob5": "pedra", "s2_boss": "espirito",
	"s3_mob1": "aco", "s3_mob2": "planta", "s3_mob3": "espirito", "s3_mob4": "carne", "s3_mob5": "pedra", "s3_boss": "aco",
}

const AVISO_FINAL := 0.4  # s antes do golpe em que entra a segunda metade do aviso
const VIDA_BAIXA := 0.25  # o coração toca ao cair abaixo disto...
const VIDA_REARMA := 0.4  # ...e só volta a tocar depois de passar disto
const PERFEITO_DEGRAUS := 4  # PERFEITOS seguidos sobem de nota; levar dano volta ao primeiro

static func grupo(nome: String) -> Array:
	var melhor := ""
	for g in GRUPOS:
		if nome.begins_with(g) and g.length() > melhor.length():
			melhor = g
	return GRUPOS[melhor]

static func corpo(id: String) -> String:
	return "acerto_" + CORPO.get(id, "aco")

static func golpe(id: String, kind: String) -> String:
	return "golpe_%s_%s" % [GOLPE_POR_MATERIAL[EfeitosConfig.material(id)], FORMA[kind]]
