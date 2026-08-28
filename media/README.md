# Media

Every image referenced by this repository, with the shot it should contain. Filenames are already wired into `README.md` and the docs — **drop a file at the exact path and it appears**, no markdown edits needed.

Placeholder images are committed at each path so the README renders sensibly before capture. Overwrite them.

`tools/capture-media.ps1` automates the recording and GIF conversion — see [Capture workflow](#capture-workflow) below.

---

## House rules

- **No editor UI, no Blueprint graphs, no node screenshots.** This repository shows the running build only.
- Capture from the **packaged Shipping build**, not the editor viewport, so the image matches what a viewer actually sees — including TSR at 77 % and the 30 fps cap.
- Let the shot **settle for 2–3 seconds** before capturing. Lumen and TSR both converge over several frames; a screenshot taken mid-camera-move will show noise that is not there in motion.
- Delete `%LOCALAPPDATA%\InteriorPres\Saved\Config\Windows\GameUserSettings.ini` before launching, or stale settings override the shipped defaults.
- Confirm the build is running on the **NVIDIA GPU**, not the Intel UHD.

---

## Screenshots — `media/screenshots/`

1920×1080, JPEG, quality ~90.

| File | Shot |
|---|---|
| `01-hero-living-room.jpg` | **The hero image.** Living room, wide, from the doorway. Daylight through the windows with at least one practical visible. This is the first thing anyone sees — spend the most time on it. |
| `02-exterior-approach.jpg` | The building from outside, showing the exterior context — planting, ground, background geometry. |
| `03-entry-door.jpg` | The front door at interaction range, with the **Press E** prompt visible. |
| `04-living-room-wide.jpg` | Living room, full width, opposite angle to the hero. |
| `05-living-room-detail.jpg` | Close on a dressed surface — coffee table, shelving, seating fabric. Show material detail. |
| `06-kitchen-wide.jpg` | Kitchen, wide. Get the worktop run and the hood in frame. |
| `07-kitchen-detail.jpg` | Close on kitchen props — pans, boards, racks, the glass and metal. Best single shot for Substrate and reflections. |
| `08-dining-wide.jpg` | Dining room, wide, table dressed. |
| `09-dining-detail.jpg` | Close on the table setting — glassware, plates, candles. |
| `10-materials-closeup.jpg` | A deliberate material study: polished wood, marble, chrome and fabric in one frame. |
| `11-lighting-noon.jpg` | A fixed reference angle at **solar noon** (the cycle's `TimeOfDay = 0`). |
| `12-lighting-golden-hour.jpg` | The **same angle**, sun near the horizon, warm band active. |
| `13-lighting-night.jpg` | The **same angle** at night, lit only by practicals. |
| `14-reflections.jpg` | Mirror or glass showing a correctly shaded reflection — the payoff for Hit Lighting. Frame something recognisable in the reflection. |
| `15-intro-logo.jpg` | The opening logo card. |

> Shots 11–13 must be the **same camera position and rotation** — they are a comparison. Note the transform down before moving.

---

## GIFs — `media/gifs/`

960 px wide, 15 fps, looping. Keep each **under 8 MB**; trim duration before dropping quality.

| File | Duration | Content |
|---|---|---|
| `walkthrough-full.gif` | 15–20 s | The headline loop. Front door → living room → kitchen → dining. Move slowly and steadily; never whip the mouse. |
| `room-alternatives-living.gif` | 8–10 s | Open the picker, cycle all three living-room schemes, close. Pause ~1 s on each so the swap reads. |
| `room-alternatives-kitchen.gif` | 8–10 s | Same for the kitchen. |
| `room-alternatives-dining.gif` | 8–10 s | Same for the dining room. |
| `day-night-cycle.gif` | 10–15 s | Static camera, full solar cycle. **Do not move the camera** — the light is the subject. |
| `light-controller.gif` | 8–10 s | Walk into the trigger, take the **Press L** prompt, adjust lights, watch the bounce and reflections follow. |
| `door-interaction.gif` | 4–6 s | Approach, **Press E**, door opens, light spills into the next room. |

### Filming notes

- **Slow is better.** Fast camera motion produces TSR ghosting that a GIF's colour quantisation exaggerates badly.
- **Start and end on a held frame** so the loop point is not jarring.
- For `day-night-cycle.gif`, consider temporarily shortening the cycle duration so a full day fits in 15 seconds rather than time-lapsing in post — resampling drops frames unevenly and the sun visibly stutters.

---

## Capture workflow

```powershell
# 1. Record a clip from the running build (window title defaults to "InteriorPres")
.\tools\capture-media.ps1 -Mode Record -Name walkthrough-full -Seconds 18

# 2. Convert it to an optimised GIF in media/gifs/
.\tools\capture-media.ps1 -Mode Convert -Name walkthrough-full -Width 960 -Fps 15

# Or do both in one pass
.\tools\capture-media.ps1 -Mode Both -Name door-interaction -Seconds 6 -Width 720

# Pull stills out of an existing clip at given timestamps
.\tools\capture-media.ps1 -Mode Stills -Name walkthrough-full -Timestamps 2.0,7.5,14.0
```

Requires [ffmpeg](https://ffmpeg.org/) on `PATH`. Raw `.mp4` clips land in `captures/`, which is gitignored — only the exported `.jpg` and `.gif` are committed.

---

## Before committing media

```powershell
git lfs install          # .gitattributes tracks gif/png/jpg/webp/mp4 through LFS
git add .gitattributes
```

Do this **before** the first commit that adds media. Converting to LFS afterwards requires a history rewrite.

If you would rather not use LFS, delete `.gitattributes` first and keep the GIFs small.
