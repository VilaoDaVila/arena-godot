class_name CamadaChao
extends CamadaCenario
## Chão: a arena de pedra e bronze, o terreno fora dela e a névoa do horizonte.
## O piso é um retângulo com shader (chao.gdshader) que desfaz a projeção da câmera; as rochas vão por cima dele.
## Imagens geradas por fonte-cenario/chao.py.

const IMG := "res://assets/sprites/cenario/chao_%s.png"
const ROCHA := Vector2(160.0, 120.0)  # tamanho de cada peça na folha
const N_ROCHAS := 22
const DEGRAU := 8.0                   # a terra fica abaixo do piso (igual ao shader)
const LUA_U := CamadaCeu.LUA.x / CamadaCeu.VOLTA  # onde a lua está na volta do céu, para o reflexo no piso

var _piso := Node2D.new()
var _mat := ShaderMaterial.new()
var _rochas: Texture2D = load(IMG % "rochas")
var _lista: Array = []
var _brilho := PackedFloat32Array()

func _init(v: BattleView) -> void:
	super(v)
	_mat.shader = load("res://scripts/cenario/chao.gdshader")
	for n in ["piso", "medalhao", "terra", "ruido"]:
		_mat.set_shader_parameter(n, load(IMG % n))
	_piso.material = _mat
	_piso.show_behind_parent = true
	_piso.draw.connect(_draw_piso)
	add_child(_piso)
	_brilho.resize(7)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in range(N_ROCHAS):
		var a := (i + rng.randf_range(-0.3, 0.3)) * TAU / N_ROCHAS
		var r := rng.randf_range(295.0, 470.0)
		_lista.append({"p": view._pos(a, r), "k": rng.randi() % 6, "t": rng.randf_range(0.30, 0.62), "v": rng.randf() < 0.5, "d": 0.0})

func _draw_piso() -> void:
	_piso.draw_rect(Rect2(-60, view.HOR - 18, view.W + 120, view.H - view.HOR + 78), Color.WHITE)

func atualizar(xf: Transform2D) -> void:
	super(xf)
	var c := view.cam
	_mat.set_shader_parameter("cam", Vector2(c._cx0 - view.CX, c._cy0 - view.CY))
	_mat.set_shader_parameter("frente", Vector2(c._fx0, c._fy0))
	_mat.set_shader_parameter("volta", fposmod(c.ca / TAU, 1.0))
	_mat.set_shader_parameter("tempo", fmod(view.now * 0.004, 1.0))
	_mat.set_shader_parameter("lua_x", fposmod(LUA_U * 720.0 - c.ca * 720.0 / TAU + 180.0, 720.0) - 180.0)
	for i in range(7):
		_brilho[i] = Cenario.tremula(i * 2, view.now)
	_mat.set_shader_parameter("tocha", _brilho)

## Rochas e ruínas espalhadas na terra, do lado de lá da arena, da mais longe para a mais perto.
func _draw() -> void:
	var c := view.cam
	for o in _lista:
		o["d"] = (o["p"].x - c._cx0) * c._fx0 + (o["p"].y - c._cy0) * c._fy0
	_lista.sort_custom(func(a, b): return a["d"] > b["d"])
	for o in _lista:
		if o["d"] < 300.0:
			break
		var q: Variant = c.project(o["p"].x, o["p"].y, -DEGRAU)
		var k: float = q[2] * o["t"]
		if absf(q[0] - 180.0) > 240.0 + ROCHA.x * k:
			continue
		# quanto mais longe, mais tomada pela névoa
		var f: float = clampf(remap(o["d"], 420.0, 800.0, 1.0, 0.55), 0.55, 1.0)
		var w: float = ROCHA.x * k * (-1.0 if o["v"] else 1.0)
		draw_texture_rect_region(_rochas, Rect2(q[0] - ROCHA.x * k / 2.0, q[1] - ROCHA.y * k + 4.0 * k, w, ROCHA.y * k),
			Rect2(Vector2(o["k"] * ROCHA.x, 0), ROCHA), Color(f, f * 0.92, f * 0.95))
