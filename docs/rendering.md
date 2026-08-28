# Rendering

How the picture is made. Everything here is fully dynamic — the project has no baked lighting of any kind.

---

## The core decision: no static lighting

`r.AllowStaticLighting=False`.

There is not a lightmap in the project. Every light is movable, every bounce is computed at runtime, and there is no build step between changing a light and seeing the result.

For an archviz piece this is a real trade. Baked lighting on a 4 GB card would have been cheaper per frame and would have allowed higher-quality offline bounce. It was rejected because the presentation's two headline interactions — the light controller and the day/night cycle — both relight the interior at runtime. Neither is possible against baked lightmaps without a rebuild.

A knock-on saving: with static lighting off, `r.GenerateMeshDistanceFields=False` and `r.Lumen.TraceMeshSDFs=0`. The project carries no distance field volumes at all, which removes both their build time and their memory.

---

## Global illumination — Lumen, hardware ray traced

| Setting | Value |
|---|---|
| `r.DynamicGlobalIlluminationMethod` | `1` (Lumen) |
| `r.Lumen.HardwareRayTracing` | `True` |
| `r.Lumen.HardwareRayTracing.LightingMode` | `1` — **Hit Lighting** |
| `r.Lumen.ScreenProbeGather.DownsampleFactor` | `16` (Epic final gather) |
| `r.LumenScene.SurfaceCache.AtlasSize` | `3584` (Epic is 4096) |

**Hit Lighting is the single most expensive setting in the project**, and the reason it is there is quality: with `LightingMode=0`, ray hits are shaded by reading back Lumen's surface cache, which for a reflective interior full of glass, chrome and polished wood produces reflections that are approximately right rather than right. Hit Lighting shades the hit surface properly.

It is also the first thing to relax if the frame budget ever fails to hold — see [performance.md](performance.md).

The surface cache atlas is the *only* Lumen quality knob reduced anywhere in the project, dropped one tier from 4096 to 3584. That is roughly 25 % off every surface-cache atlas — albedo, normal, emissive, depth and lighting — in a scene where card resolution was not the limiting factor.

---

## Reflections — full resolution, deliberately

| Setting | Value | Note |
|---|---|---|
| `r.ReflectionMethod` | `1` | Lumen |
| `r.Lumen.Reflections.DownsampleFactor` | `1` | Full resolution |
| `r.SSR.Quality` | `3` | Epic |
| `r.SSR.HalfResSceneColor` | `0` | Full-resolution screen traces |
| `r.ReflectionCaptureResolution` | `256` | |

Every one of these is at Epic tier by omission from the reduced list, and they are documented in-config as *not to be optimised later*. Reflections are what sells an interior — the same room with half-resolution reflections reads as a game level rather than a visualisation.

Ray-traced shadows are off (`r.RayTracing.Shadows=False`); Virtual Shadow Maps handle shadowing more cheaply at this scale.

---

## Geometry — Nanite

Nanite is enabled project-wide (`r.Nanite.ProjectEnabled=True`) with foliage explicitly excluded (`r.Nanite.Foliage=False`) — the exterior planting is stylised low-poly geometry that gains nothing from clusterisation.

The Nanite streaming pool is halved from its 512 MB default to **256 MB**. One interior does not need the default, and root pages are allocated on top of the pool regardless.

The nine merged room-variant meshes interact well with Nanite: each furnishing scheme is one mesh, so it is one Nanite instance rather than a few dozen.

---

## Shadows — Virtual Shadow Maps

| Setting | Value |
|---|---|
| `r.Shadow.Virtual.Enable` | `1` |
| `r.Shadow.Virtual.MaxPhysicalPages` | `3072` (Epic is 4096) |
| `r.Shadow.MaxResolution` / `MaxCSMResolution` | `1024` |

The physical page pool is reduced by a quarter. At Epic tier, 4096 pages is 128 MB before metadata and HZB; 3072 keeps ample headroom for an interior's light count while returning ~32 MB.

The failure mode to watch for is grey or black patches under `r.Shadow.Virtual.Visualize`, which indicates pool overflow. The fix for that is to raise the page count back toward 4096 — **not** to lower shadow resolution, which would be visible.

---

## Materials — Substrate

| Setting | Value |
|---|---|
| `r.Substrate` | `True` |
| `r.Substrate.ProjectClosuresPerPixel` | `4` |
| `r.Substrate.BytesPerPixel` | `80` |
| `r.Refraction.Blur` | `True` |

Substrate is enabled with four closures per pixel — enough for the layered surfaces an interior needs: glass over frames, clear coat over polished wood, fabric weaves with sheen.

Materials are organised master-plus-instance by family — cloth, glass, metal, plaster, wood, kitchen — with a small set of master materials (`M_Glossy_Color`, `M_Matte_Color`, `M_Marble`, `M_Concrete`, `M_Emissive`, `M_Mirror`, `M_Greenery`) driving parameterised instances. That structure is why 1.4 GB of texture data supports a scene this dense without a matching explosion in shader permutations.

