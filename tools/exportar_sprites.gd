extends SceneTree
## Exporta os modelos desenhados por código como folhas de sprite PNG (fundo transparente),
## para o usuário desenhar por cima. Uma folha por personagem, uma linha por estado.
## OUT=/tmp/sprites xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tools/exportar_sprites.gd

const E_CELL := Vector2i(320, 400)
const E_FEET := Vector2(160, 384)
const P_CELL := Vector2i(160, 160)
const P_FEET := Vector2(80, 150)
const P_SCALE := 1.3

class Painter extends Node2D:
	var mode := "enemy"
	var shape := ""
	var tint := Color.WHITE
	var st := {}
	var feet := Vector2.ZERO
	var sc := 1.0
	var rig := {}
	var kind := "idle"
	var u := 0.0
	var t := 0.0
	var dir := 1.0
	func _draw() -> void:
		draw_set_transform(feet, 0.0, Vector2(sc, sc))
		if mode == "enemy":
			MobShapes.draw(self, shape, tint, st)
		elif mode == "player":
			PlayerShape.draw(self, rig, kind, u, t, 1.0, Color.WHITE, dir, 0.0)
		elif mode == "flask":
			draw_set_transform(Vector2(4, 4), 0.0, Vector2(3, 3))
			UIStyle.flask(self, 0, 0, u > 0.5)

var vp: SubViewport
var painter: Painter
var out_dir := OS.get_environment("OUT") if OS.get_environment("OUT") != "" else "user://sprites"

func _initialize() -> void:
	vp = SubViewport.new()
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	painter = Painter.new()
	vp.add_child(painter)
	_run.call_deferred()

func _grab() -> Image:
	painter.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	return vp.get_texture().get_image()

## Folha: rows = [[nome_da_linha, [quadros...]]]; cada quadro é um Callable que prepara o painter.
func _sheet(path: String, cell: Vector2i, rows: Array, feet: Vector2) -> Dictionary:
	vp.size = cell
	var cols := 0
	for r in rows:
		cols = maxi(cols, r[1].size())
	var img := Image.create(cell.x * cols, cell.y * rows.size(), false, Image.FORMAT_RGBA8)
	var guide := Image.create(cell.x * cols, cell.y * rows.size(), false, Image.FORMAT_RGBA8)
	guide.fill(Color(0.93, 0.92, 0.9))
	for ri in range(rows.size()):
		var frames: Array = rows[ri][1]
		for ci in range(frames.size()):
			frames[ci].call()
			var fr: Image = await _grab()
			fr.convert(Image.FORMAT_RGBA8)
			var dst := Vector2i(ci * cell.x, ri * cell.y)
			img.blit_rect(fr, Rect2i(Vector2i.ZERO, cell), dst)
			guide.blend_rect(fr, Rect2i(Vector2i.ZERO, cell), dst)
			# guia: borda da célula e cruz no pivô (pés)
			for x in range(cell.x):
				guide.set_pixel(dst.x + x, dst.y, Color(0.6, 0.6, 0.65))
			for y in range(cell.y):
				guide.set_pixel(dst.x, dst.y + y, Color(0.6, 0.6, 0.65))
			for d in range(-6, 7):
				guide.set_pixel(dst.x + int(feet.x) + d, dst.y + int(feet.y), Color(0.1, 0.6, 1.0))
				guide.set_pixel(dst.x + int(feet.x), dst.y + int(feet.y) + clampi(d, -6, 6) - 0, Color(0.1, 0.6, 1.0))
	DirAccess.make_dir_recursive_absolute(out_dir.path_join(path.get_base_dir()))
	img.save_png(out_dir.path_join(path + ".png"))
	guide.save_png(out_dir.path_join(path + "_guia.png"))
	var names: Array = []
	for r in rows:
		names.append("%s (%d)" % [r[0], r[1].size()])
	print("folha: ", path, " ", img.get_size(), " ", names)
	return {"path": path, "rows": names}

