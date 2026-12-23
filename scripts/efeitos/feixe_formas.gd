class_name FeixeFormas
extends RefCounted
## Formas dos materiais usadas pelo feixe e pelo giro: dentes de pé (espinho, língua, gota, cristal) e riscos no chão.

## Família visual de cada material: muda o contorno, os dentes e os detalhes do golpe.
const FAMILIA := {
	"aco": "corte", "oco": "corte", "real": "corte",
	"brasa": "lingua", "lava": "lingua", "cinza": "lingua", "areia": "lingua",
	"sangue": "jorro", "veneno": "jorro",
	"espirito": "lanca", "arcano": "lanca", "eclipse": "lanca",
	"osso": "espinho", "pedra": "espinho", "musgo": "espinho",
}
## Meia largura do dente em alturas 0, 1/4, 1/2, 3/4 e 1.
const PERFIL := {
	"corte": [0.55, 0.62, 0.5, 0.28, 0.0], "lingua": [0.75, 1.0, 0.72, 0.36, 0.0], "jorro": [1.0, 0.62, 0.4, 0.42, 0.0],
	"lanca": [0.5, 0.85, 1.0, 0.55, 0.0], "espinho": [1.0, 0.78, 0.54, 0.28, 0.0],
}
## Meia largura do risco no chão, do começo (perto do inimigo) à ponta.
const PASSOS_JORRO := [0.0, 0.14, 0.28, 0.45, 0.62, 0.78, 0.88, 0.95, 1.0]  # mais pontos na cabeça da gota
const RISCO := {
	"corte": [0.0, 0.25, 0.4, 0.5, 0.4, 0.0], "lingua": [0.1, 0.45, 0.8, 1.0, 0.55, 0.0], "jorro": [0.15, 0.4, 0.34, 0.46, 1.0, 0.0],
	"lanca": [0.0, 0.25, 0.45, 0.7, 1.0, 0.0], "espinho": [0.1, 0.5, 0.35, 0.8, 0.5, 0.0],
}

static func familia(id: String) -> String:
	return FAMILIA[EfeitosConfig.material(id)]

## Lê o perfil em qualquer ponto s (0 a 1). redondo: curva suave, para fogo e líquido; senão reta, para sólidos.
static func _ler(perfil: Array, s: float, redondo: bool) -> float:
	var n := perfil.size() - 1
	var i := mini(int(s * n), n - 1)
	if not redondo:
		return lerpf(perfil[i], perfil[i + 1], s * n - i)
	if s > 0.8 and perfil[n] == 0.0:  # ponta arredondada
		return perfil[n - 1] * sqrt(maxf(0.0, 1.0 - pow((s - 0.8) / 0.2, 2.0)))
	return maxf(0.0, cubic_interpolate(perfil[i], perfil[i + 1], perfil[maxi(0, i - 1)], perfil[mini(n, i + 2)], s * n - i))

## Dente de pé, em tela: base b, altura e meia largura em pixels, "deita" = quanto a ponta vai para o lado.
## Contorno escuro, corpo, e uma face clara de um lado só.
static func dente(kit: FxKit, fam: String, b: Vector2, alt: float, larg: float, deita: float, tema: Dictionary, onda: float) -> void:
	if alt < 1.5:
		return
	var perfil: Array = PERFIL[fam]
	var e := PackedVector2Array(); var d := PackedVector2Array()
	var eo := PackedVector2Array(); var do := PackedVector2Array()
	var meio := PackedVector2Array(); var claro := PackedVector2Array()
	var redondo := fam == "jorro"
	var n := 5 if redondo else 4
	for k in range(n + 1):
		var s := float(k) / n
		var x := deita * s * s
		if fam == "lingua" or redondo:
			x += sin(onda + s * 4.0) * larg * 0.45 * s
		var c := b + Vector2(x, -alt * s)
		var w := _ler(perfil, s, redondo) * larg
		e.append(c - Vector2(w, 0.0)); d.append(c + Vector2(w, 0.0))
		var co := c + Vector2(0.0, (-2.6 if k == n else 0.0) + (1.0 if k == 0 else 0.0))
		eo.append(co - Vector2(w + 1.3, 0.0)); do.append(co + Vector2(w + 1.3, 0.0))
		meio.append(c + Vector2(w * 0.1, 0.0)); claro.append(c - Vector2(w * 0.72, 0.0))
	var borda: Color = tema["borda"]
	kit.disco(b, larg * 1.5, larg * 0.5, 6, borda, borda)  # base assentada no chão
	if redondo:
		var c := b + Vector2(deita * 1.4, -alt * 1.16)
		kit.disco(c, larg * 0.38 + 1.0, larg * 0.42 + 1.0, 6, borda, borda)
		kit.disco(c, larg * 0.38, larg * 0.42, 6, tema["corpo"], tema["corpo"])
	kit.faixa(eo, do, borda, borda)
	kit.faixa(e, d, tema["corpo"], (tema["corpo"] as Color).lerp(borda, 0.35))
	kit.faixa(claro, meio, tema["nucleo"], tema["nucleo"])

## Risco radial no chão em 3 tons, de r0 a r1 no ângulo a, com meia largura em rad.
static func risco(kit: FxKit, fam: String, a: float, r0: float, r1: float, larg: float, tema: Dictionary, onda: float) -> void:
	if r1 - r0 < 3.0 or larg < 0.004:
		return
	var perfil: Array = RISCO[fam]
	var e := PackedVector2Array(); var d := PackedVector2Array()
	var c1 := PackedVector2Array(); var c2 := PackedVector2Array()
	var n1 := PackedVector2Array(); var n2 := PackedVector2Array()
	var redondo := fam == "lingua" or fam == "jorro"
	var n := PASSOS_JORRO.size() - 1 if fam == "jorro" else (10 if redondo else 5)
	var brilho := 0.44 if redondo else 0.62
	for k in range(n + 1):
		var s: float = PASSOS_JORRO[k] if fam == "jorro" else float(k) / n
		var r := lerpf(r0, r1, s)
		var t := a
		if redondo:
			t += sin(onda + s * 6.0) * larg * 0.35
		elif fam == "espinho":
			t += (larg * 0.3 if k % 2 == 0 else -larg * 0.3) * (1.0 - s)
		var w := _ler(perfil, s, redondo and (fam == "jorro" or s < 0.8)) * larg
		var p := kit.tela(kit.polar(t - w, r))
		var q := kit.tela(kit.polar(t + w, r))
		e.append(p); d.append(q)
		c1.append(p.lerp(q, 0.14)); c2.append(p.lerp(q, 0.86))
		n1.append(p.lerp(q, 0.26 if redondo else 0.36)); n2.append(p.lerp(q, brilho))
	kit.faixa(e, d, tema["borda"], tema["borda"])
	kit.faixa(c1, c2, tema["corpo"], tema["corpo"])
	kit.faixa(n1, n2, tema["nucleo"], tema["nucleo"])

## Pingo solto no chão (à frente do jorro).
static func pingo(kit: FxKit, a: float, r: float, raio: float, tema: Dictionary) -> void:
	var p := kit.polar(a, r)
	var c := kit.tela(p)
	var k := kit.escala(p) * raio
	kit.disco(c, k * 1.0 + 1.0, k * 0.62 + 1.0, 9, tema["borda"], tema["borda"])
	kit.disco(c, k, k * 0.6, 9, tema["corpo"], tema["corpo"])
	kit.disco(c - Vector2(k, k * 0.6) * 0.3, k * 0.35, k * 0.2, 6, tema["nucleo"], tema["nucleo"])
