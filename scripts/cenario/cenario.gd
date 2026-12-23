class_name Cenario
extends RefCounted
## O que as partes do cenário (céu, montanhas, chão e colunas) têm em comum. Só apresentação.

const N_COLUNAS := 14
const RAIO_COLUNAS := GameConfig.ARENA_RADIUS + 16.0

## Colunas em volta da arena: a = ângulo, h = altura, fl = tem tocha.
static func colunas() -> Array:
	var out: Array = []
	for i in range(N_COLUNAS):
		out.append({"a": i * TAU / N_COLUNAS + 0.1, "h": 50.0 + float((i * 37) % 30), "fl": i % 2 == 0})
	return out

## Brilho da tocha i no instante t (0,75 a 1,0). A chama e a luz no chão usam o mesmo valor, para tremerem juntas.
static func tremula(i: int, t: float) -> float:
	var f := i * 1.7
	return 0.88 + 0.07 * sin(t * 7.3 + f) + 0.05 * sin(t * 13.1 + f * 2.3)
