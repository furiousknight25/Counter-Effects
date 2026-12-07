# Counter-Effects — System Architecture & Codebase Guide

This document describes the architecture of **Counter-Effects** (`Godot 4.7.2`, Mobile renderer) integrated with the **starterCode** OpenGL 4.1 Core `renderlib` pipeline via the `counter_effects_gl` C++ GDExtension.

---

## 1. High-Level Concept & Design Philosophy

**Counter-Effects** is a 2-player PvP rhythm-infused action/roguelike built in **Godot 4.7.2** at a **`1920×1080`** canvas resolution, pairing 2D Godot gameplay physics with an offscreen **3D OpenGL 4.1 Core** subway arena (`1080×1080` square center) and dual empty `420×1080` side HUD baseplates reserved for custom UI work.

### Key Pillars:
1. **1920×1080 Layout with Empty UI Baseplates (`1:1` OpenGL Center):**
   ```text
   |<--- 420 px --->|<---------- 1080 px ---------->|<--- 420 px --->|
   +----------------+-------------------------------+----------------+  0
   |                |                               |                |
   | LeftUIBaseplate|  OpenGL 1080x1080 FBO Output  |RightUIBaseplate|
   |   (420x1080)   |     (1:1 Pixel Mapping)       |   (420x1080)   |
   |  Empty Panel   |  • 3D Subway (subway.obj)     |  Empty Panel   |
   |  reserved for  |  • 3D Enemies (issac.obj)     |  reserved for  |  1080
   |   custom HUD   |  • GPU UV-Mapped 3D Ink       |   custom HUD   |
   |                |  • Godot Players/Ball/Walls   |                |
   +----------------+-------------------------------+----------------+
   0               420                            1500             1920
   ```
   - `ArenaRoot` is positioned at `(420, 0)` inside `GameStateManager`, containing the `1080×1080` `Inking` `TextureRect`, physics levels, players, ball, and targets (`WORLD_SCALE = 4.5`).
   - `UILayer` (`CanvasLayer`, `layer = 10`) holds empty `LeftUIBaseplate` (`x = 0..420`) and `RightUIBaseplate` (`x = 1500..1920`) panels alongside `321Go` and the debug `Skip [.]` button.
2. **Offscreen OpenGL 4.1 Core Rendering & UV Ink Splatting (`renderlib` + `GLRenderBridge`):**
   - `GLRenderBridge` (`godot_bridge`) hosts a hidden offscreen GLFW OpenGL 4.1 Core context (`GLContext`) driving `SubwayRenderer`, streaming `1080×1080` RGBA8 frames back via double-buffered PBO readback into an `ImageTexture`.
   - Player 1 (`White` ink) and Player 2 (`Black` ink) splat into a GPU virtual tile `PaintAtlas` projected onto the 3D subway mesh and 3D `issac.obj` enemies; an explicit `270×270` `ScoreFBO` mask tallies pixel ownership at round end.
   - Falls back cleanly to a `270×270` CPU `Image` canvas if an OpenGL context cannot be initialized.
3. **CoopInput Multi-Device Controls (WASD+Mouse & Controller, No Arrow Keys):**
   - Arrow keys (`keyboard_arrow_keys`) are disabled in `FrameworkControl`, `PlayerSelectScreen`, `CoopInput`, and `PlayerInput`.
   - **WASD + Mouse (`keyboard_wasd`):** `A`/`D` move, `W`/`Space` jump, `Left Mouse Button` (`left_click`) hits, and weapon aim tracks the cursor.
   - **Controller (`controller_1..4`):** Left stick moves, Right stick aims 360° (latching the last non-zero direction), `L2` (`LEFT_TRIGGER`) jumps, and `R2` (`RIGHT_TRIGGER`) hits.
