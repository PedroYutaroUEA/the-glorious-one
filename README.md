# The Glorious One

> **Plataforma 2D atmosférico de mistério, exploração e combate sistêmico em estética 8-bit**, desenvolvido em **Godot Engine 4.7.2** para a disciplina *Tópicos Especiais em Computação II* (**UEA — EST**).

- **Página do Projeto & Jogar Online (Web):** https://pedroyutarouea.github.io/the-glorious-one/
- **Build Web Direto:** https://pedroyutarouea.github.io/the-glorious-one/play/index.html
- **Download Windows Desktop:** [GitHub Releases](https://github.com/PedroYutaroUEA/the-glorious-one/releases)

---

## Sobre o Jogo

Despertado em uma cápsula isolada no subterrâneo de **Alpha-5**, você controla a **Unidade Meowl #07** sob a orientação remota do sistema **GUIA_OS**. Sua diretriz oficial é emergir até a superfície, proteger seu chassi contra água e chuva ácida, e normalizar as criaturas locais com o **Pulso de Correção**.

Ao cair da noite, porém, o sinal oscila e vestígios enterrados — ruínas bloqueadas, relíquias esquecidas, cartuchos cifrados e terminais fora da rede — colocam em dúvida a narrativa oficial, conduzindo a **3 finais canônicos** distintos conforme suas escolhas e descobertas.

### Destaques
- **18 salas interconectadas** em 3 estratos (Subterrâneo, Superfície/Ruínas e Bunker/Núcleo), combinando salas artesanais e **geração procedural determinística** (`SurfaceGenerator`, `CaveGenerator`, `RuinsGenerator`).
- **Ciclo dinâmico Dia/Noite & Clima:** chuva condicional em áreas abertas, goteiras de teto telegrafadas (`WaterDripHazard`), poças d'água com contenção física e interferência noturna no sinal do Guia.
- **Ecossistema & Combate:** **36 habitantes** distribuídos pelo poço, superfície e ruínas (`MobMedium` e `MobSmall`), sentinelas laser fixas e rastreadoras (`LaserSentry` / `TrackingLaserSentry`) e confronto físico contra a interface do próprio Guia.
- **Narrativa Ambiental & Inspeção `[I]`:** 4 relíquias visuais em pixel art 8-bit, 4 fragmentos de memória, 2 cartuchos de dados (`REG-A5 // BIO-01` e `REG-A5 // ARQ-02`) e terminais CRT diegéticos.
- **Áudio 8-bit 100% Autoral:** 28 arquivos `.wav` sintetizados deterministicamente via script (`Master` e `SFX`).

---

## Controles

| Tecla / Botão | Ação |
| :--- | :--- |
| `A` / `D` ou `←` / `→` | Mover para esquerda e direita |
| `Shift` | Corrida (*Sprint*, consome estamina) |
| `Espaço`, `W` ou `↑` | Pular (altura variável, *coyote time* e *jump buffering*) |
| `E` | Interagir (coletar itens, alavancas, portas, escotilhas, placas, terminais) |
| `F` ou `Clique Esquerdo (LMB)` | Disparar **Pulso de Correção** (custa energia; trava `3s` ao sofrer dano) |
| `X` | Alternar item selecionado na fila circular (`N + 1`, incluindo *"Mãos Livres"*) |
| `I` | Inspecionar item selecionado |
| `G` | Soltar item selecionado no cenário (persistido no save) |
| `Q` | Questionar o `GUIA_OS` (quando o sinal está ativo) |
| `Esc` | Menu de pausa / Configurações (`Master` / `SFX`) / Fechar terminais |
| `F3` | Alternar overlay técnico de telemetria |

---

## Como Jogar / Executar

### 1. Navegador (Web / GitHub Pages)
Acesse **[pedroyutarouea.github.io/the-glorious-one](https://pedroyutarouea.github.io/the-glorious-one/)** e clique em **Jogar no Navegador (Web)** (compatível com Chrome, Firefox e Edge com WebGL2). O progresso é salvo localmente no navegador (`user://savegame.json` e `user://settings.cfg`).

### 2. Windows Desktop (Executável)
1. Baixe o `.zip` mais recente na aba **[Releases](https://github.com/PedroYutaroUEA/the-glorious-one/releases)**.
2. Extraia os arquivos e execute `ProtocoloAlpha5.exe` (Windows 10/11 64-bit).

### 3. Pelo Código-Fonte (Godot Editor)
1. Clone o repositório:
   ```bash
   git clone https://github.com/PedroYutaroUEA/the-glorious-one.git
   ```
2. Abra `project.godot` no **Godot Engine 4.7.2+** e pressione `F5`.

---

## Arquitetura & Especificações Técnicas

- **Engine:** Godot Engine 4.7.2 (GDScript estritamente tipado, exclusivamente `TileMapLayer`)
- **Resolução & Render:** `1280×720` (`canvas_items`, `keep`, filtro `Nearest`, renderer `gl_compatibility` na Web)
- **Autoloads:** `GameState`, `TimeManager`, `GuideManager`, `SaveManager`, `LoadingScreen`
- **Persistência:** `user://savegame.json` (`schema_version = 1`, escrita atômica `.tmp` → rename) e `user://settings.cfg`
- **Validação Automatizada:** 6 suítes headless cobrindo parallax/água (`validate_block_2_2`), HUD/bossfight (`validate_block_2_6`), geração procedural (`validate_procgen`), save/load e menus (`validate_block_3_5`), campanha e 3 finais (`validate_block_4`), e áudio/export/site (`validate_block_5`).

---

## Créditos & Referências

### Créditos Acadêmicos
- **Instituição:** Universidade do Estado do Amazonas (UEA) — Escola Superior de Tecnologia (EST)
- **Disciplina:** Tópicos Especiais em Computação II (Atividade Final)
- **Autor:** [Pedro Yutaro](https://github.com/PedroYutaroUEA)
- **Docente Responsável:** Prof. Jucimar

### Fontes & Referências de Arte
- **Personagem Jogador (Meowl):** [Redbean — Meowl (`meowl-daajetzmcmjv`)](https://www.redbean.ai/characters/meowl-daajetzmcmjv)
- **Tileset Subterrâneo (`8x8 F24 Tileset`):** [0x72 (Robert)](https://0x72.itch.io/8x8-f24-tileset) — Licença CC0 1.0 Universal
- **Tileset Gray-Brown (`Game Tileset`):** [Askariot (Ihor)](https://askariot.itch.io/game-tileset)
- **Foreground Tilesets (`Celeste`):** Maddy Makes Games / Extremely OK Games — [The Spriters Resource (envio por PlayMakeReview)](https://www.spriters-resource.com/pc_computer/celeste/asset/267992/)
- **Composição Parallax & Iluminação 2D:** [Sandro Maglione — Pixel Art Platformer Level Design](https://vmfiooakcvcmnormoutn.supabase.co/storage/v1/object/public/sandromaglione-com/blog-images/pixel-art-background-foreground-light-effect)
- **Áudio & SFX:** 28 arquivos `.wav` 8-bit 100% autorais sintetizados para o projeto (`tools/generate_block_5_audio.gd`)
