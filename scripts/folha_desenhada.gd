class_name FolhaDesenhada
extends RefCounted
## Folha de sprites desenhada à mão, no formato de config/folhas.gd.
## carregar() devolve null se o PNG não existe (o jogo então desenha por código).
## Linhas em branco (transparentes) contam como "não desenhadas".

var tex: Texture2D
var fmt: Dictionary
var _ok: Array = []
var res := 1.0  # pixels da imagem por pixel do formato (a arte pode ter mais resolução)

## Inimigo: aceita a folha completa (um ataque por tipo) ou a antiga, de 7 linhas.
static func carregar_inimigo(id: String) -> FolhaDesenhada:
	var rel := Folhas.arquivo_inimigo(id)
	var novo := Folhas.inimigo_completo(id)
	var path: String = Folhas.PASTA.path_join(rel + ".png")
	if not ResourceLoader.exists(path):
		return null
	var t: Texture2D = load(path)
	if t == null:
		return null
	var cell: Vector2i = novo["celula"]
	var esperado: float = float(cell.x * novo["colunas"]) / float(cell.y * novo["total_linhas"])
	if absf(float(t.get_width()) / t.get_height() - esperado) > 0.01:
		return carregar(rel, Folhas.INIMIGO)
	var f := FolhaDesenhada.new()
	f.tex = t
	f.fmt = novo
	f.res = float(t.get_width()) / (cell.x * novo["colunas"])
	for l in novo["linhas"]:
		f._ok.append(true)
	return f

static func carregar(rel: String, formato: Dictionary) -> FolhaDesenhada:
	var path: String = Folhas.PASTA.path_join(rel + ".png")
	if not ResourceLoader.exists(path):
		return null
	var t: Texture2D = load(path)
	if t == null:
		return null
	var f := FolhaDesenhada.new()
	f.tex = t
	f.fmt = formato
	var img: Image = t.get_image()
	if img != null and img.is_compressed():
		img.decompress()
	var cell: Vector2i = formato["celula"]
	f.res = float(t.get_width()) / (cell.x * Folhas.colunas(formato))
	var any := false
	var ls: Array = formato["linhas"]
	for i in range(ls.size()):
		var r := Rect2i(0, int(i * cell.y * f.res), int(cell.x * int(ls[i]["n"]) * f.res), int(cell.y * f.res))
		var ok := true
		if img != null:
			r = r.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
			ok = r.has_area() and not img.get_region(r).is_invisible()
		f._ok.append(ok)
		any = any or ok
	return f if any else null

func tem(id: String) -> bool:
	var i := Folhas.linha(fmt, id)
	return i >= 0 and _ok[i]

## Primeiro id da lista que foi desenhado ("" se nenhum).
func primeira(ids: Array) -> String:
	for id in ids:
		if tem(id):
			return id
	return ""

## Índice do quadro: em laço pelo tempo t; senão pelo progresso u (0..1).
func indice(id: String, u: float, t: float) -> int:
	var l: Dictionary = fmt["linhas"][Folhas.linha(fmt, id)]
	var n: int = l["n"]
	if l.get("laco", false):
		return int(t * float(l["fps"])) % n
	if l.has("inicios"):
		var ini: Array = l["inicios"]
		var q := 0
		while q < n - 1 and u >= float(ini[q + 1]):
			q += 1
		return q
	return clampi(int(u * n), 0, n - 1)

## Desenha o quadro com os pés na origem do transform atual do canvas.
func desenhar(ci: CanvasItem, id: String, quadro: int, mod: Color = Color.WHITE) -> void:
	var cell: Vector2i = fmt["celula"]
	var pes: Vector2 = fmt.get("pes_morte", fmt["pes"]) if id == "dead" else fmt["pes"]
	var i := Folhas.linha(fmt, id)
	var l: Dictionary = fmt["linhas"][i]
	var src := Rect2((quadro + int(l.get("col", 0))) * cell.x * res, int(l.get("lin", i)) * cell.y * res, cell.x * res, cell.y * res)
	ci.draw_texture_rect_region(tex, Rect2(-pes, Vector2(cell)), src, mod)
