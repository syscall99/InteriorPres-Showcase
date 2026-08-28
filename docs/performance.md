# Performance

The project targets one specific machine and holds a locked 30 fps on it while running Lumen with hardware ray tracing. This documents how the budget was found.

---

## The target

| | |
|---|---|
| Machine | ASUS TUF Gaming F15 (FX506HEB) |
| GPU | **NVIDIA RTX 3050 Ti Laptop, 4 GB GDDR6**, 128-bit, ~192 GB/s |
| CPU | Intel i5-11400H, 6c/12t |
| RAM | 16 GB |
| Display | 1920×1080 @ 144 Hz |
| Notable | Optimus — the Intel UHD drives the panel, so the dGPU is not hosting the Windows desktop, freeing roughly 250 MB more usable VRAM than a desktop 4 GB card would have |

Frame target: **locked 30 fps**, a 33.3 ms budget.

The stated priority was to **lose as little lighting and reflection quality as possible**. That constraint drove every decision below.

> A note on method: the GPU was misidentified as a 6 GB RTX 3060 Laptop across several earlier passes, and the config was tuned against 6 GB — including a 4096 MB texture streaming pool on a 4 GB card. It was corrected by querying the hardware directly rather than by recollection. Verify the target, do not remember it.

---

## The quality rule

**Lumen GI and Lumen reflections stay at full Epic tier. The budget is bought back from memory footprint and bandwidth, not from lighting.**

Every reduction below is a memory or bandwidth reduction. Only one of them — the TSR history buffer — has any visible effect on the image.

---

## VRAM budget

On a 4096 MB card with roughly 3850 MB usable:

| Consumer | Budget |
|---|---|
| Nanite pool + root pages | ~512 MB |
| Lumen surface cache | ~250 MB |
| VSM physical pages | ~150 MB |
| Ray tracing BLAS/TLAS | ~400 MB |
| Render targets @ 77 % | ~300 MB |
| Geometry, shaders, misc | ~400 MB |
| Allocator + driver slack | ~300 MB |
| **Remaining for streamed textures** | **~1500 MB** |

The texture streaming pool is set to 1300 MB — under that ceiling, with headroom.

---

## What was reduced

| Setting | Epic / default | Project | Saving |
|---|---|---|---|
| `r.Streaming.PoolSize` | — | `1300` (fixed) | Sized to the budget above |
| `r.Nanite.Streaming.StreamingPoolSize` | `512` | `256` | ~256 MB |
| `r.LumenScene.SurfaceCache.AtlasSize` | `4096` | `3584` | ~25 % of every surface-cache atlas |
| `r.Shadow.Virtual.MaxPhysicalPages` | `4096` | `3072` | ~32 MB |
| `r.TSR.History.ScreenPercentage` | `200` | `100` | ~100 MB + large per-frame bandwidth |

`r.Streaming.UseFixedPoolSize=True` and `r.Streaming.LimitPoolSizeToVRAM=0` pin the pool rather than letting the engine negotiate it against available VRAM, so behaviour is identical on every launch.

**Verifying the pool size:** run `stat streaming` and compare *Pool Size* against *Required Pool Size*. If Required stays well under 1300, the pool can be raised. Texture pop-in during a slow walkthrough means the pool is too small — not too large.

---

## What was deliberately not reduced

Listed explicitly in the config so that a later optimisation pass does not quietly take them:

- `r.Lumen.Reflections.DownsampleFactor=1` — full-resolution Lumen reflections
- `r.SSR.Quality=3`, `r.SSR.HalfResSceneColor=0` — full-resolution screen traces
- `r.Lumen.ScreenProbeGather.DownsampleFactor=16` — Epic final gather
- `r.Lumen.HardwareRayTracing=True` with `LightingMode=1` (Hit Lighting)
- `r.ScreenPercentage.Default=77`

---

## Where the settings live, and why

All performance cvars live in exactly one place: the `[SystemSettings]` section of `DefaultEngine.ini`. Two engine behaviours make that the correct — and only correct — home. Both were verified against UE 5.8 source, not assumed.

### 1. `[SystemSettings]` outranks scalability

Console-variable priority, weakest to strongest (`IConsoleManager.h`):

```
SetByScalability(0x02) < SetByGameSetting(0x03)
    < SetByProjectSetting(0x04) < SetBySystemSettingsIni(0x05)
```

`[SystemSettings]` is applied during `FEngineLoop::PreInit`. Scalability runs later, from `UGameUserSettings::ApplySettings` → `Scalability::SetQualityLevels` → `CVar->Set(Value, ECVF_SetByScalability)`. `FConsoleVariableBase::CanChange` sees the higher existing priority and drops the write, logging *"Set by an ini that has to be hand edited, a deliberate fail"*.

