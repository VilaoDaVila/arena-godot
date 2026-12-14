class_name Cartas
extends RefCounted
## Cartas: soma dos efeitos e sorteio por maestria. Porta de core/cards.js (mesma ordem de sorteio).

static func neutral_mods() -> Dictionary:
	return {
		"damage_mult": 1.0, "aps_mult": 1.0, "hp_mult": 1.0, "hp_flat": 0.0, "shoot_cost_add": 0.0, "stamina_regen_mult": 1.0,
		"potion_heal_add": 0.0, "potions_add": 0.0, "recover_mult_add": 0.0, "low_hp_bonus": 0.0, "double_shot": 0.0,
		"counter_bonus": 0.0, "shield": 0.0, "perfect_window_mult": 1.0, "perfect_refund_add": 0.0, "lifesteal_flat": 0.0,
		"revive": 0.0, "perfect_shot": 0.0, "damage_taken_mult": 1.0, "xp_mult": 1.0, "enemy_hp_mult": 1.0,
		"crit_add": 0.0, "crit_cap_add": 0.0, "crit_damage_add": 0.0, "potion_recharge_add": 0.0,
	}

## Soma os efeitos de uma lista de ids (com repetição). "_mult" multiplica; o resto soma.
static func combine_mods(card_ids: Array) -> Dictionary:
	var m := neutral_mods()
	for id in card_ids:
		var c := CartasConfig.by_id(id)
		if c.is_empty():
			push_error("Carta desconhecida: " + str(id))
			continue
		var cm: Dictionary = c.get("mods", {})
		for k in cm:
			if not m.has(k):
				push_error("Modificador desconhecido: " + str(k))
				continue
			if str(k).ends_with("_mult"):
				m[k] = m[k] * cm[k]
			else:
				m[k] = m[k] + cm[k]
	return m

## Maestria média (0 = C ... 3 = S). Sem notas = 0.
static func mastery(grades: Array) -> float:
	if grades.is_empty():
		return 0.0
	var s := 0.0
	for g in grades:
		s += CartasConfig.GRADE_VALUE[g]
	return s / grades.size()

static func rarity_chances(m: float) -> Dictionary:
	var rows: Array = CartasConfig.RARITY_BY_MASTERY
	var x := clampf(m, 0.0, rows.size() - 1.0)
	var i := mini(rows.size() - 2, int(floor(x)))
	var f := x - i
	var out := {}
	for k in ["common", "rare", "special"]:
		out[k] = rows[i][k] + (rows[i + 1][k] - rows[i][k]) * f
	return out

static func can_offer(card: Dictionary, owned: Array) -> bool:
	return card["rarity"] == "common" or not owned.has(card["id"])

static func _pool(rarity: String, owned: Array, offer: Array) -> Array:
	var out: Array = []
	for c in CartasConfig.CARDS:
		if c["rarity"] == rarity and can_offer(c, owned) and not offer.has(c["id"]):
			out.append(c)
	return out

static func _pick(pool: Array, offer: Array, rng: SeededRng) -> Dictionary:
	if pool.is_empty():
		return {}
	var cats := {}
	for id in offer:
		cats[CartasConfig.by_id(id)["category"]] = true
	var fresh: Array = []
	for c in pool:
		if not cats.has(c["category"]):
			fresh.append(c)
	var from: Array = fresh if not fresh.is_empty() else pool
	return from[int(floor(rng.next() * from.size()))]

## Sorteia as cartas da escolha (ids, diferentes entre si). Mesma sequência do JS para o mesmo rng.
static func draw_offer(owned: Array, grades: Array, rng: SeededRng) -> Array:
	var m := mastery(grades)
	var ch := rarity_chances(m)
	var offer: Array = []
	var has_pact := rng.next() * 100.0 < CartasConfig.PACT_CHANCE_PERCENT and not _pool("pact", owned, offer).is_empty()
	var slots: int = CartasConfig.OFFER_SIZE - (1 if has_pact else 0)
	for s in range(slots):
		var got_rare := false
		for id in offer:
			if CartasConfig.by_id(id)["rarity"] in ["rare", "special"]:
				got_rare = true
		var need_rare := m >= CartasConfig.GUARANTEE_RARE_FROM_MASTERY and s == slots - 1 and not got_rare
		var r := rng.next() * 100.0
		var rarity := "special" if r < ch["special"] else ("rare" if r < ch["special"] + ch["rare"] else "common")
		if need_rare and rarity == "common":
			rarity = "rare"
		var order: Array = ["special", "rare", "common"] if rarity == "special" else (["rare", "common"] if rarity == "rare" else ["common", "rare"])
		for rr in order:
			var c := _pick(_pool(rr, owned, offer), offer, rng)
			if not c.is_empty():
				offer.append(c["id"])
				break
	if offer.size() < CartasConfig.OFFER_SIZE:
		var p := _pick(_pool("pact", owned, offer), offer, rng)
		if not p.is_empty():
			offer.append(p["id"])
	return offer
