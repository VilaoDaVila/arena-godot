# Núcleo em GDScript (Godot 4.x)

Porta fiel do núcleo JS (`../referencia-js/core`, `../referencia-js/config`). O JS é a **referência com testes**; este port é validado
contra vetores gerados por ele.

```
godot/
  project.godot
  config/game_config.gd   balanceamento + combate (espelha config/*.js)
  core/seeded_rng.gd      mulberry32 (mesma sequência do JS)
  core/stats.gd           Stats.compute(points, weapon_bonuses)
  core/progression.gd     Progression (XP, níveis, pontos, níveis 5/10, snapshot)
  core/campaign.gd        Campaign (ordem das 18 batalhas, vitória, morte reinicia o estágio)
  core/battle.gd          Battle (jogador, estamina, arco, estus, ataques do chefe)
  scenes/main.tscn        cena principal (Main + View)
  scripts/main.gd         fluxo (título/jogo/fim), entrada por toque e teclado, eventos -> tremor/mensagens
  scripts/battle_view.gd  desenho: falso 3D, parallax, sprites, telegrafia, HUD (só lê o Battle)
  scripts/menu_ui.gd      botão de pause, painel de pause e tela de atributos (pontos e escolhas dos níveis 5/10)
  scripts/fake_cam.gd     câmera em perspectiva atrás do jogador
  scripts/sprite_sheet.gd folha de sprites (célula, pivô, escala)
  assets/sprites/         PNGs atuais (placeholders; substitua mantendo célula e pivô)
  tests/run_tests.gd      compara o port com tests/golden.json
  tests/shot.gd           joga a cena sozinha e salva capturas (revisão visual)
  tests/golden.json       vetores gerados pelo JS (não editar à mão)
```

## Testar
```
godot --headless --path godot --script res://tests/run_tests.gd
```
Sai com código 0 se tudo bate com o JS.
Campanha: `godot --headless --path . --script res://tests/campaign_tests.gd`

## Jogar
Abra a pasta `godot/` no Godot 4.8 (ou 4.3+) e aperte F5. No computador, o mouse funciona como toque.
- Deslizar para os lados: rolar (A / D) · deslizar para cima: pular (Espaço) · tocar: atirar (W) · deslizar para baixo: estus (Q)

## Trocar a arte
Substitua os PNGs de `assets/sprites/` mantendo o tamanho da célula e o pivô (veja `arena-sprites/LEIA-ME.md` e `scripts/battle_view.gd`, função `_ready`).

## Capturas automáticas
`OUT=/tmp/shots xvfb-run -a godot --path godot --rendering-driver opengl3 --script res://tests/shot.gd`

## Se o balanceamento mudar
1. Altere `config/*.js` e rode `npm test`.
2. Replique a mudança em `godot/config/game_config.gd`.
3. `node tools/gen_golden.js` e rode o teste do Godot.

## Uso na cena (esboço)
```gdscript
var battle := Battle.new(GameConfig.enemy_by_id("s1_boss"), Stats.compute({}, 0))
func _process(dt):
    for e in battle.update(dt):
        match e["type"]:
            "perfect": ...   # som/mensagem
            "playerHit": ... # tremor de tela
# gestos: battle.roll(-1 | 1), battle.jump(), battle.shoot(), battle.drink()
```

## Estado de verificação
- Port da lógica: 224 verificações, 0 falhas contra os vetores do JS (Godot 4.3 headless).
- Cena: executada com renderização real (Mesa/llvmpipe), roteiro completo de 13 capturas sem erros de script.
- Ainda não testada em celular de verdade nem exportada (Android/iOS). Exportar exige instalar os export templates no seu Godot.
- Na primeira execução num projeto novo, rode antes `godot --headless --path godot --import`.