4. **Best-of-5 Match Flow, Catch-Up Shop & Per-Player Upgrades:**
   - First player to **`3`** round wins (`WINS_TO_WIN_MATCH = 3`, `MAX_ROUNDS = 5`) wins the match and transitions to `Final`.
   - After each non-final round, the **round loser** (`PvPManager.shop_turn`) gets to shop inside the zoomed-in 3D train car (`CAM_SHOP_POS`).
   - Player and Ball upgrades affect only the buyer (`upgrade_player` filtered by `target_player_num`, per-player `BallProfile`s indexed by `PvPManager.last_hitter`).

---

## 2. Master System Architecture

```mermaid
flowchart TB
    subgraph Autoloads["Godot Autoload Singletons"]
        Director["Director\n(scripts/director.gd)\nFullscreen F, Restart R, Exit Esc, debug_mode"]
        SignalBus["SignalBus\n(SignalBus/SignalBus.gd)\nDecoupled Event Broker"]
        CoopInput["CoopInput + PlayerInput\n(CoopCode/Framework/Input Handling/)\nWASD+Mouse & Controller 1-4"]
        CamerasNode["Cameras\n(CoopCode/Framework/Splitscreen/Cameras.gd)\nShared Camera2D Accessor"]
        PvPNode["PvPManager\n(Managers/PvPManager.gd)\nBest-of-5 Scores, Loser shop_turn, last_hitter"]
        MusicNode["Music\n(Music/music.gd)\nAdaptive Stems & Beat/Bar Signals"]
        CameraAutoload["Camera\n(scenes/Camera.tscn + scenes/camera_shake.gd)\nSingle Camera2D at (960, 540) + Trauma Shake"]
    end

    subgraph Entry["Lobby & Display (1920x1080)"]
        FC["FrameworkControl\n(framework_control.gd)\nallow_arrow_keys = false"]
        PSS["PlayerSelectScreen\n(player_select_screen.gd)\nLobby Join Cards & Cursors"]
    end

    subgraph Arena["GameStateManager Arena (ArenaRoot at 420, 0 -> 1080x1080)"]
        GSM["GameStateManager (Game2D)\n(Managers/GameStateManager.gd)\nScene Flow & Debug Skip (.)"]
        P1["Player 1 (scripts/player.gd)\nLayer 3, White Ink"]
        P2["Player 2 (scripts/player.gd)\nLayer 3, Recolor Shader, Black Ink"]
        BallNode["Ball (scripts/ball.gd)\nPer-Player BallProfiles, Layer 2"]
        EnemyNode["Enemy (Enemy/enemy.gd)\nSynced 3D issac.obj Transform & Hurt Flash"]
        InkingNode["Inking (Inking/inking.gd)\n1080x1080 TextureRect / 270x270 Fallback"]
        LevelNode["Active Level (Levels/level.gd)\nTutorial, Level_1..6, Shop, Final"]
        DoorNode["Door (Levels/Door/door.gd)"]
        ShopItems["UpgradeItem (Upgrades/Scripts/upgrade_item.gd)\nRestricted to PvPManager.shop_turn"]
    end

    subgraph HUD["UILayer (1920x1080, layer = 10)"]
        LeftBP["LeftUIBaseplate (420x1080 Empty Panel)"]
        RightBP["RightUIBaseplate (420x1080 Empty Panel)"]
        SkipBtn["DebugSkipButton ('Skip [.]', FOCUS_NONE)"]
        TimerNode["EndGameTimer (TillEndGameTimer/end_game_timer.gd)"]
        CountdownNode["321Go (321Go/321Go.gd)"]
    end

    subgraph NativeGL["starterCode GDExtension (bin/libcounter_effects_gl.so)"]
        Bridge["GLRenderBridge\n(godot_bridge/src/GLRenderBridge.cpp)"]
        Ctx["renderlib::GLContext\nHidden GLFW 4.1 Core Context"]
        Renderer["renderlib::SubwayRenderer\nDepth -> UV Splat -> Lit -> ScoreFBO + PBO"]
    end

    FC --> PSS
    FC --> GSM
    GSM --> P1
    GSM --> P2
    GSM --> BallNode
    GSM --> EnemyNode
    GSM --> InkingNode
    GSM --> LevelNode
    GSM --> HUD
    CameraAutoload -->|Renders 1920x1080 + Shakes| GSM
    InkingNode -->|Forwards Shake, Camera, Splats, Enemies| Bridge
    Bridge --> Ctx
    Bridge --> Renderer
    Renderer -->|Async Double-Buffered PBO RGBA8| InkingNode
    EnemyNode -->|upsert_gl_enemy / remove_gl_enemy| InkingNode
    SignalBus <--> GSM
    SignalBus <--> BallNode
    SignalBus <--> DoorNode
    SignalBus <--> ShopItems
    CoopInput --> P1
    CoopInput --> P2
    MusicNode -->|Beat/Bar Events| CountdownNode
```

