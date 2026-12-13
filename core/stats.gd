class_name Stats
extends RefCounted
## Atributos derivados. Função pura.

## points: {"vit": int, "vig": int, "str": int, "dex": int}; retorna {"hp","stamina","damage","aps"} (aps = ataques por segundo)
## card_mods: Cartas.combine_mods(...) (vazio = sem cartas).
static func compute(points: Dictionary, weapon_bonuses: int = 0, card_mods: Dictionary = {}) -> Dictionary:
	var m := Cartas.neutral_mods()
	m.merge(card_mods, true)
	var vit: int = points.get("vit", 0)
	var vig: int = points.get("vig", 0)
	var str_pts: int = points.get("str", 0)
	var dex: int = points.get("dex", 0)
	var hp: float = (GameConfig.BASE_HP + GameConfig.VIT_HP * vit + m["hp_flat"]) * m["hp_mult"]
	var stamina := GameConfig.BASE_STAMINA + GameConfig.VIG_STAMINA * vig
	var str_factor := 1.0 + (GameConfig.STR_DAMAGE_PERCENT / 100.0) * str_pts
	var weapon_pct := GameConfig.WEAPON_BONUS_PERCENT / 100.0
	var damage: float
	if GameConfig.WEAPON_STACKING == "multiplicative":
		damage = GameConfig.BASE_DAMAGE * str_factor * pow(1.0 + weapon_pct, weapon_bonuses)
	else:
		damage = GameConfig.BASE_DAMAGE * (str_factor + weapon_pct * weapon_bonuses)
	damage *= m["damage_mult"]
	# o teto vale para a Destreza; o Arco Pesado (aps_mult < 1) reduz depois do teto
	var aps: float = minf(GameConfig.APS_MAX, GameConfig.APS_BASE * (1.0 + GameConfig.DEX_APS_PERCENT / 100.0 * dex)) * m["aps_mult"]
	return {"hp": hp, "stamina": stamina, "damage": damage, "aps": aps}
