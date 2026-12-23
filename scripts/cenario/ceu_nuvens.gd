extends Node2D
## Nuvens finas que derivam devagar na frente do céu e da lua. A borda acende em dourado perto da lua.
## Imagem de dados (ceu_nuvens.png): R = parte clara, G = borda, B = base, A = recorte.

const VOLTA := 1080.0  # uma volta da câmera: mais rápidas que o céu, parecem mais perto
const TOPO := 100.0
const ALTURA := 112.0
const VENTO := 3.0  # pixels por segundo
const FASE := 800.0  # começa com a lua descoberta
const SOBRA := 60.0
const SHADER := """
shader_type canvas_item;
uniform vec2 lua = vec2(180.0, 150.0);
varying vec2 longe;
void vertex() {
	longe = (VERTEX - lua) / 80.0;
}
void fragment() {
	vec4 d = texture(TEXTURE, UV);
	float perto = clamp(1.0 - dot(longe, longe), 0.0, 1.0);
	perto *= perto;
	float baixo = clamp(longe.y * 0.8 + 0.4, 0.0, 1.0);
	vec3 corpo = mix(vec3(0.075, 0.045, 0.105), vec3(0.150, 0.060, 0.110), baixo);
	vec3 luz = mix(corpo * 1.45, vec3(0.42, 0.33, 0.30), perto * 0.75);
	vec3 c = mix(corpo, luz, d.r);
	c = mix(c, corpo * 0.75, d.b * 0.8);
	c = mix(c, mix(vec3(0.36, 0.21, 0.30), vec3(0.98, 0.86, 0.60), perto), d.g * (0.35 + 0.6 * perto));
	COLOR = vec4(c, d.a * 0.94);
}
"""

var view: BattleView
var _tex: Texture2D = load("res://assets/sprites/cenario/ceu_nuvens.png")
var _mat := ShaderMaterial.new()

func _init(v: BattleView) -> void:
	view = v
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var sh := Shader.new()
	sh.code = SHADER
	_mat.shader = sh
	material = _mat

## Recebe o centro da lua na tela, para saber quais bordas acender.
func atualizar(lua_x: float, lua_y: float) -> void:
	_mat.set_shader_parameter("lua", Vector2(lua_x, lua_y))
	queue_redraw()

func _draw() -> void:
	var larg := view.W + SOBRA * 2.0
	var k := _tex.get_width() / VOLTA
	var x := fposmod(view.cam.ca * VOLTA / TAU + FASE - view.now * VENTO, VOLTA) - SOBRA
	draw_texture_rect_region(_tex, Rect2(-SOBRA, TOPO, larg, ALTURA), Rect2(x * k, 0, larg * k, _tex.get_height()))