---

## 3. Subsystem Breakdown

### 3.1. Autoload Singletons
Configured in [project.godot](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/project.godot):

| Singleton | Script Path | Responsibility |
|---|---|---|
| **`Director`** | [scripts/director.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/scripts/director.gd) | Global shortcuts (`F` fullscreen, `R` restart resetting `PvPManager` + `CoopInput`, `Esc` quit) and `debug_mode` flag (`true` by default). |
| **`Camera`** | [scenes/camera_shake.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/scenes/camera_shake.gd) | Single global `Camera2D` (`scenes/Camera.tscn`) centered at `(960, 540)` with elastic spring + noise shake (`max_offset = (22, 22)`). |
| **`SignalBus`** | [SignalBus/SignalBus.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/SignalBus/SignalBus.gd) | Publish-subscribe signals incl. `switch_scene`, `reset_ink`, `ball_hit_by_player(player_num)`, `round_ended(winner)`, `score_updated`, and `match_ended(winner)`. |
| **`Music`** | [Music/music.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/Music/music.gd) | Adaptive music stems (`openyourmind`, `shop`, `glob`) and beat/bar signals (`current_beat`, `current_bar`, `current_four_bar`). |
| **`CoopInput`** | [CoopCode/Framework/Input Handling/CoopInput.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/CoopCode/Framework/Input%20Handling/CoopInput.gd) | Maps `keyboard_wasd` (WASD + Mouse) and `controller_1..4` to `P1`–`P4` `PlayerInput` instances; provides `ensure_default_assignments()` for standalone debug runs. |
| **`Cameras`** | [CoopCode/Framework/Splitscreen/Cameras.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/CoopCode/Framework/Splitscreen/Cameras.gd) | Shared camera compatibility accessor pointing `P1`–`P4` to `/root/Camera`. |
| **`PvPManager`** | [Managers/PvPManager.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/Managers/PvPManager.gd) | Best-of-5 scoring (`WINS_TO_WIN_MATCH = 3`, `MAX_ROUNDS = 5`), ink ownership helpers, `last_hitter`, and loser `shop_turn`. |

---

### 3.2. Display, Lobby & Input Routing
Located in `CoopCode/Framework/`.

- **Entry Flow ([framework_control.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/CoopCode/Framework/Splitscreen/framework_control.gd)):** Launches [player_select_screen.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/CoopCode/Framework/Player%20Select%20Screen/player_select_screen.gd) inside the `1920×1080` viewport with `allow_arrow_keys = false`, then replaces it with [game_state_manager.tscn](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/Managers/game_state_manager.tscn) via `start_game(...)`.
- **PlayerInput Abstraction ([PlayerInput.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/CoopCode/Framework/Input%20Handling/PlayerInput.gd)):**
  - `ACCEPTED_INPUT_NAMES`: `"keyboard_wasd"`, `"controller_1"`..`"controller_4"`.
  - Exposes `get_move_x()`, `get_aim_direction(origin_global_pos, canvas_mouse_global_pos, fallback_dir)`, `JUMP`, `HIT`, and `interact_hint` (`"LMB"` vs `"RT"`).
  - Running `game_state_manager.tscn` directly calls `CoopInput.ensure_default_assignments()` (`P1 = keyboard_wasd`, `P2 = controller_1`) and spawns 2 players automatically.

