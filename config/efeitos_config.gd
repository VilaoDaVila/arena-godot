class_name EfeitosConfig
extends RefCounted
## Cores e materiais dos efeitos de ataque (só apresentação). Guia: o AVISO é igual para todos os inimigos
## (mesma pista = mesmo perigo); o material de cada um só aparece no GOLPE, nas partículas e no resíduo.

# ---- linguagem comum dos avisos ----
const PERIGO := Color("#c22a1c")        # preenchimento do aviso
const PERIGO_BORDA := Color("#ffc46b")  # borda real da área de dano (âmbar claro, sempre por cima)
const PERIGO_FORA := Color("#1a0a0c")   # contorno escuro por fora da borda
const PERIGO_CLARAO := Color("#fff1cf") # borda no último instante e núcleo do golpe
const PAREDE := Color("#a64ce6")        # onda que NÃO se pula (roxo, como já era)
const PAREDE_BORDA := Color("#e3b0ff")
const SEGURO := Color("#7cf5b0")        # brecha segura: sempre com postes, nunca só pela cor
const CLARAO_FINAL := 0.12              # s antes do golpe em que a borda acende

# ---- materiais: núcleo claro, corpo saturado, borda escura, e a partícula principal ----
const MATERIAIS := {
	"aco": {"nucleo": Color("#fff6dc"), "corpo": Color("#b9c7d6"), "borda": Color("#46566e"), "forma": "faisca"},
	"pedra": {"nucleo": Color("#e2d7c1"), "corpo": Color("#978b7b"), "borda": Color("#3a332e"), "forma": "lasca"},
	"brasa": {"nucleo": Color("#ffe9a0"), "corpo": Color("#ff8a1f"), "borda": Color("#a32a12"), "forma": "brasa"},
	"lava": {"nucleo": Color("#ffd98a"), "corpo": Color("#ff6a1a"), "borda": Color("#3d2f30"), "forma": "lasca"},
	"cinza": {"nucleo": Color("#ffb066"), "corpo": Color("#8d847e"), "borda": Color("#332e2e"), "forma": "fumaca"},
	"areia": {"nucleo": Color("#f6dda0"), "corpo": Color("#d19a4a"), "borda": Color("#6e4522"), "forma": "grao"},
	"sangue": {"nucleo": Color("#ff8a78"), "corpo": Color("#cc1c36"), "borda": Color("#4a0716"), "forma": "gota"},
	"osso": {"nucleo": Color("#fff3d6"), "corpo": Color("#d9c49a"), "borda": Color("#5e4a35"), "forma": "osso"},
	"musgo": {"nucleo": Color("#d6e87a"), "corpo": Color("#6f9a3a"), "borda": Color("#2a3d1f"), "forma": "folha"},
	"veneno": {"nucleo": Color("#ffd0ea"), "corpo": Color("#d63f8c"), "borda": Color("#4d1238"), "forma": "folha"},
	"espirito": {"nucleo": Color("#f0ffff"), "corpo": Color("#7fd4ee"), "borda": Color("#2c5a8c"), "forma": "losango"},
	"arcano": {"nucleo": Color("#ffe3f0"), "corpo": Color("#e0508a"), "borda": Color("#4a1638"), "forma": "losango"},
	"eclipse": {"nucleo": Color("#ffe08a"), "corpo": Color("#9a4fe0"), "borda": Color("#2a1046"), "forma": "losango"},
	"oco": {"nucleo": Color("#e8f6ff"), "corpo": Color("#8fa6bd"), "borda": Color("#2f3a4d"), "forma": "faisca"},
	"real": {"nucleo": Color("#fff0b8"), "corpo": Color("#e0402a"), "borda": Color("#5a1010"), "forma": "faisca"},
}

const POR_INIMIGO := {
	"s1_mob1": "aco", "s1_mob2": "musgo", "s1_mob3": "pedra", "s1_mob4": "sangue", "s1_mob5": "osso", "s1_boss": "aco",
	"s2_mob1": "aco", "s2_mob2": "brasa", "s2_mob3": "arcano", "s2_mob4": "areia", "s2_mob5": "lava", "s2_boss": "eclipse",
	"s3_mob1": "oco", "s3_mob2": "veneno", "s3_mob3": "espirito", "s3_mob4": "sangue", "s3_mob5": "cinza", "s3_boss": "real",
}

# ---- limites (celular) ----
const MAX_PARTICULAS := 150

static func material(id: String) -> String:
	return POR_INIMIGO.get(id, "aco")
