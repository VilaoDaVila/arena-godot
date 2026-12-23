shader_type canvas_item;
render_mode unshaded, blend_mix;
// Chão visto pela câmera falsa: cada ponto da tela volta para o plano da arena (conta inversa de FakeCam.project).
// Medidas em unidades da arena, com o centro dela na origem.

uniform sampler2D piso : filter_linear_mipmap_anisotropic, repeat_enable;      // polar: x = 90 graus, y = raio 78 a 278
uniform sampler2D medalhao : filter_linear_mipmap_anisotropic, repeat_disable; // raio 0 a 84, visto de cima
uniform sampler2D terra : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;                 // r = manchas, g = névoa, b = miúdo
uniform vec2 cam;        // câmera em relação ao centro
uniform vec2 frente;
uniform float volta;     // ângulo da câmera em voltas
uniform float tempo;     // já dentro de um ciclo curto
uniform float lua_x;     // onde a lua está na tela
uniform float tocha[7];  // brilho de cada tocha

const float HOR = 305.0;
const float FOC = 260.0;
const float ALT = 70.0;      // altura da câmera
const float DEGRAU = 8.0;    // altura da arena sobre a terra
const float ARO = 235.0;
const float ORBITA = 200.0;
const float BORDA = 240.5;
const float R_COL = 251.0;
const float A_COL = 0.1;     // ângulo da primeira coluna
const float GOMO = 0.5235988;

const vec3 BRONZE = vec3(0.478, 0.404, 0.200);  // #7a6733
const vec3 NEVOA = vec3(0.150, 0.056, 0.062);

varying vec2 pos;

void vertex() {
	pos = VERTEX;
}

// Distância até a borda da plataforma: círculo + um pedestal quadrado sob cada coluna.
float plataforma(vec2 p, float r, float a) {
	float da = mod(a - A_COL + TAU / 28.0, TAU / 14.0) - TAU / 28.0;
	vec2 q = abs(vec2(r * cos(da) - R_COL, r * sin(da))) - vec2(12.0);
	float ped = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 2.5;
	return min(r - BORDA, ped);
}

// Luz da tocha mais próxima (as sete ficam a distâncias iguais, e uma não alcança a outra).
float luz(float r, float a) {
	float k = (a - A_COL) / (TAU / 7.0) + 0.5;
	float da = (fract(k) - 0.5) * TAU / 7.0;
	float d = length(vec2(r * cos(da) - R_COL, r * sin(da)));
	float f = clamp(1.0 - d / 78.0, 0.0, 1.0);
	return f * f * tocha[int(mod(floor(k), 7.0))];
}

