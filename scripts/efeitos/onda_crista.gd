class_name OndaCrista
extends RefCounted
## Peças da crista das ondas ("dentes"): cada material tem a sua silhueta. Usado só por EfeitoOnda.
## Formas em unidades: x de -0,5 a 0,5 ao longo da onda, y de 0 (chão) a 1 (ponta). "brilho" é a face clara.

const FORMAS := {
	"placa": {"corpo": [[-0.5, 0.0], [-0.44, 0.66], [-0.1, 1.0], [0.36, 0.8], [0.5, 0.0]],
		"brilho": [[-0.38, 0.0], [-0.33, 0.62], [-0.08, 0.88], [0.0, 0.1]]},
	"lamina": {"corpo": [[-0.5, 0.0], [-0.2, 0.42], [0.3, 1.0], [0.32, 0.45], [0.5, 0.0]],
		"brilho": [[-0.3, 0.08], [-0.05, 0.45], [0.24, 0.86], [0.02, 0.1]]},
	"lingua": {"corpo": [[-0.5, 0.0], [-0.46, 0.32], [-0.2, 0.56], [0.05, 1.0], [0.24, 0.62], [0.46, 0.3], [0.5, 0.0]],
		"brilho": [[-0.24, 0.0], [-0.22, 0.26], [0.02, 0.66], [0.22, 0.24], [0.24, 0.0]]},
	"cristal": {"corpo": [[-0.3, 0.0], [-0.4, 0.55], [0.02, 1.0], [0.4, 0.62], [0.3, 0.0]],
		"brilho": [[-0.2, 0.05], [-0.28, 0.54], [0.0, 0.9], [0.04, 0.1]]},
	"duna": {"corpo": [[-0.6, 0.0], [-0.34, 0.42], [0.06, 0.78], [0.36, 1.0], [0.34, 0.5], [0.6, 0.0]],
		"brilho": [[-0.36, 0.14], [-0.2, 0.42], [0.26, 0.86], [0.04, 0.4]]},
	"nuvem": {"corpo": [[-0.62, 0.0], [-0.66, 0.4], [-0.38, 0.72], [0.0, 1.0], [0.34, 0.86], [0.62, 0.46], [0.6, 0.0]],
		"brilho": [[-0.42, 0.34], [-0.3, 0.62], [0.0, 0.88], [0.18, 0.74], [-0.08, 0.5]]},
	"presa": {"corpo": [[-0.4, 0.0], [-0.42, 0.4], [-0.16, 0.8], [0.34, 1.0], [0.14, 0.62], [0.16, 0.3], [0.34, 0.0]],
		"brilho": [[-0.26, 0.06], [-0.28, 0.4], [-0.08, 0.72], [0.12, 0.84], [-0.06, 0.4], [-0.04, 0.06]]},
	"gota": {"corpo": [[-0.5, 0.0], [-0.26, 0.34], [-0.18, 0.62], [-0.26, 0.84], [0.0, 1.0], [0.26, 0.84], [0.18, 0.62], [0.26, 0.34], [0.5, 0.0]],
		"brilho": [[-0.2, 0.1], [-0.1, 0.5], [-0.14, 0.8], [0.0, 0.9], [0.0, 0.3]]},
}
const FORMA_DO_MATERIAL := {"aco": "lamina", "real": "lamina", "pedra": "placa", "lava": "placa", "brasa": "lingua",
	"cinza": "nuvem", "areia": "duna", "sangue": "gota", "osso": "presa", "musgo": "presa", "veneno": "presa",
	"espirito": "cristal", "arcano": "cristal", "eclipse": "cristal", "oco": "cristal"}

static func forma(material: String) -> Dictionary:
	return FORMAS[FORMA_DO_MATERIAL.get(material, "placa")]

## Um dente em pé. b = base na tela, tx = vetor da largura na tela, alt = altura na tela, torto = quanto a ponta deita.
static func dente(kit: FxKit, f: Dictionary, b: Vector2, tx: Vector2, alt: float, torto: float, contorno: float,
		cor: Color, claro: Color, escuro: Color) -> void:
	var corpo := PackedVector2Array()
	var fora := PackedVector2Array()
	var c := b + Vector2(0.0, -alt * 0.45)
	for q in f["corpo"]:
		var p: Vector2 = b + tx * (q[0] + torto * q[1]) - Vector2(0.0, alt * q[1])
		corpo.append(p)
		fora.append(p + (p - c).normalized() * contorno)
	_preenche(kit, fora, escuro)
	_preenche(kit, corpo, cor)
	var br := PackedVector2Array()
	for q in f["brilho"]:
		br.append(b + tx * (q[0] + torto * q[1]) - Vector2(0.0, alt * q[1]))
	_preenche(kit, br, claro)

## Liga o lado esquerdo ao direito em fatias: menos triângulos que um leque e aceita ponta curva.
static func _preenche(kit: FxKit, p: PackedVector2Array, cor: Color) -> void:
	var esq := PackedVector2Array()
	var dir := PackedVector2Array()
	for i in range((p.size() + 1) / 2):
		esq.append(p[i])
		dir.append(p[p.size() - 1 - i])
	kit.faixa(esq, dir, cor, cor)
