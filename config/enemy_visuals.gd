class_name EnemyVisuals
extends RefCounted
## Visual PROVISÓRIO dos inimigos (só apresentação, separado do combate).
## Chefes: folha de sprites do protótipo (cor e tamanho por estágio).
## Mobs: formas desenhadas por código (scripts/mob_shapes.gd), uma por posição no estágio,
## só para diferenciar até você desenhar a arte. Para trocar um mob por sprite, troque
## "shape" para "sheet" (e aponte a folha em battle_view.gd).

const BY_ID := {
	"s1_mob1": {"shape": "sentinela", "tint": Color("#6f7f8c"), "scale": 1.0},
	"s1_mob2": {"shape": "musgo", "tint": Color("#4f7a3e"), "scale": 1.0},
	"s1_mob3": {"shape": "anel", "tint": Color("#8a7bb0"), "scale": 1.0},
	"s1_mob4": {"shape": "morcego", "tint": Color("#7a2230"), "scale": 1.0},
	"s1_mob5": {"shape": "totem", "tint": Color("#c9bc98"), "scale": 1.0},
	"s1_boss": {"shape": "guardiao", "tint": Color("#34303a"), "scale": 1.0},  # "sheet" volta ao sprite do protótipo
	"s2_mob1": {"shape": "laminas", "tint": Color("#9fb4c8"), "scale": 1.0},
	"s2_mob2": {"shape": "enxame", "tint": Color("#e0782f"), "scale": 1.0},
	"s2_mob3": {"shape": "olho", "tint": Color("#6b3a52"), "scale": 1.0},
	"s2_mob4": {"shape": "serpente", "tint": Color("#b39552"), "scale": 1.0},
	"s2_mob5": {"shape": "gargula", "tint": Color("#7c7f86"), "scale": 1.0},
	"s2_boss": {"shape": "arauto", "tint": Color("#3d2f5c"), "scale": 1.0},
	"s3_mob1": {"shape": "cavaleiro", "tint": Color("#5e6470"), "scale": 1.0},
	"s3_mob2": {"shape": "flor", "tint": Color("#b0306a"), "scale": 1.0},
	"s3_mob3": {"shape": "espectro", "tint": Color("#9ad6e0"), "scale": 1.0},
	"s3_mob4": {"shape": "sanguessuga", "tint": Color("#4a1a24"), "scale": 1.0},
	"s3_mob5": {"shape": "colosso", "tint": Color("#3b3433"), "scale": 1.0},
	"s3_boss": {"shape": "rei", "tint": Color("#5a1e1e"), "scale": 1.0},
}

## Arqueiro: "arqueiro" = desenho por código (scripts/player_shape.gd); "sheet" = assets/sprites/player.png.
const PLAYER_SHAPE := "arqueiro"

## Nomes exibidos (só apresentação).
const NAMES := {
	"s1_mob1": "Sentinela Cinzenta", "s1_mob2": "Musgo Errante", "s1_mob3": "Anel de Pedra",
	"s1_mob4": "Asa Sanguínea", "s1_mob5": "Totem de Ossos", "s1_boss": "O Guardião Sem Nome",
	"s2_mob1": "Lâmina Gêmea", "s2_mob2": "Enxame de Brasas", "s2_mob3": "Olho Vigia",
	"s2_mob4": "Serpente de Areia", "s2_mob5": "Gárgula Rachada", "s2_boss": "O Arauto do Eclipse",
	"s3_mob1": "Cavaleiro Oco", "s3_mob2": "Flor Carnívora", "s3_mob3": "Espectro Errante",
	"s3_mob4": "Sanguessuga Rainha", "s3_mob5": "Colosso de Cinzas", "s3_boss": "O Último Rei da Arena",
}

static func name_for(id: String) -> String:
	return NAMES.get(id, id)

## Visual de um inimigo pelo id (ex.: "s2_boss").
static func for_enemy(id: String) -> Dictionary:
	return BY_ID.get(id, {"shape": "sheet", "tint": Color(1, 1, 1), "scale": 1.0})