vec3 cor_topo(vec2 p, vec2 gx, vec2 gy, float r, float a, float sd, float px) {
	vec3 c;
	float ra = max(r, 1.0);
	vec2 dir = p / ra;
	vec2 per = vec2(-dir.y, dir.x);
	// passo no raio e no ângulo por ponto da tela, sem o salto do atan
	vec2 dr = vec2(dot(gx, dir), dot(gy, dir));
	vec2 ds = vec2(dot(gx, per), dot(gy, per));
	float nivel = log2(max(px, 0.02));  // nível de mipmap à mão: dentro de um if a derivada automática não é garantida
	vec3 man = textureLod(ruido, p / 230.0, max(nivel - 0.8, 0.0)).rgb;
	if (r < 82.4) {
		c = textureGrad(medalhao, p / 168.0 + 0.5, gx / 168.0, gy / 168.0).rgb;
	} else {
		vec2 uv = vec2(a / (GOMO * 3.0), (r - 78.0) / 200.0);
		vec2 ux = vec2(ds.x / (ra * GOMO * 3.0), dr.x / 200.0);
		vec2 uy = vec2(ds.y / (ra * GOMO * 3.0), dr.y / 200.0);
		c = textureGrad(piso, uv, ux * 0.8, uy * 0.8).rgb;
	}
	c = mix(vec3(0.118, 0.103, 0.092), c, 0.80) * 0.93;  // pouco contraste: os avisos vêm antes
	// manchas largas de umidade e pó: quebram a repetição do piso
	c *= 1.0 - 0.17 * smoothstep(0.54, 0.57, man.r) + 0.09 * smoothstep(0.40, 0.37, man.r);

	// incrustações de bronze: nunca mais finas que um ponto da tela, para não sumirem longe
	float pr = max(length(dr), 0.05);
	float ps = max(length(ds), 0.05);
	float gasto = smoothstep(0.60, 0.52, textureLod(ruido, p / 47.0, max(nivel + 1.4, 0.0)).b);
	float raio = abs(mod(a + GOMO * 0.5, GOMO) - GOMO * 0.5) * r;
	float trilha = abs(r - ORBITA);
	float lr = max(0.75, ps * 0.45);
	float lt = max(0.85, pr * 0.45);
	float in_raio = (1.0 - smoothstep(lr - ps * 0.5, lr + ps * 0.5, raio)) * step(84.0, r) * step(r, 231.5);
	float in_trilha = 1.0 - smoothstep(lt - pr * 0.5, lt + pr * 0.5, trilha);
	float los = raio + trilha;
	float pl = max(pr, ps);
	float in_los = 1.0 - smoothstep(5.2 - pl * 0.5, 5.2 + pl * 0.5, los);
	float inc = max(max(in_raio, in_trilha) * mix(0.25, 1.0, gasto) * 0.62, in_los * 0.72);
	vec3 bz = BRONZE * (0.62 + 0.22 * step(0.0, ORBITA - r) * in_los);
	bz *= 1.0 - 0.45 * in_los * (1.0 - smoothstep(0.0, pl, abs(los - 3.2) - 0.35));
	c = mix(c, bz, inc);

	// luz: tochas quentes na borda e um reflexo pálido sob a lua
	float l = luz(r, a);
	float deg = l * 0.55 + 0.10 * smoothstep(0.10, 0.12, l + (man.b - 0.5) * 0.05) + 0.14 * smoothstep(0.30, 0.33, l + (man.b - 0.5) * 0.08);
	c *= vec3(1.0) + deg * vec3(2.1, 1.35, 0.45) * mix(0.62, 1.0, step(ARO, r));
	float lu = (pos.x - lua_x) / 70.0;
	c *= vec3(1.0) + exp(-lu * lu) * smoothstep(430.0, 345.0, pos.y) * vec3(0.15, 0.15, 0.14);

	// aro de bronze: faixa grossa com fio de luz por dentro, sombra por fora e emendas
	float la = max(1.7, pr * 0.62);
	float aro = r - ARO;
	float in_aro = 1.0 - smoothstep(la - pr * 0.5, la + pr * 0.5, abs(aro));
	if (in_aro > 0.0) {
		vec3 b = BRONZE * (1.0 + 0.20 * smoothstep(-0.45, -0.75, aro / la) - 0.34 * smoothstep(0.30, 0.45, aro / la));
		b *= mix(0.86, 1.0, smoothstep(0.62, 0.55, textureLod(ruido, p / 61.0, max(nivel + 1.0, 0.0)).b)) * mix(1.0, 0.86, smoothstep(480.0, 550.0, pos.y));
		float em = abs(fract(a / (GOMO / 3.0) + 0.5) - 0.5) * (GOMO / 3.0) * r;
		b *= 1.0 - 0.6 * (1.0 - smoothstep(0.25, 0.25 + ps, em)) * smoothstep(1.6, 0.6, ps);
		float cr = length(vec2(abs(em - 2.6), aro));  // cravos dos dois lados da emenda
		b *= 1.0 + 0.45 * (1.0 - smoothstep(0.55, 0.55 + pr, cr)) * smoothstep(1.2, 0.5, ps);
		c = mix(c, b * (1.0 + l * vec3(0.9, 0.55, 0.2)), in_aro);
	}
	// pedestal da coluna: sulco em volta do pé
	float da = mod(a - A_COL + TAU / 28.0, TAU / 14.0) - TAU / 28.0;
	vec2 q = abs(vec2(r * cos(da) - R_COL, r * sin(da)));
	c *= 1.0 - 0.5 * smoothstep(13.0, 8.0, max(q.x, q.y)) * step(238.0, r);
	// quina clara da pedra antes do degrau
	c *= 1.0 + 0.55 * smoothstep(-1.3 - pr, -1.3, sd) * step(238.0, r);
	return c;
}

