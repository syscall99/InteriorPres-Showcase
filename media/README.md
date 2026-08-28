# Media

Every clip referenced by this repository. Filenames are wired into `README.md` — **drop a file at the exact path and it appears**, no markdown edits needed.

`tools/capture-media.ps1` automates the recording and GIF conversion — see [Capture workflow](#capture-workflow) below.

---

## No screenshots

This showcase is **GIFs only**. There is no `media/screenshots/` directory and nothing in the repository links to one.

That is a deliberate choice, not an omission. Everything worth showing here is a change over time — a room swapping its furnishing set in place, a practical light pushing a bounce onto the ceiling, the sun crossing the horizon and the whole interior re-lighting behind it. A still frame shows the result and hides the mechanism. If a shot cannot justify itself in motion, it does not go in.

---

## House rules

- **No editor UI, no Blueprint graphs, no node captures.** This repository shows the running build only.
- Capture from the **packaged Shipping build**, not the editor viewport, so the clip matches what a viewer actually sees — including TSR at 77 % and the 30 fps cap.
- Let each shot **settle for 2–3 seconds** before the action starts. Lumen and TSR both converge over several frames, and the noise of an unconverged frame survives GIF quantisation badly.
- Delete `%LOCALAPPDATA%\InteriorPres\Saved\Config\Windows\GameUserSettings.ini` before launching, or stale settings override the shipped defaults.
- Confirm the build is running on the **NVIDIA GPU**, not the Intel UHD.

---

## Clips — `media/gifs/`

720×405, looping. Committed as plain files in git — this repository does **not** use LFS.

| File | Size | Content |
|---|---|---|
| `LivingRoom.gif` | 14.8 MB | The lead clip, used at the top of the README. Living room, picker open, cycling all three furnishing schemes. |
| `Kitchen.gif` | 19.5 MB | Same, for the kitchen. |
| `DiningRoom.gif` | 19.9 MB | Same, for the dining room. |
| `DayNight_Cycle.gif` | 31.0 MB | Static camera, full solar cycle. The camera does not move — the light is the subject. |
| `Room_Lights.gif` | 11.4 MB | Walking into the trigger, taking the **Press L** prompt, adjusting the room practicals, with the bounce and reflections following. |
| `Hood_Light.gif` | 7.3 MB | The extractor hood light alone, close in, so the falloff onto the hob and worktop reads. |
| `UnderCapinet_Lights.gif` | 11.7 MB | The under-cabinet strip washing the worktop. |
| `Door.gif` | 10.7 MB | Approach, **Press E**, the door opens and light spills into the next room. |
| `Logo_PopUp.gif` | 2.9 MB | The opening logo card. |

> `UnderCapinet_Lights.gif` is spelled as committed. Renaming it means editing the link in the root `README.md` in the same commit.

### Filming notes

- **Slow is better.** Fast camera motion produces TSR ghosting that a GIF's colour quantisation exaggerates badly.
- **Start and end on a held frame** so the loop point is not jarring.
- On a room-alternatives clip, pause about a second on each scheme so the swap reads as a swap rather than a flicker.
- For `DayNight_Cycle.gif`, shorten the cycle duration in the build rather than time-lapsing in post — resampling drops frames unevenly and the sun visibly stutters.

### On file size

These clips are large. GIF is a poor codec for an hour-long-day timelapse of a ray-traced interior, and the alternative — dropping to 12 fps or 128 colours — puts banding on exactly the soft gradients the project exists to show. The sizes are the cost of the subject matter. They stay well inside GitHub's 100 MB per-file limit and render inline on the repository page; a reader on a slow connection sees them arrive one at a time rather than not at all.

If you re-encode, trim duration first and touch quality last.

---

## Capture workflow

```powershell
# 1. Record a clip from the running build (window title defaults to "InteriorPres")
.\tools\capture-media.ps1 -Mode Record -Name LivingRoom -Seconds 18

# 2. Convert it to an optimised GIF in media/gifs/
.\tools\capture-media.ps1 -Mode Convert -Name LivingRoom -Width 720 -Fps 15

# Or do both in one pass
.\tools\capture-media.ps1 -Mode Both -Name Door -Seconds 6 -Width 720
```

Requires [ffmpeg](https://ffmpeg.org/) on `PATH`. Raw `.mp4` clips land in `captures/`, which is not committed — only the exported `.gif` is.

The script also carries a `-Mode Stills` branch that writes JPEGs. It is left in place as a convenience for checking a frame locally; its output is **not** committed to this repository.
