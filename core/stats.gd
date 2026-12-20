class_name Stats
extends RefCounted
## Atributos derivados. Função pura.

## points: {"vit", "vig", "str", "dex", "cri"}; retorna {"hp","stamina","damage","aps","crit","crit_mult"}
## (aps = ataques por segundo; crit = chance de crítico em %; crit_mult = multiplicador do dano no crítico)
## card_mods: Cartas.combine_mods(...) (vazio = sem cartas).
static func compute(points: Dictionary, weapon_bonuses: int = 0, card_mods: Dictionary = {}) -> Dictionary:
	var m := Cartas.neutral_mods()
	m.merge(card_mods, true)
	var vit: float = float(points.get("vit", 0))  # aceita fração (jogador "normal" do NG+)
	var vig: float = float(points.get("vig", 0))
	var str_pts: float = float(points.get("str", 0))
	var dex: float = float(points.get("dex", 0))
	var cri: float = float(points.get("cri", 0))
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
	# 14/12/2026: o teto (2,0) vale para tudo, cartas incluídas
	var aps: float = minf(GameConfig.APS_MAX, GameConfig.APS_BASE * (1.0 + GameConfig.DEX_APS_PERCENT / 100.0 * dex) * m["aps_mult"])
	var crit: float = minf(GameConfig.CRIT_MAX_PERCENT + m["crit_cap_add"], GameConfig.CRIT_BASE_PERCENT + GameConfig.CRI_CRIT_PERCENT * cri + m["crit_add"])
	var crit_mult: float = GameConfig.CRIT_DAMAGE_MULT + m["crit_damage_add"]
	return {"hp": hp, "stamina": stamina, "damage": damage, "aps": aps, "crit": crit, "crit_mult": crit_mult}
