class_name FakeCam
extends RefCounted
## Câmera "falso 3D" atrás do jogador (projeção em perspectiva sobre o plano da arena).

const W := 360.0
const H := 640.0
const CX := 180.0
const CY := 280.0
const FOC := 260.0
const HOR := 305.0   # altura do horizonte na tela
const CH := 70.0     # altura da câmera

var ca := PI / 2.0   # ângulo da câmera ao redor da arena
var lag := 0.0       # atraso entre jogador e câmera (inclina a tela)
var _cx0 := 0.0
var _cy0 := 0.0
var _fx0 := 0.0
var _fy0 := 0.0

func follow(target_angle: float, dt: float) -> void:
	lag = atan2(sin(target_angle - ca), cos(target_angle - ca))
	ca += lag * minf(1.0, dt * 9.0)

func spin(dt: float) -> void:
	ca += dt * 0.3
	lag = 0.0

func update_basis() -> void:
	var back: float = GameConfig.ORBIT_RADIUS + 105.0
	_cx0 = CX + back * cos(ca)
	_cy0 = CY + back * sin(ca)
	_fx0 = -cos(ca)
	_fy0 = -sin(ca)

## Retorna null se o ponto está atrás da câmera, senão [tela_x, tela_y, escala, profundidade].
func project(x: float, y: float, z: float) -> Variant:
	var dx := x - _cx0
	var dy := y - _cy0
	var d := dx * _fx0 + dy * _fy0
	if d < 8.0:
		return null
	var k := FOC / d
	return [180.0 + (-dx * _fy0 + dy * _fx0) * k, HOR + (CH - z) * k, k, d]

static func world_pos(theta: float, r: float) -> Vector2:
	return Vector2(CX + r * cos(theta), CY + r * sin(theta))
