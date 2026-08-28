# InteriorPres

**A real-time interior architectural walkthrough built in Unreal Engine 5.8 — fully dynamic Lumen lighting, hardware ray-traced reflections, and swappable furnishing sets, running at a locked 30 fps on a 4 GB laptop GPU.**

![Engine](https://img.shields.io/badge/Unreal_Engine-5.8-0E1128?logo=unrealengine&logoColor=white)
![Renderer](https://img.shields.io/badge/Renderer-Lumen_HWRT_%2B_Nanite_%2B_Substrate-1f6feb)
![API](https://img.shields.io/badge/API-DirectX_12_SM6-107c10)
![Target](https://img.shields.io/badge/Target-1080p_%40_locked_30fps-orange)
![VRAM](https://img.shields.io/badge/VRAM_budget-4_GB-red)
![Scripting](https://img.shields.io/badge/Scripting-Blueprint_only-9d4edd)

> **This is a showcase repository.** It contains no project sources — no `.uproject`, no `Content/`, no `.uasset` files, and no Blueprint graphs. What is here is a written account of how the project is put together, alongside screenshots and walkthrough GIFs of the running build.

---

## Gallery

![Hero — living room](media/screenshots/01-hero-living-room.jpg)

<table>
  <tr>
    <td width="50%"><img src="media/screenshots/06-kitchen-wide.jpg" alt="Kitchen"></td>
    <td width="50%"><img src="media/screenshots/08-dining-wide.jpg" alt="Dining room"></td>
  </tr>
  <tr>
    <td align="center"><sub>Kitchen</sub></td>
    <td align="center"><sub>Dining room</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="media/screenshots/12-lighting-golden-hour.jpg" alt="Golden hour"></td>
    <td width="50%"><img src="media/screenshots/13-lighting-night.jpg" alt="Night, practical lights"></td>
  </tr>
  <tr>
    <td align="center"><sub>Golden hour — sun near the horizon, colour temperature warming toward 1800 K</sub></td>
    <td align="center"><sub>Night — the same room lit only by its practicals</sub></td>
  </tr>
</table>

<sub>The full shot list lives in [`media/README.md`](media/README.md).</sub>

---

## What it is

InteriorPres is a presentation piece, not a game. You are dropped at the front door of a small single-storey home and walk through it in first person. There is no objective, no HUD clutter and no fail state — the interaction that exists is there to let a viewer *inspect* the space:

- open doors and move between rooms,
- swap each room between three complete furnishing alternatives,
- take manual control of the interior lighting,
- and watch the whole interior re-light as the sun moves through a day/night cycle.

Everything is lit dynamically at runtime. There is not a single baked lightmap in the project — `r.AllowStaticLighting` is `False`, so relighting the scene from a Blueprint is free of any precompute step.

---

## Feature walkthrough

### Three rooms, three furnishing sets each

![Swapping living-room furnishing sets](media/gifs/room-alternatives-living.gif)

The kitchen, living room and dining room are each a subclass of a common `BP_SwitchableRoom` actor and each carries three fully dressed alternatives. Selecting one from the on-screen picker swaps the entire room's contents in place.

The alternatives are **pre-merged static meshes** (`SM_Kitchen_Merged_1..3`, `SM_Living_Merged_1..3`, `SM_Dining_Merged_1..3`) rather than loose prop hierarchies. Merging at author time collapses each furnishing set into one draw-call cluster, which matters a great deal on the target GPU — see [Performance](docs/performance.md). Each option is presented in the picker with its own rendered thumbnail.

### Interactive lighting control

![Light controller](media/gifs/light-controller.gif)

Walking into a lighting trigger volume raises a **Press L** prompt. Accepting it opens a light controller panel that hands the viewer direct control over the room's practicals. Because the scene is fully dynamic with Lumen GI, changing a light does not just change the light — the bounce, the colour cast on the ceiling and the reflections in the glass and metal all resolve in the same frame.

### Day/night cycle

![Day/night cycle](media/gifs/day-night-cycle.gif)

`BP_DayNightCycle` drives the directional light through a full solar cycle. A few deliberate design decisions sit behind it:

- `TimeOfDay` runs `0..1` across one cycle, and **0 is solar noon**, not midnight — the presentation opens at midday.
- `DayFraction` (default `0.6`) is the share of the cycle the sun spends above the horizon. The pitch curve is intentionally non-uniform — two linear ramps chosen so daylight occupies exactly that fraction while the sun still travels a continuous circle.
- Only **pitch** is animated. The sun actor's authored yaw and roll are snapshotted at `BeginPlay`, so the compass heading an artist chose for the building survives the cycle.
- Colour temperature is a double interpolation: night→day by sun height, then blended toward a warm `1800 K` as the sun approaches the horizon, with `HorizonGlowWidth` controlling how wide that golden band is.

### Doors and prompts

![Door interaction](media/gifs/door-interaction.gif)

Doors are interactive actors with a **Press E** proximity prompt. Prompt widgets are icon-driven rather than text-driven, so the presentation reads the same regardless of the viewer's language.

### Intro and audio

The build opens on a logo card driven from the player controller chain (`BP_FirstPersonGameMode` → `BP_FirstPersonPlayerController` → `WBP_IntroLogo`), over a looping piano score. A dedicated exit actor closes the presentation cleanly.

---

## Full walkthrough

![Full walkthrough](media/gifs/walkthrough-full.gif)

---

## Technical overview

| | |
|---|---|
| **Engine** | Unreal Engine 5.8 |
| **Scripting** | Blueprint only — no game C++ modules |
| **Levels** | One persistent level, `/Game/Maps/Main` |
| **Global illumination** | Lumen, hardware ray tracing, **Hit Lighting** (`LightingMode=1`) |
| **Reflections** | Lumen, full resolution (`DownsampleFactor=1`), screen traces at `r.SSR.Quality=3` |
| **Shadows** | Virtual Shadow Maps, no ray-traced shadows |
| **Geometry** | Nanite |
| **Materials** | Substrate, 4 closures/px, 80 bytes/px |
| **Anti-aliasing / upscaling** | TSR at 77 % input screen percentage |
| **Static lighting** | Disabled entirely — no lightmaps, no mesh distance fields |
| **Graphics API** | DirectX 12, SM6 only |
| **Frame target** | Locked 30 fps, v-sync off |
| **Reference hardware** | RTX 3050 Ti Laptop (4 GB), i5-11400H, 16 GB, 1080p |
| **Packaged size** | 757 MB staged (537 MB IoStore container, Oodle Kraken) |
| **Project content** | 456 assets, 1.7 GB |

Enabled plugins: `MovieRenderPipeline`, `GameplayStateTree`, `ModularGameplay`, `GameFeatures`, `RemoteControl`, `ModelContextProtocol`, `EditorToolset`, `Terminal`, and `ModelingToolsEditorMode` (editor-only).

---

## The interesting part: fitting Lumen HWRT into 4 GB

The project targets one specific machine — an ASUS TUF F15 with an **RTX 3050 Ti Laptop, 4 GB, on a 128-bit bus**. Hardware ray tracing with Hit Lighting on a card in that class is not a given, and the stated priority was to **give up as little lighting and reflection quality as possible**.

The approach was to buy the budget back from *memory footprint and bandwidth* rather than from lighting:

**Reduced** — streaming pool `1300 MB` (fixed), Nanite streaming pool `512 → 256 MB`, Lumen surface-cache atlas `4096 → 3584`, VSM physical pages `4096 → 3072`, and TSR history screen percentage `200 % → 100 %` (Epic tier keeps a 4K history buffer for a 1080p window — the single visible image-quality trade in the project).

**Deliberately left at Epic tier** — full-resolution Lumen reflections, `r.SSR.Quality=3` with full-resolution scene colour, Epic final gather, and Lumen hardware ray tracing with Hit Lighting, which is the most expensive setting in the project and the reason reflections shade correctly instead of reading back the surface cache.

Two engine behaviours shaped where the settings actually live, both verified against UE 5.8 source rather than assumed:

1. **`[SystemSettings]` outranks scalability.** Console-variable priority runs `SetByScalability < SetByGameSetting < SetByProjectSetting < SetBySystemSettingsIni`, and `[SystemSettings]` is applied in `FEngineLoop::PreInit`, before `Scalability::SetQualityLevels()`. The later scalability write is rejected outright. So every performance cvar lives in exactly one place, and `DefaultScalability.ini` is intentionally left empty with a comment explaining why.

2. **`t.MaxFPS` is the one exception.** `UEngine::SetMaxFPS` re-uses the cvar's *existing* priority instead of its own, which lets `UGameUserSettings` overwrite it from a nominally weaker layer. With `FrameRateLimit=0` in the saved user settings, the `t.MaxFPS=30` in `[SystemSettings]` was being silently wiped at every packaged launch. The frame cap therefore has to be declared in **both** files.

The full budget arithmetic, the packaging cuts (dropping the ARM64 VC++ redist, the NNE denoiser inference stack, and two dead SM5 shader archives — roughly 90 MB of package), and the relax-in-this-order fallback plan are in [`docs/performance.md`](docs/performance.md).

---

## Exposure and grading

Getting a lamp and an unlit corner readable in the same frame is most of the work in an interior. Exposure here resolves through two layers with a clean division of responsibility:

- **Project defaults** own the tone mapping: histogram auto-exposure, `ExtendDefaultLuminanceRange` so values are real EV100 stops, and Local Exposure with highlight contrast at `0.75` and shadow contrast at `0.85`, compressing both ends toward middle grey.
- **A single unbound Post Process Volume** owns only the clamp — `Min/Max EV100` of `-1 / 10` — plus the artistic grade: 5100 K white balance, saturation `1.25`, contrast `0.90`, bloom, ambient occlusion and film grain.

Every other exposure property on that volume is left unticked and falls through to the project defaults, so there is exactly one place to change any given knob. Details, and a knob-per-complaint table, in [`docs/rendering.md`](docs/rendering.md).

---

## Content pipeline

The project shipped after a substantial cleanup pass: `Content/` went from **3.6 GB to 1.7 GB** by reducing it to the dependency closure of the one shipping map, then being reorganised function-first.

```
Content/
├── Maps/            Main — the single persistent level
├── Blueprints/
│   ├── Player/      Game mode, controller, character, camera manager
│   ├── Rooms/       BP_SwitchableRoom + Kitchen / LivingRoom / DiningRoom
│   └── World/       Day-night cycle, doors, light controller, triggers, exit
├── UI/
│   ├── Widgets/     Intro logo, alternatives picker, light controller, prompts
│   └── Images/      Button thumbnails and logo art
├── Meshes/
│   ├── Architecture/
│   ├── Props/       ~70 dressed interior props
│   └── RoomVariants/ 9 pre-merged furnishing sets
├── Materials/       Master materials + instances, by family
├── Textures/        By family — the bulk of the project at 1.4 GB
├── Characters/      First-person arms and mannequin rig
├── Audio/  Input/  Sequences/
└── ThirdParty/      Vendor packs, kept isolated from authored content
```

The level outliner mirrors this with folders for `Environment`, `Interior`, `Lighting`, `Interaction`, `Follow Spline` and `Sample Geometry`.

Notes on what turned out to be load-bearing despite looking like template leftovers, and the asset-move pitfalls hit along the way, are in [`docs/content-pipeline.md`](docs/content-pipeline.md).

---

## Documentation

| Document | Contents |
|---|---|
| [`docs/features.md`](docs/features.md) | Every interaction in the build, and how each is wired |
| [`docs/rendering.md`](docs/rendering.md) | Lighting model, Lumen/Nanite/Substrate setup, exposure and grading |
| [`docs/performance.md`](docs/performance.md) | The 4 GB VRAM budget, cvar priority, packaging cuts, fallback plan |
| [`docs/content-pipeline.md`](docs/content-pipeline.md) | Content prune, reorganisation, merged room variants |
| [`media/README.md`](media/README.md) | Shot list and capture settings for every image in this repo |

---

## Controls

| Input | Action |
|---|---|
| `W` `A` `S` `D` | Move |
| Mouse | Look |
| `Space` | Jump |
| `E` | Interact — doors, room alternatives |
| `L` | Open the light controller |

Input is built on Enhanced Input (`IMC_Default`, `IMC_MouseLook`). Touch input assets are present in the project but the shipping target is desktop.

---

## Build and delivery

Packaged as **Shipping**, x64, DirectX 12 / SM6 only, into a pak + IoStore container with Oodle Kraken compression. Cooking is restricted to the single shipping map, editor content is skipped, and the crash reporter, prerequisite installers and non-English cultures are all excluded.

The build has no settings menu by design — it always launches at Epic tier into borderless-windowed 1080p with the 30 fps cap applied, so a presentation is identical on every machine it runs on.

---

## Credits

Authored work — level design and dressing, all Blueprint logic, lighting, exposure and grading, material setup, the merged room variants, and the performance and packaging configuration.

Third-party asset packs are isolated under `Content/ThirdParty/` and are **not redistributed in this repository**: a modular housing kit (doors and frames), a free furniture pack, kitchen props, DAZ carpet scans, and a background building/environment kit. First-person arms and the mannequin rig are Epic's Unreal Engine template content. Rights to all third-party content remain with their respective authors under their original licences.

The screenshots and GIFs in this repository depict the running build and are shared for portfolio purposes.