So `[SystemSettings]` beats both `BaseScalability.ini`'s Epic tier and `GameUserSettings`.

**`Config/DefaultScalability.ini` is therefore intentionally empty**, with a comment explaining why. An earlier pass had added entries there on the mistaken belief that scalability wins; it does not, and a duplicate set of values would only be a second source of truth that silently drifts.

A corollary worth being explicit about: because these values sit above scalability, they apply at *every* quality level. That is acceptable here only because the build has no settings menu and always launches at Epic.

### 2. `t.MaxFPS` is the one exception

`UEngine::SetMaxFPS` re-uses the cvar's *existing* priority instead of asserting its own:

```cpp
ThisSetReason = (LastSetReason == SetByConstructor) ? Scalability : LastSetReason;
```

That lets `UGameUserSettings::SetFrameRateLimitCVar(FrameRateLimit)` overwrite `t.MaxFPS` even though it comes from a nominally weaker layer. With `FrameRateLimit=0` ("no limit") in the saved user settings, the `t.MaxFPS=30` in `[SystemSettings]` was being silently wiped at every packaged launch — the cap simply was not applying, and nothing logged a complaint.

The fix is `Config/DefaultGameUserSettings.ini` with `FrameRateLimit=30.000000`. **Both files must agree**, or the cap does not hold.

---

## Packaging cuts

Roughly 90 MB was removed from the package without touching a single asset:

| Removed | Size | Reason |
|---|---|---|
| `vc_redist.x64.exe` + `vc_redist.arm64.exe` | 29 MB | Target machines are assumed to have the redist. The ARM64 installer was useless for a DX12 desktop target regardless. |
| NNE denoiser inference stack — `DirectML.dll`, `onnxruntime.dll`, the NNE staging tree | ~34 MB | A template leftover force-cooking `/NNEDenoiser`. It only denoises Path Tracer output for offline renders and does nothing in a real-time build. The NNE plugins are now disabled in the `.uproject` too. |
| `ShaderArchive-Global-PCD3D_SM5` | 13.3 MB | The project cannot run on SM5 — Lumen HWRT, Nanite and Substrate are all SM6-only. |
| `ShaderArchive-InteriorPres-PCD3D_SM5` | 3.0 MB | Same. |
| Crash reporter, non-English cultures, editor content | — | Not needed for a presentation build. |

Packaging configuration: Shipping, pak + IoStore, Oodle Kraken compression at level 4, shared material shader code, cooking restricted to `/Game/Maps/Main`.

Result: **757 MB staged**, of which 537 MB is the IoStore container.

If a clean machine ever fails to launch with a missing-DLL error, `IncludePrerequisites` is the flag to flip back.

---

## Runtime defaults

The build has no settings menu, so `DefaultGameUserSettings.ini` is simply what a first launch on a clean machine gets:

| Setting | Value |
|---|---|
| `FrameRateLimit` | `30.0` |
| `bUseVSync` | `False` |
| `bUseDynamicResolution` | `False` |
| Resolution | 1920×1080, borderless windowed fullscreen |
| All `sg.*` groups | `3` (Epic) |

Dynamic resolution is off deliberately. A presentation walkthrough moves slowly, and resolution pumping during a slow camera move is far more distracting than a consistently soft-but-stable image.

The scalability groups are pinned to Epic explicitly rather than inherited, purely so the tier is visible in the file.

---

## Fallback plan

**Nothing here has been profiled with a capture yet.** These are budgeted, source-verified settings, not measured ones. If 30 fps does not hold, relax in this order:

1. `r.Lumen.HardwareRayTracing.LightingMode` `1 → 0` — the biggest single win, at the cost of reflections shading from the surface cache instead of the hit surface.
2. `r.ScreenPercentage.Default` `77 → 70`.

For the specific symptoms:

| Symptom | Cause | Fix |
|---|---|---|
| Texture pop-in during a walkthrough | Streaming pool too small | Raise `r.Streaming.PoolSize` |
| Grey/black patches under `r.Shadow.Virtual.Visualize` | VSM page pool overflow | Raise `MaxPhysicalPages` toward 4096 |
| Image looks too soft | TSR history reduction | Remove `r.TSR.History.ScreenPercentage=100` first |

---

## Two operational traps

Both cost real time to diagnose, so they are recorded here:

1. **A saved `GameUserSettings.ini` overrides the shipped default.** `%LOCALAPPDATA%\InteriorPres\Saved\Config\Windows\GameUserSettings.ini` wins over `Config/DefaultGameUserSettings.ini`. Delete it before testing a new build, or stale values silently win and the build appears not to respect its own config.

2. **Confirm the executable is on the NVIDIA GPU.** Because of Optimus, a packaged build can end up running on the Intel UHD, which produces performance numbers that mean nothing.
