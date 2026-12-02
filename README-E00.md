# Onça do Igarapé — TDE2

Projeto Godot 4.7.2 · pixel art 640×360 · PC (Windows/Linux/macOS)

## Etapa atual: E00 — Fundação

### Como abrir
1. Godot 4.7.2 → **Import**
2. Selecione `project.godot` nesta pasta
3. Abra o projeto e aperte **F5**

Se pedir para baixar export templates, pode ignorar por enquanto — só serão necessárias na E11.

### O que você deve ver
Uma janela de 640×360 (exibida em 1280×720) com seis faixas horizontais de cor:
azul-noite, água profunda, folha nova, âmbar, marfim e coral, na ordem do projeto.
No canto superior esquerdo, a etiqueta `E00 · 640x360 · Nearest`.

No painel **Saída** do Godot devem aparecer duas linhas:
```
[E00] Resolucao do viewport: (640, 360)
[E00] Filtro de textura padrao: 0
```
O `0` é o Nearest. Se aparecer `1`, o filtro está em linear e a pixel art vai borrar.

### O que testar (e me responder)
- [ ] O projeto abre sem erro no console?
- [ ] A janela tem proporção 16:9 e as faixas ocupam a tela inteira?
- [ ] As bordas entre as faixas são duras, sem degradê?
- [ ] Ao redimensionar a janela, a imagem mantém a proporção (com barras pretas se necessário)?

### O que esta etapa NÃO tem
Não tem personagem, câmera, cenário nem movimento. É só a fundação: resolução,
filtro, paleta e as 11 ações de input. Tudo isso é deliberado — se a fundação estiver
errada, todo o resto sai errado.

### Configurações já aplicadas (extraídas do TDE1)
| Item | Valor | Seção do documento |
|---|---|---|
| Resolução interna | 640×360 | 4 (wireframes) |
| Stretch mode | Viewport | 6.4 |
| Aspect | Keep | 6.4 |
| Filtro padrão | Nearest (0) | 6.4 |
| Renderizador | GL Compatibility | — |
| Gravidade 2D | 0.0 | top-down |
| Cor de fundo | #101D24 | 3.2 |

### Ações de input criadas
`move_up`, `move_down`, `move_left`, `move_right`, `quick_attack`, `charged_attack`,
`dodge_roll`, `toggle_camouflage`, `interact`, `toggle_skills`, `ui_cancel`

Mapeamento: WASD + setas para movimento, clique esquerdo rápido, clique direito carregado,
Espaço para esquiva, Shift para camuflagem, E para interagir, Tab para habilidades, Esc para cancelar.

### Camadas de física nomeadas
1 terreno · 2 água · 3 player · 4 inimigo · 5 interativo · 6 área de perigo

### Estrutura de pastas
```
scenes/     cenas do jogo
scenes/actors/  player, inimigos, chefes
scripts/    código
scripts/debug/  auxiliares de teste (não vão para o build final)
assets/     sprites, tiles, áudio
assets/sprites/ assets/tiles/ assets/audio/ assets/ui/
```
