# Media

Every clip referenced by this repository. Filenames are wired into `README.md` — **drop a file at the exact path and it appears**, no markdown edits needed.

`tools/capture-media.ps1` automates the recording and WebP conversion — see [Capture workflow](#capture-workflow) below.

---

## Animated WebP, not GIF

The clips were originally exported as GIFs and are now **animated WebP**. GIF's 256-colour palette left only two ways out on this material: dither and band the soft Lumen gradients the project exists to show, or accept files in the 10–30 MB range. WebP carries full colour and lands the same nine clips at 18 MB total instead of 129 MB.

Nothing about the markdown changes — GitHub renders animated WebP inline from a plain `![](path)` link, loops it, and no LFS is involved.

The original `.gif` exports are kept on disk for re-encoding but are **no longer committed**; `media/gifs/` is gitignored.

---

## No screenshots

This showcase is **motion only**. There is no committed `media/screenshots/` directory and nothing in the repository links to one.

That is a deliberate choice, not an omission. Everything worth showing here is a change over time — a room swapping its furnishing set in place, a practical light pushing a bounce onto the ceiling, the sun crossing the horizon and the whole interior re-lighting behind it. A still frame shows the result and hides the mechanism. If a shot cannot justify itself in motion, it does not go in.

---

## House rules

- **No editor UI, no Blueprint graphs, no node captures.** This repository shows the running build only.
- Capture from the **packaged Shipping build**, not the editor viewport, so the clip matches what a viewer actually sees — including TSR at 77 % and the 30 fps cap.
- Let each shot **settle for 2–3 seconds** before the action starts. Lumen and TSR both converge over several frames, and an unconverged frame reads as noise even without a palette in the way.
- Delete `%LOCALAPPDATA%\InteriorPres\Saved\Config\Windows\GameUserSettings.ini` before launching, or stale settings override the shipped defaults.
- Confirm the build is running on the **NVIDIA GPU**, not the Intel UHD.

---

## Clips — `media/clips/`

720×405, 15 fps, quality 75, looping. Committed as plain files in git — this repository does **not** use LFS.

| File | Size | Content |
|---|---|---|
| `LivingRoom.webp` | 2.8 MB | The lead clip, used at the top of the README. Living room, picker open, cycling all three furnishing schemes. |
| `Kitchen.webp` | 2.5 MB | Same, for the kitchen. |
| `DiningRoom.webp` | 3.5 MB | Same, for the dining room. |
| `DayNight_Cycle.webp` | 4.1 MB | Static camera, full solar cycle. The camera does not move — the light is the subject. |
| `Room_Lights.webp` | 1.4 MB | Walking into the trigger, taking the **Press L** prompt, adjusting the room practicals, with the bounce and reflections following. |
| `Hood_Light.webp` | 0.9 MB | The extractor hood light alone, close in, so the falloff onto the hob and worktop reads. |
| `UnderCapinet_Lights.webp` | 1.6 MB | The under-cabinet strip washing the worktop. |
| `Door.webp` | 0.9 MB | Approach, **Press E**, the door opens and light spills into the next room. |
| `Logo_PopUp.webp` | 0.2 MB | The opening logo card. |

> `UnderCapinet_Lights.webp` is spelled as committed. Renaming it means editing the link in the root `README.md` in the same commit.

### Filming notes

- **Slow is better.** Fast camera motion produces TSR ghosting, and it also costs the most bytes — WebP spends its budget on whatever moves between frames.
- **Start and end on a held frame** so the loop point is not jarring.
- On a room-alternatives clip, pause about a second on each scheme so the swap reads as a swap rather than a flicker.
- For `DayNight_Cycle.webp`, shorten the cycle duration in the build rather than time-lapsing in post — resampling drops frames unevenly and the sun visibly stutters.

### On file size

`capture-media.ps1` warns above 3 MB. `DiningRoom` and `DayNight_Cycle` sit over that line on purpose: both are long, and both are continuous gradient change across the whole frame, which is the one thing no codec compresses cheaply. Everything else lands comfortably under.

If a clip needs to come down, trim duration first, then `-Quality 60`, and touch `-Fps` last.

---

## Capture workflow

```powershell
# 1. Record a clip from the running build (window title defaults to "InteriorPres")
.\tools\capture-media.ps1 -Mode Record -Name LivingRoom -Seconds 18

# 2. Convert it to an animated WebP in media/clips/
.\tools\capture-media.ps1 -Mode Convert -Name LivingRoom

# Or do both in one pass
.\tools\capture-media.ps1 -Mode Both -Name Door -Seconds 6
```

The defaults — 720 wide, 15 fps, quality 75 — are the settings every committed clip
was exported with, so neither call needs `-Width`, `-Fps` or `-Quality`.

Requires [ffmpeg](https://ffmpeg.org/) with `libwebp_anim` on `PATH`. Raw `.mp4` clips land in `captures/`, which is gitignored — only the exported `.webp` is committed.

The script also carries a `-Mode Stills` branch that writes JPEGs to `media/screenshots/`. It is left in place as a convenience for checking a frame locally; that directory is gitignored and its output is **not** committed to this repository.