Virtual Textures are on (`r.VirtualTextures=True`, 128 px tiles) but virtual lightmaps are not — there are no lightmaps to virtualise.

---

## Anti-aliasing and resolution

| Setting | Value |
|---|---|
| `r.AntiAliasingMethod` | `4` (TSR) |
| `r.TemporalAA.Upsampling` | `True` |
| `r.ScreenPercentage.Default` | `77` |
| `r.TSR.History.ScreenPercentage` | `100` (Epic is 200) |
| `r.VSync` | `0` |

The scene renders internally at 77 % of 1080p and TSR upscales to native.

**The TSR history reduction is the one visible image-quality trade in the whole project.** At `AntiAliasingQuality@3`, TSR keeps its history at 200 % of *output* resolution — 3840×2160 buffers for a 1080p window. On a 128-bit, ~192 GB/s laptop part that is both ~100 MB of VRAM and a large per-frame read/write cost, in exchange for a sharpness gain that is subtle at 77 % input scale. Setting it to 100 % keeps history at 1080p.

If the result ever looks too soft, this is the first line to remove — it touches neither lighting nor reflections.

V-sync is off because the panel is 144 Hz and 144/30 = 4.8 has no integer divisor, so syncing would add judder on top of the cap. For perfectly paced, tear-free 30 fps, the alternative is to set the display to 60 Hz and use `rhi.SyncInterval=2`.

---

## Exposure

Interiors live or die on exposure: a lamp and an unlit corner have to be readable in the same frame. Exposure here resolves through two layers, and the trick is knowing which layer owns which knob — a Post Process Volume property does nothing at all unless its `bOverride_` checkbox is ticked.

### Layer 1 — project defaults

Owns almost everything, and applies identically in editor and packaged builds:

| Setting | Value |
|---|---|
| `r.DefaultFeature.AutoExposure` | `True` |
| `r.DefaultFeature.AutoExposure.Method` | `0` — Histogram |
| `r.DefaultFeature.AutoExposure.Bias` | `1.0` |
| `r.DefaultFeature.AutoExposure.ExtendDefaultLuminanceRange` | `True` |
| `r.DefaultFeature.LocalExposure.HighlightContrastScale` | `0.75` |
| `r.DefaultFeature.LocalExposure.ShadowContrastScale` | `0.85` |

`ExtendDefaultLuminanceRange` means EV values are real EV100 stops rather than raw luminance. The two Local Exposure contrast scales below 1.0 compress both ends toward middle grey — that is specifically what makes a bright lamp and a dark corner coexist legibly.

### Layer 2 — one unbound Post Process Volume

The level contains exactly one PPV, unbound (global grade, box shape ignored), priority 0, blend weight 1. Of roughly thirty exposure properties it ticks exactly **two**:

- `AutoExposureMinBrightness = -1`
- `AutoExposureMaxBrightness = 10`

An eleven-stop window that almost never clamps. Method, bias, all Local Exposure parameters, adaptation speeds and metering percentiles are left unticked and fall through to layer 1.

The same volume does own the artistic grade: white temperature 5100 K with tint −0.022, saturation 1.25, contrast 0.90, bloom 0.8 at threshold 1.0, ambient occlusion 0.5 at radius 100 / power 1.5, screen-space reflections 60.8 at max roughness 0.6, and film grain 0.5.

Two properties on it — `vignetteIntensity` and `depthOfFieldEnabled` — are stored but **not** ticked, and therefore do nothing. They are left in place as authored intent rather than removed.

### Which knob for which complaint

| Symptom | Change |
|---|---|
| Uniformly too bright or too dark | `AutoExposure.Bias` (project config) |
| Lamps blowing out | Lower `LocalExposure.HighlightContrastScale` |
| Corners crushing to black | Lower `LocalExposure.ShadowContrastScale` |
| Too much brightness *swing* between rooms | Narrow Min/Max EV100 on the volume |
| A per-room look | Add a **bounded** PPV at priority > 0 — the existing one cannot do it while unbound |

This layout came out of a real failure: the original packaging config had auto-exposure disabled outright, which produced blown highlights and crushed shadows *simultaneously*.

---

## Platform

DirectX 12, Shader Model 6, and nothing else. `D3D11TargetedShaderFormats` and the SM5 D3D12 format are both cleared in config with no replacement.

This is not conservatism — Lumen hardware ray tracing, Nanite and Substrate are all SM6-only, so the project genuinely cannot run on SM5. Cooking it anyway was shipping two dead shader archives inside the package: `ShaderArchive-Global-PCD3D_SM5` at 13.3 MB and `ShaderArchive-InteriorPres-PCD3D_SM5` at 3.0 MB.