---

### 3.3. Player Combat & Per-Player Ball Profiles
Located in [scripts/player.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/scripts/player.gd) and [scripts/ball.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/scripts/ball.gd).

```mermaid
sequenceDiagram
    autonumber
    actor P as Player (P1 WASD+Mouse / P2 Controller)
    participant Ctrl as player.gd
    participant PI as PlayerInput (CoopInput)
    participant Area as Weapon (Area2D)
    participant Ball as ball.gd
    participant Ink as Inking.gd
    participant GL as GLRenderBridge

    P->>Ctrl: Move & Aim inside _physics_process(delta)
    Ctrl->>PI: get_move_x() & get_aim_direction()
    P->>Ctrl: Press HIT (LMB or R2)
    Ctrl->>Ctrl: Rotate weapon to aim_dir, recoil (-aim_dir * 120 * 4.5)
    Ctrl->>Area: Check weapon.get_overlapping_bodies()
    alt Ball in weapon hitbox
        Ctrl->>Ball: PvPManager.register_hit(player_number) & hit_ball(dir, 0.1)
        Ball->>Ball: Apply P1/P2 BallProfile (scale, strength >= 18.0, pattern, trail)
        Ball->>Ink: splat_ball / splat_ball_line (1080x1080 arena coords)
        Ink->>GL: splat_ink(pos_1080, radius_px, is_white)
    end
```

- **Physics Scaling (`WORLD_SCALE = 4.5`):** `Player`, `Ball`, `Enemy`, and arena scenes run natively inside the `1080×1080` coordinate space (`speed = 675`, `jump_strength = 675`, `gravity = 980 * 4.5`, `LINEAR_SPEED_RATE = 48 * 4.5`, `MIN_STRENGTH = 18.0`).
- **Per-Player Abilities:**
  - `upgrade_player(upgrade, target_player_num)` only mutates the matching buyer (`player_number == target_player_num`).
  - `Ball` maintains separate `BallProfile` instances for P1 and P2 in `_player_profiles`, swapping active `scale`, `strength`, `linear_speed_increase`, `ink_pattern`, and `has_trail` when `hit_ball()` resolves `PvPManager.last_hitter`.

---

