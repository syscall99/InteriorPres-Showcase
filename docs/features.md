# Features

Every interaction in the build, and how each is put together. No Blueprint graphs are reproduced here — this describes behaviour and structure.

---

## Startup sequence

The packaged build launches straight into `/Game/Maps/Main`. There is no menu, no level select and no loading screen between areas — the whole presentation is one persistent level.

The opening card is driven from the player chain rather than from the level, which is worth noting because it makes the intro survive any change to the map:

```
BP_FirstPersonGameMode
  └── BP_FirstPersonPlayerController
        └── WBP_IntroLogo  ──►  UI/Images/Logo/transparent_white
                           └─►  Audio/BGM_PeacefulPiano
```

The game mode is bound in project config (`GlobalDefaultGameMode`), not selected per-level. A consequence worth recording: the `Blueprints/Player/` folder looks like untouched first-person template content and is not — deleting it removes the intro logo and the score from the packaged build.

---

## Movement

Standard first-person walk with mouse look, on Enhanced Input.

| Asset | Role |
|---|---|
| `IMC_Default` | Primary mapping context |
| `IMC_MouseLook` | Mouse look context |
| `IA_Move` | Movement axis |
| `IA_Look` / `IA_MouseLook` | Look axes |
| `IA_Jump` | Jump |

Mouse axis sensitivity is `0.07` with no dead zone and a linear response curve. Gamepad sticks carry a `0.25` dead zone. Touch interface assets (`UI_Thumbstick`, `UI_TouchSimple`, `BPI_TouchInterface`) exist in the project, but the shipping target is desktop and they are not wired into the presentation.

The player is a first-person pawn with visible arms (`Characters/FirstPerson/`), sharing the Unreal mannequin skeleton and its unarmed locomotion set. A dedicated camera manager Blueprint sits in the chain to keep camera behaviour separate from pawn logic.

---

## Doors

`BP_World/BP_Door` wraps a door mesh from the modular housing kit with a proximity trigger and an interaction response.

Approaching a door raises the `UI_PressE` prompt — an icon widget rather than a text label, so the presentation does not need localising. Pressing `E` runs the open/close transition.

Because nothing in the scene is baked, a door swinging open changes the light that reaches the next room immediately: Lumen re-gathers through the new opening in the same frame, with no shadow rebuild and no lighting pop.

---

## Room alternatives

The centrepiece interaction. Three rooms each offer three complete furnishing schemes.

```
BP_SwitchableRoom            (base class — swap logic, picker binding)
├── BP_Kitchen        ──►  SM_Kitchen_Merged_1 / _2 / _3
├── BP_LivingRoom     ──►  SM_Living_Merged_1  / _2 / _3
└── BP_DiningRoom     ──►  SM_Dining_Merged_1  / _2 / _3
```

The `UI_Alternatives` widget presents the three options for whichever room the viewer is standing in, each with its own rendered thumbnail (`UI/Images/Buttons/{Kitchen,LivingRoom,DiningRoom}/`). Selecting one swaps the room's contents in place; the viewer does not change position and the camera does not cut.

**Why the alternatives are pre-merged meshes.** Each scheme was authored as a normal prop hierarchy and then merged down to a single static mesh asset before shipping. On the target GPU this is the difference between three dozen draw calls per scheme and one. It also means the swap is a mesh assignment rather than a spawn/destroy of many actors, so it happens within a frame with no hitch.

The trade is that the merged variants are opaque — the loose source props are no longer in `Content/`, so re-dressing a scheme means going back to the pre-merge source, not editing the shipped asset.

---

## Light controller

Interior lighting is exposed to the viewer through a small control panel.

```
BP_LightPromptTrigger   →  raises UI_PressL when the player enters the volume
BP_LightControllerInput →  handles the L keypress, owns the panel lifecycle
WBP_LightController     →  the panel itself
```

The two-stage design — a trigger volume that only offers the prompt, and a separate input handler that owns the panel — keeps the panel from being openable in rooms where it would do nothing, without the panel needing to know about geometry.

This interaction exists specifically to show off the dynamic lighting. With Lumen GI and hardware-ray-traced reflections both live, changing a practical propagates through indirect bounce, the colour cast on nearby surfaces, and every reflective material in view, all in the same frame. Nothing is precomputed, so there is no rebuild step and no visible convergence delay on a light change.

---

## Day/night cycle

`BP_World/BP_DayNightCycle` animates the scene's directional light through a solar cycle. The design intent is not obvious from the parameter names, so:

| Parameter | Default | Meaning |
|---|---|---|
| `TimeOfDay` | wraps to `0` | Position in the cycle, `0..1`. **`0` is solar noon**, not midnight. |
| `StartTimeOfDay` | `1.0` | Wraps to `0`, so the presentation opens at midday. |
| `DayFraction` | `0.6` | Share of the cycle the sun spends above the horizon. |
| `WarmTemperature` | `1800 K` | Colour the sun blends toward near the horizon. |
| `HorizonGlowWidth` | `0.45` | How wide the warm golden band is. |

Three implementation choices worth calling out:

- **The pitch curve is deliberately non-uniform.** It is two linear ramps, chosen so that daylight occupies exactly `DayFraction` of the cycle while the sun still travels a continuous circle. It is not `TimeOfDay × 360`.
- **Only pitch is animated.** Yaw and roll are snapshotted from the sun actor at `BeginPlay`, so whatever compass heading the building was lit for survives the cycle.
- **Colour temperature is a double interpolation** — night→day by sun height, then blended toward `WarmTemperature` as the sun nears the horizon.

The Blueprint was later refactored: the event graph went from 106 nodes to 27, with the maths extracted into a single `EvaluateSun(Time) → Pitch, Intensity, Temperature` function. Beyond the node count, the refactor cached the directional light component at `BeginPlay` instead of resolving it by class every tick, and changed `TimeOfDay` to store its wrapped `0..1` value — previously it accumulated without bound and lost float precision on long runs, which matters for a piece intended to be left running at an exhibition.

---

## Environment and exterior

The interior sits inside a stylised exterior context — background building geometry, ground, water, planting and silhouette figures — so that windows look out onto something and daylight has somewhere to come from. Exterior assets are stylised rather than photoreal on purpose: they read as context through a window without competing with the interior for attention or for VRAM.

`BP_Spline_Wire` generates cable geometry along a spline, used for hanging fixtures. The `Follow Spline` outliner folder groups the actors driven this way.

---

## Exit

`BP_ExitGame` closes the presentation cleanly, prompted with its own exit icon. Present because the build ships as borderless-windowed fullscreen with no menu — without it there is no in-experience way out.

---

## What the build deliberately does not have

Worth stating, since each is a decision rather than an omission:

- **No settings menu.** The build always launches at Epic tier with the frame cap applied. A settings menu would let a viewer put the machine into a state that does not hold 30 fps, and would add a second source of truth for cvars that the config layout is specifically designed to avoid.
- **No HUD.** Prompts appear only within interaction range and are icon-only.
- **No objectives, timer or fail state.** It is a presentation.
- **No level streaming.** One persistent level; the whole interior fits in the memory budget at once, and streaming volumes would only add pop-in risk during slow camera moves.
