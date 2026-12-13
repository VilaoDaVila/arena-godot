class_name SpriteSheet
extends RefCounted
## Folha de sprites em grade. fw/fh = célula; px/py = pés do personagem na célula; s = escala de tela.
## Para trocar a arte: substitua os PNGs mantendo o tamanho da célula e o pivô.

var tex: Texture2D
var fw: int
var fh: int
var px: float
var py: float
var s: float
var cols: int

func _init(path: String, frame_w: int, frame_h: int, pivot_x: float, pivot_y: float, scale_s: float, columns: int) -> void:
	tex = load(path)
	fw = frame_w; fh = frame_h; px = pivot_x; py = pivot_y; s = scale_s; cols = columns

func src_rect(frame: int) -> Rect2:
	return Rect2((frame % cols) * fw, (frame / cols) * fh, fw, fh)

## Retângulo de destino (coordenadas locais, com o pivô em 0,0) para a escala sc.
func dst_rect(sc: float) -> Rect2:
	return Rect2(-px * s * sc, -py * s * sc, fw * s * sc, fh * s * sc)