func _enemy_frames(id: String) -> Array:
	var look := EnemyVisuals.for_enemy(id)
	var shape: String = look["shape"]
	var tint: Color = look["tint"]
	var mk := func(stt: Dictionary) -> Callable:
		return func():
			painter.mode = "enemy"
			painter.shape = shape
			painter.tint = tint
			painter.feet = E_FEET
			painter.sc = 0.92 if id.ends_with("boss") else 1.0
			var base := {"t": 0.0, "cast": 0.0, "strike": false, "rec": false, "fury": false, "flash": false, "stage": 1}
			base.merge(stt, true)
			painter.st = base
	return [
		["parado", [mk.call({"t": 0.0}), mk.call({"t": 0.35}), mk.call({"t": 0.7}), mk.call({"t": 1.05})]],
		["preparando", [mk.call({"t": 1.2, "cast": 0.33}), mk.call({"t": 1.3, "cast": 0.66}), mk.call({"t": 1.4, "cast": 1.0})]],
		["golpe", [mk.call({"t": 1.5, "strike": true}), mk.call({"t": 1.6, "strike": true, "cast": 0.2})]],
		["cansado", [mk.call({"t": 2.0, "rec": true}), mk.call({"t": 2.4, "rec": true})]],
		["furia", [mk.call({"t": 3.0, "fury": true}), mk.call({"t": 3.3, "fury": true, "cast": 0.6})]],
		["dano", [mk.call({"t": 3.5, "flash": true})]],
	]

func _player_frames() -> Array:
	var mk := func(k: String, uu: float, tt: float, dd: float = 1.0) -> Callable:
		return func():
			painter.mode = "player"
			painter.feet = P_FEET if k != "dead" else Vector2(148, 150)  # caído: o corpo vai para a esquerda
			painter.sc = P_SCALE
			painter.kind = k
			painter.u = uu
			painter.t = tt
			painter.dir = dd
			painter.rig = PlayerShape.target(k, uu, tt)
	var row := func(k: String, n: int, t0: float = 0.0) -> Array:
		var out: Array = []
		for i in range(n):
			out.append(mk.call(k, float(i) / n, t0 + i * 0.3))
		return out
	return [
		["parado", row.call("idle", 4)],
		["tiro (a flecha sai no quadro 5)", row.call("shoot", 8)],
		["pulo", row.call("jump", 4)],
		["rolar", row.call("roll", 6)],
		["dano", [mk.call("hurt", 0.0, 0.0), mk.call("hurt", 0.0, 0.2)]],
		["beber estus", row.call("drink", 4)],
		["morte", [mk.call("dead", 0.0, 0.0), mk.call("dead", 0.33, 0.0), mk.call("dead", 0.66, 0.0), mk.call("dead", 1.0, 0.0)]],
	]

func _run() -> void:
	var report: Array = []
	report.append(await _sheet("personagens/arqueiro", P_CELL, _player_frames(), P_FEET))
	for id in GameConfig.enemies().map(func(e): return e["id"]):
		var nm: String = EnemyVisuals.name_for(id).to_lower().replace(" ", "-").replace("ã", "a").replace("â", "a").replace("ú", "u").replace("á", "a").replace("ç", "c").replace("ê", "e").replace("é", "e").replace("í", "i").replace("ó", "o").replace("ô", "o")
		report.append(await _sheet("inimigos/%s_%s" % [id, nm], E_CELL, _enemy_frames(id), E_FEET))
	vp.size = Vector2i(56, 72)
	painter.mode = "flask"
	painter.u = 1.0
	var f1: Image = await _grab()
	painter.u = 0.0
	var f0: Image = await _grab()
	DirAccess.make_dir_recursive_absolute(out_dir.path_join("interface"))
	f1.save_png(out_dir.path_join("interface/estus_cheio.png"))
	f0.save_png(out_dir.path_join("interface/estus_vazio.png"))
	var fa := FileAccess.open(out_dir.path_join("folhas.txt"), FileAccess.WRITE)
	for r in report:
		fa.store_line("%s: %s" % [r["path"], ", ".join(r["rows"])])
	fa.close()
	quit(0)
