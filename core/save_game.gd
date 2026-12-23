class_name SaveGame
extends RefCounted
## Salvamento da campanha (14/12/2026). Lógica pura: transforma Campaign em dicionário e volta,
## e grava/lê um JSON em user:// (no celular, a pasta de dados do app).
## Salva: estágio/batalha atual, XP, nível, pontos, cartas, escolha de carta pendente, a Brasa usada,
## a vida que passa de um estágio pro outro e o frasco (14/12/2026).
## 22/12/2026: a luta em andamento também é salva (Campaign.fight): vida do jogador e do inimigo, poções e nota.
## 23/12/2026: e também os golpes em curso, a fúria, as flechas e as recargas.

const PATH := "user://save.json"
const VERSION := 2  # 14/12/2026: níveis até 30, Crítico, vida e frasco entre estágios (saves da versão 1 recomeçam)

static func to_dict(c: Campaign) -> Dictionary:
	return {"version": VERSION, "index": c.index, "revive_used": c.revive_used,
		"hp": c.hp, "potion_cd": c.potion_cd.duplicate(), "cycle": c.cycle, "fight": c.fight.duplicate(true), "progression": c.progression.snapshot()}

## Precisão total (23/12/2026): a luta salva volta com os mesmos números, sem arredondar.
static func to_json(c: Campaign) -> String:
	return JSON.stringify(to_dict(c), "", true, true)

## Devolve null se o dicionário não for um save válido.
static func from_dict(d: Dictionary) -> Campaign:
	if int(d.get("version", 0)) != VERSION or not d.has("progression") or not d.has("index"):
		return null
	var prog := Progression.from_snapshot(d["progression"])
	if prog == null:
		return null
	var c := Campaign.new(prog)
	c.index = clampi(int(d["index"]), 0, c.order.size())
	c.cycle = maxi(0, int(d.get("cycle", 0)))  # 20/12/2026: NG+ (saves sem o campo = primeira volta)
	if c.finished():
		c.start_new_game_plus()  # 20/12/2026: campanha zerada volta como NG+ (antes recomeçava do zero)
		return c
	c.revive_used = bool(d.get("revive_used", false))
	c.hp = float(d.get("hp", -1.0))
	var fg: Variant = d.get("fight", {})  # saves sem o campo: a luta começa do zero
	if fg is Dictionary:
		c.fight = fg
	var cd: Variant = d.get("potion_cd", [])
	if cd is Array:
		for x in cd:
			c.potion_cd.append(clampi(int(x), 0, 9))
	return c

static func save(c: Campaign, path: String = PATH) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Não consegui salvar em " + tmp)
		return false
	f.store_string(to_json(c))
	f.close()
	# grava num arquivo temporário e troca no fim: um corte no meio não estraga o save anterior
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))
	return err == OK

## Campanha salva, ou null se não há save (ou ele está corrompido).
static func load_campaign(path: String = PATH) -> Campaign:
	if not FileAccess.file_exists(path):
		return null
	var text := FileAccess.get_file_as_string(path)
	var data: Variant = JSON.parse_string(text)
	if not (data is Dictionary):
		push_warning("Save inválido, começando do zero: " + path)
		return null
	return from_dict(data)

static func exists(path: String = PATH) -> bool:
	return FileAccess.file_exists(path)

static func erase(path: String = PATH) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
