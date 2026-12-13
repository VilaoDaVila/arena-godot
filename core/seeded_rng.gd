class_name SeededRng
extends RefCounted
## mulberry32, idêntico ao JS (core/combat.js: seededRng). Aritmética de 32 bits.

var _a: int

func _init(seed_value: int = 1) -> void:
	_a = seed_value & 0xFFFFFFFF

static func _imul(x: int, y: int) -> int:
	# multiplicação de 32 bits sem estourar int64
	var lo := (x & 0xFFFF) * y
	var hi := (((x >> 16) & 0xFFFF) * y) & 0xFFFF
	return (lo + (hi << 16)) & 0xFFFFFFFF

func next() -> float:
	_a = (_a + 0x6d2b79f5) & 0xFFFFFFFF
	var t := _a
	t = _imul(t ^ (t >> 15), t | 1)
	t = (t ^ ((t + _imul(t ^ (t >> 7), t | 61)) & 0xFFFFFFFF)) & 0xFFFFFFFF
	return float((t ^ (t >> 14)) & 0xFFFFFFFF) / 4294967296.0