void fragment() {
	float y = max(pos.y - HOR, 0.6);
	vec2 lado = vec2(-frente.y, frente.x);
	float d0 = FOC * ALT / y;
	float d1 = FOC * (ALT + DEGRAU) / y;
	vec2 olhar = frente + lado * ((pos.x - 180.0) / FOC);
	vec2 p0 = cam + olhar * d0;                 // no plano da arena
	vec2 p1 = cam + olhar * d1;                 // no plano da terra, mais baixo
	vec2 gx = dFdx(p0);
	vec2 gy = dFdy(p0);
	vec2 hx = dFdx(p1);
	vec2 hy = dFdy(p1);
	if (pos.y < HOR) {  // a névoa sobe um pouco no pé das montanhas
		float s = 1.0 - (HOR - pos.y) / 18.0;
		COLOR = vec4(NEVOA, 0.85 * s * s);
	} else {
	float r0 = length(p0);
	float a0 = atan(p0.y, p0.x);
	float sd0 = plataforma(p0, r0, a0);
	vec2 dir = p0 / max(r0, 1.0);
	float px = max(length(vec2(dot(gx, dir), dot(gy, dir))), 0.02);
	float dentro = 1.0 - smoothstep(-0.5 * px, 0.5 * px, sd0);

	vec3 c = vec3(0.0);
	if (dentro > 0.0) {
		c = cor_topo(p0, gx, gy, r0, a0, sd0, px);
	}
	if (dentro < 1.0) {
		float r1 = length(p1);
		float a1 = atan(p1.y, p1.x);
		float sd1 = plataforma(p1, r1, a1);
		float px1 = max(px, 0.02);
		vec3 f;
		// terra e rocha quebrada; escurece encostada na arena
		f = textureGrad(terra, p1 / 260.0, hx / 90.0, hy / 90.0).rgb;
		f *= 0.75 + 0.5 * smoothstep(0.42, 0.60, textureLod(ruido, p1 / 520.0, 1.0).r);
		f *= mix(0.35, 1.0, smoothstep(0.0, 14.0, sd1));
		f *= vec3(1.0) + luz(r1, a1) * vec3(4.2, 2.2, 0.8);
		// frente do degrau: o raio entra na pedra entre os dois planos
		float fr = 1.0 - smoothstep(-0.5 * px1, 0.5 * px1, sd1);
		if (fr > 0.0) {
			float t = clamp(sd0 / max(sd0 - sd1, 0.01), 0.0, 1.0);
			vec2 pf = mix(p0, p1, t);
			float af = atan(pf.y, pf.x);
			float esc = 1.0 / (r0 * GOMO * 3.0);
			vec3 b = textureGrad(piso, vec2(af / (GOMO * 3.0), 0.952 + t * 0.043), vec2(length(gx) * esc, 0.0), vec2(0.0, 0.0008)).rgb;
			b *= mix(1.05, 0.40, t);
			f = mix(f, b, fr);
		}
		// névoa vermelha rente à terra, em bancos largos que passam devagar (presos à volta do horizonte)
		vec2 v = vec2(pos.x / 720.0 - volta, y / 150.0);
		float n = textureLod(ruido, vec2(v.x * 2.0 + tempo, v.y * 1.3), 0.0).g * 0.65
			+ textureLod(ruido, vec2(v.x * 5.0 - tempo * 2.0, v.y * 3.0 + 0.3), 0.0).g * 0.35;
		float alto = 1.0 - smoothstep(4.0, 66.0, y);
		float nv = alto * (0.80 + 0.22 * smoothstep(0.42, 0.62, n)) + 0.45 * alto * (1.0 - alto) * smoothstep(0.46, 0.60, n) * (1.0 - fr * 0.5);
		f = mix(f, NEVOA * (0.86 + 0.16 * smoothstep(0.44, 0.50, n) + 0.14 * smoothstep(0.56, 0.61, n)), clamp(nv, 0.0, 0.94));
		c = mix(f, c, dentro);
	}
	// o lado de lá da arena pega um pouco da névoa, sem avermelhar o piso
	c = mix(c, vec3(0.105, 0.075, 0.075), 0.30 * dentro * smoothstep(62.0, 30.0, y));
	// some no escuro embaixo, onde fica o texto do rodapé
	c *= mix(1.0, 0.16, smoothstep(572.0, 626.0, pos.y));
	COLOR = vec4(c, 1.0);
	}
}