### 3.4. OpenGL 4.1 `renderlib` & `GLRenderBridge` GDExtension
Located in [starterCode/renderlib/](file:///home/collector25061/Documents/GitHub/starterCode/renderlib) and [starterCode/godot_bridge/](file:///home/collector25061/Documents/GitHub/starterCode/godot_bridge).

- **Extension Build ([CMakeLists.txt](file:///home/collector25061/Documents/GitHub/starterCode/CMakeLists.txt), [godot_bridge/CMakeLists.txt](file:///home/collector25061/Documents/GitHub/starterCode/godot_bridge/CMakeLists.txt)):**
  - Fetches `godot-cpp` (`godot-4.5-stable`) via CMake `FetchContent` (gated behind `BUILD_GODOT_BRIDGE=ON`) and links statically against `renderlib`, `cs4212-util`, `GLEW`, `glfw`, `OpenGL::GL`, `PNG`, and `ZLIB` into [libcounter_effects_gl.so](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/bin/libcounter_effects_gl.so).
  - Loaded by Godot `4.7.2` via [counter_effects_gl.gdextension](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/bin/counter_effects_gl.gdextension).
- **RAII & GPU Resource Layout ([GLHandles.hpp](file:///home/collector25061/Documents/GitHub/starterCode/renderlib/include/renderlib/GLHandles.hpp), [SceneAssets.hpp](file:///home/collector25061/Documents/GitHub/starterCode/renderlib/include/renderlib/SceneAssets.hpp)):**
  - Move-only OpenGL RAII wrappers (`GLBuffer`, `GLVertexArray`, `GLTexture`, `GLFramebuffer`, `GLRenderbuffer`, `ShaderProgram`).
  - `parseObjWithObjects()` splits [subway.obj](file:///home/collector25061/Documents/GitHub/starterCode/OpenGL/subway.obj) by `o <object_name>` into **40 indexed `SubMeshDef` slices** inside one packed static `VAO + VBO + EBO` (`Vertex` = 32 bytes: `vec3 position`, `vec3 normal`, `vec2 texCoord`), preserving Blender `.mtl` `-s` UV scale multipliers.
  - Enemy archetypes (e.g., [issac.obj](file:///home/collector25061/Documents/GitHub/starterCode/issac.obj), `scale = 1.8`) upload into shared indexed `SceneMeshGPU` buffers in `m_enemyArchetypes`.
- **Three `std140` Uniform Buffer Objects ([SubwayRenderer.hpp](file:///home/collector25061/Documents/GitHub/starterCode/renderlib/include/renderlib/SubwayRenderer.hpp)):**
  - **Binding `0` (`FrameUBO`):** `view`, `proj`, `eyePosWorld`, `viewport`, `time`.
  - **Binding `1` (`LightUBO`):** `ambientColor`, `lightCount`, and up to `8` point lights (`PointLightGPU`).
  - **Binding `2` (`SplatBatchUBO`):** `splatCount` and up to `64` queued splats (`vec4(screenX, screenY, radiusPx, owner)`).
- **Virtual Tile `PaintAtlas` ([PaintAtlas.hpp](file:///home/collector25061/Documents/GitHub/starterCode/renderlib/include/renderlib/PaintAtlas.hpp)):**
  - Packs every paintable subway object and dynamic enemy slot into an isolated `[0..1]` UV grid tile (`256×256` px/tile; initialized at 49 slots and resized to `>= maxObjectSlot + 1 + 12`, forming an `8×8` `2048×2048` `GL_RGBA8` FBO for the 40-object subway scene) so per-object Blender UVs never bleed.
- **4-Pass Frame Pipeline & Async PBO Readback:**
  1. **Pass 1 (`depth_prepass.*`):** Depth-only pass into `1080×1080` `m_sceneDepthTex`.
  2. **Pass 2 (`uv_splat.*`):** Screen-AABB-culled splat projection rasterizing affected UV tiles into `PaintAtlasFBO` with depth occlusion comparison against `m_sceneDepthTex`.
  3. **Pass 3 (`subway_lit.*`):** Blinn-Phong `GL_EQUAL` depth-tested lit pass compositing surface albedo, `PaintAtlas` White/Black ink, and enemy `hurtFlash` into `m_sceneColorTex`.
  4. **Pass 4 (`score_mask.*`, on demand at round end):** Renders an unlit `270×270` ownership mask (`1.0` = White/P1, `0.0` = Black/P2, `0.5` = Neutral) into `m_scoreFbo` and counts P1 vs P2 pixels (`computeInkCounts()`).
  - **Async Readback (`PBOReadback.cpp`):** Double-buffered `GL_PIXEL_PACK_BUFFER` copies `1080×1080` RGBA8 output into `GLRenderBridge`, updating a reusable `Image` (`get_image()`) and `ImageTexture` (`get_texture()`).
- **Standalone Debug Viewer ([OpenGL/subwayDebug.cpp](file:///home/collector25061/Documents/GitHub/starterCode/OpenGL/subwayDebug.cpp)):**
  - Standalone `subwayDebug` executable sharing the exact `SubwayRenderer` class for visual inspection, interactive painting, camera preset cycling (`Station` / `Train Zoom` / `FreeCam`), RenderTarget views (`1–4`), offscreen dumps (`--dump-frame`, `--dump-score`), and `qrenderdoc` capture.

---

### 3.5. Arena Flow, Shop Camera & Debug Skip
Located in [Managers/GameStateManager.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/Managers/GameStateManager.gd) and [Inking/inking.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/Inking/inking.gd).

- **Orthographic Camera Modes & Door Visibility:** `SubwayRenderer` renders orthogonally by default (`m_orthographic = true`, `glm::ortho`). Entering `"shop"` lerps `GLRenderBridge` camera to `CAM_SHOP_POS` (`Vector3(-7.7, -1.55, -2.0)`, `CAM_SHOP_FOV = 64.0`); returning to `"next_level"` restores `CAM_ARENA_POS` (`Vector3(5.2, 0.10, 0.06)`, `CAM_ARENA_FOV = 32.0`, ortho half-height `~3.92`) and alternates `doorl` visibility via `configure_level_objects(level_idx)`.
- **Round Timers & Match Termination:** `level_dif_time = [50, 40, 30, 20, 20]`. When `PvPManager.is_match_over()` becomes true, `"shop"` or `"next_level"` transitions route directly to `"final"` and emit `SignalBus.match_ended`.
- **Debug Skip Phase (`.` Key or `Skip [.]` Button):** Pressing `.` (`debug_skip` input action in `project.godot`) or clicking `UILayer/DebugSkipButton` invokes `GameStateManager.debug_skip_phase()` when `Director.debug_mode == true`: resets `EndGameTimer` and immediately runs `Inking.debug_skip_round_evaluation()` when in a level (scoring into `PvPManager` and moving to `Shop`/`Final`), or advances `"next_level"` when in `Shop`.

---

## 4. Building, Tests & Measured Performance

### Build & C++ Tests (`starterCode`)
```bash
cmake --preset default -B buildVCPkg
cmake --build buildVCPkg --target subwayDebug counter_effects_gl utest_renderlib -j$(nproc)
ctest --test-dir buildVCPkg -R "ModelOBJ|parseObjWithObjects|SubwayRenderer" --output-on-failure
```
- `utest_renderlib`: 25 assertions across 3 test cases (`ModelOBJ` negative bounds, `subway.obj` 40-object/UV-scale parsing, offscreen `SubwayRenderer` render + ink splat + `ScoreFBO` tally).
- `subwayDebug` offscreen check (`--dump-frame` / `--dump-score`): renders 40 objects + `issac.obj` (`White: 1485 | Black: 827`). *(Note: 3 pre-existing coursework tests in `utest_sphere` / `Simple Failure` fail upstream and are unrelated to `renderlib`.)*

### Godot Verification & Vulkan Profiling (`new-game-project`)
```bash
# Headless boot smoke test (3s)
/home/collector25061/SalvagedScrap/Godot_v4.7.2-stable_linux.x86_64 --headless --path /home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/ --quit-after 180

# Verification suites
/home/collector25061/SalvagedScrap/Godot_v4.7.2-stable_linux.x86_64 --headless --fixed-fps 60 --path /home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/ --script /home/collector25061/.gemini/antigravity-cli/brain/f6c1e53d-556b-4160-bc38-850fa914f48c/scratch/verify_phase2.gd
/home/collector25061/SalvagedScrap/Godot_v4.7.2-stable_linux.x86_64 --path /home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/ --script /home/collector25061/.gemini/antigravity-cli/brain/f6c1e53d-556b-4160-bc38-850fa914f48c/scratch/verify_phase3.gd
/home/collector25061/SalvagedScrap/Godot_v4.7.2-stable_linux.x86_64 --headless --fixed-fps 60 --path /home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/ --script /home/collector25061/.gemini/antigravity-cli/brain/f6c1e53d-556b-4160-bc38-850fa914f48c/scratch/verify_debug_skip.gd
```
- **Measured PBO Profiling (`AMD Radeon Graphics (RADV RENOIR)`, Vulkan Forward Mobile, 180 frames with 4 3D `issac.obj` enemies and active ink splats):**
  - Avg `GLRenderBridge.render_frame()` (GL + async PBO readback + `ImageTexture.update()`): **`9.56 ms`** (`p95: 15.65 ms`, ~`105 FPS` headroom).
  - Total Godot frame time: **`16.67 ms`** avg (`p95: 20.02 ms`, locked **`60.0 FPS`** Vsync).

---

## 5. Source File Directory

### Godot Project (`Counter-Effects/new-game-project/`)
| Path | Description |
|---|---|
| [project.godot](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/project.godot) | `1920×1080` viewport (`canvas_items`, `Mobile`), physics layers, `debug_skip` (`.`), autoloads |
| [bin/counter_effects_gl.gdextension](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/bin/counter_effects_gl.gdextension) | GDExtension manifest loading `bin/libcounter_effects_gl.so` (`compatibility_minimum = "4.5"`) |
| [CoopCode/Framework/Splitscreen/framework_control.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/CoopCode/Framework/Splitscreen/framework_control.gd) | Root flow (`PlayerSelectScreen -> GameStateManager`), `allow_arrow_keys = false` |
| [CoopCode/Framework/Player Select Screen/player_select_screen.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/CoopCode/Framework/Player%20Select%20Screen/player_select_screen.gd) | Lobby join screen centered for `1920×1080` |
| [CoopCode/Framework/Input Handling/CoopInput.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/CoopCode/Framework/Input%20Handling/CoopInput.gd) | `keyboard_wasd` + `controller_1..4` input actions + `ensure_default_assignments()` |
| [CoopCode/Framework/Input Handling/PlayerInput.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/CoopCode/Framework/Input%20Handling/PlayerInput.gd) | Per-player `get_move_x()`, `get_aim_direction()`, `JUMP`, `HIT`, `interact_hint` |
| [Managers/GameStateManager.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/Managers/GameStateManager.gd) | `ArenaRoot` (`420, 0`), empty side UI baseplates, Best-of-5 flow, camera transitions, `debug_skip_phase()` |
| [Managers/PvPManager.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/Managers/PvPManager.gd) | Best-of-5 match rules (`WINS_TO_WIN_MATCH = 3`), ink roles, loser `shop_turn` |
| [Managers/transition_manager.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/Managers/transition_manager.gd) | `1080px` tween transitions between arena levels & shop |
| [Inking/inking.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/Inking/inking.gd) | `GLRenderBridge` driver (`1080×1080` FBO output, camera lerp, shake, ink splats, `ScoreFBO` tally, 2D fallback) |
| [Enemy/enemy.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/Enemy/enemy.gd) | `WORLD_SCALE = 4.5` AI + 3D `issac.obj` `GLRenderBridge` sync & hurt flash |
| [scripts/player.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/scripts/player.gd) | `CoopInput`-driven movement/aiming, `_physics_process`, buyer-only `upgrade_player` |
| [scripts/ball.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/scripts/ball.gd) | `WORLD_SCALE = 4.5` physics + per-player `BallProfile` upgrades |
| [scripts/director.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/scripts/director.gd) | `debug_mode`, `exit`, `fullscreen`, `restart` (resetting `PvPManager` & `CoopInput`) |
| [Levels/Shop/shop.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/Levels/Shop/shop.gd) | Non-repeating per-player shop stock generation |
| [Upgrades/Scripts/upgrade_item.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/Upgrades/Scripts/upgrade_item.gd) | Loser-only (`PvPManager.shop_turn`) purchase interaction & prompts |
| [scenes/camera_shake.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/scenes/camera_shake.gd) | Global `Camera2D` (`960, 540`) spring + trauma shake forwarded to OpenGL camera |
| [SignalBus/SignalBus.gd](file:///home/collector25061/Documents/GitHub/Counter-Effects/new-game-project/SignalBus/SignalBus.gd) | Centralized signals incl. `score_updated` and `match_ended` for side UI HUD scripts |

### OpenGL Renderer & GDExtension (`starterCode/`)
| Path | Description |
|---|---|
| [CMakeLists.txt](file:///home/collector25061/Documents/GitHub/starterCode/CMakeLists.txt) | Top-level CMake (`renderlib`, `utest_renderlib`, `BUILD_GODOT_BRIDGE` option) |
| [godot_bridge/CMakeLists.txt](file:///home/collector25061/Documents/GitHub/starterCode/godot_bridge/CMakeLists.txt) | `FetchContent` (`godot-cpp` `godot-4.5-stable`) building `counter_effects_gl` |
| [godot_bridge/include/GLRenderBridge.hpp](file:///home/collector25061/Documents/GitHub/starterCode/godot_bridge/include/GLRenderBridge.hpp) | Godot `Node` class binding OpenGL renderer, camera, splats, enemies, objects, and PBO `ImageTexture` |
| [godot_bridge/src/GLRenderBridge.cpp](file:///home/collector25061/Documents/GitHub/starterCode/godot_bridge/src/GLRenderBridge.cpp) | Bridge implementation (`init_renderer`, `render_frame`, `get_image`, `splat_ink`, `get_ink_counts`) |
| [renderlib/include/renderlib/GLHandles.hpp](file:///home/collector25061/Documents/GitHub/starterCode/renderlib/include/renderlib/GLHandles.hpp) | Move-only OpenGL RAII handle wrappers |
| [renderlib/include/renderlib/SceneAssets.hpp](file:///home/collector25061/Documents/GitHub/starterCode/renderlib/include/renderlib/SceneAssets.hpp) | 32-byte `Vertex`, `parseObjWithObjects`, `.mtl` UV scale support, `SceneMeshGPU` |
| [renderlib/include/renderlib/PaintAtlas.hpp](file:///home/collector25061/Documents/GitHub/starterCode/renderlib/include/renderlib/PaintAtlas.hpp) | Virtual tile FBO (`256×256` px/slot) isolating per-object `[0..1]` UVs |
| [renderlib/include/renderlib/SubwayRenderer.hpp](file:///home/collector25061/Documents/GitHub/starterCode/renderlib/include/renderlib/SubwayRenderer.hpp) | 3-pass renderer + `270×270` `ScoreFBO` + `FrameUBO`/`LightUBO`/`SplatBatchUBO` |
| [renderlib/src/GLContext.cpp](file:///home/collector25061/Documents/GitHub/starterCode/renderlib/src/GLContext.cpp) | Offscreen / debug GLFW OpenGL 4.1 Core context (`swapInterval(0)` offscreen) |
| [renderlib/src/PBOReadback.cpp](file:///home/collector25061/Documents/GitHub/starterCode/renderlib/src/PBOReadback.cpp) | Double-buffered `GL_PIXEL_PACK_BUFFER` readback |
| [renderlib/shaders/](file:///home/collector25061/Documents/GitHub/starterCode/renderlib/shaders) | `depth_prepass.*`, `uv_splat.*`, `subway_lit.*`, `score_mask.*`, `debug_quad.*` |
| [OpenGL/subwayDebug.cpp](file:///home/collector25061/Documents/GitHub/starterCode/OpenGL/subwayDebug.cpp) | Standalone `1080×1080` OpenGL viewer/debugger & `--dump-frame`/`--dump-score` tool |
| [utests/utest_renderlib.cpp](file:///home/collector25061/Documents/GitHub/starterCode/utests/utest_renderlib.cpp) | Catch2 tests for `ModelOBJ::bounds()`, `subway.obj` groups, and `SubwayRenderer` |
