# Content pipeline

How the project's content was reduced, reorganised and prepared for shipping.

---

## The cleanup

`Content/` went from **3.6 GB to 1.7 GB**.

The method was not folder-by-folder judgement. It was to compute the **dependency closure of the one shipping map** and keep only what was inside it — 455 assets — plus the audio, logo art and sequence assets that the closure does not reach.

One thing the asset registry does not know about: **config-referenced assets have no referencer**. Nothing in the registry points at them, so a naive closure drops them and the build breaks in ways that only show up after packaging. The roots have to be seeded by hand from config:

| Config file | Key |
|---|---|
| `DefaultEngine.ini` | `GameDefaultMap`, `GlobalDefaultGameMode`, `EditorStartupMap` |
| `DefaultGame.ini` | `MapsToCook` |

Nothing was deleted. Removed and superseded files were **moved** to a sibling trash directory alongside a restore script and manifests of what was moved and what was kept — a cleanup of this size will get at least one call wrong, and the recovery path needs to exist before it is needed.

---

## The reorganisation

After pruning, the remaining content was reorganised **function-first** rather than by origin pack:

```
Content/
├── Maps/                Main
├── Blueprints/
│   ├── Player/          BP_FirstPersonGameMode, PlayerController,
│   │                    Character, CameraManager
│   ├── Rooms/           BP_SwitchableRoom + Kitchen / LivingRoom / DiningRoom
│   └── World/           BP_DayNightCycle, BP_Door, BP_ExitGame,
│                        BP_LightControllerInput, BP_LightPromptTrigger,
│                        BP_Spline_Wire
├── UI/
│   ├── Widgets/         WBP_IntroLogo, UI_Alternatives, WBP_LightController,
│   │                    UI_PressE, UI_PressL
│   └── Images/          Buttons/{Kitchen,LivingRoom,DiningRoom}, Logo/
├── Meshes/
│   ├── Architecture/    Room shell, stairs
│   ├── Props/           ~70 dressed interior props
│   └── RoomVariants/    9 pre-merged furnishing sets
├── Materials/
│   ├── Master/          M_Glossy_Color, M_Matte_Color, M_Marble, M_Concrete,
│   │                    M_Emissive, M_Mirror, M_Greenery, …
│   ├── Instances/
│   └── Cloth/ Glass/ Metal/ Plaster/ Wood/ Kitchen/
├── Textures/            Mirrors the material families
├── Characters/
│   ├── FirstPerson/     Arms, control rig, colourway
│   └── Mannequin/       Skeleton, unarmed locomotion set, materials
├── Audio/               BGM_PeacefulPiano
├── Input/               IMC_*, IA_*, touch interface
├── Sequences/
└── ThirdParty/          Building, DAZ, FreeFurniturePack, Kitchen,
                         ModularHousing
```

Vendor packs stay under `ThirdParty/` and are never mixed into authored folders — which is what makes the credits section of the README possible to write accurately, and what would make a licence audit tractable.

### Where the size actually is

| Folder | Size |
|---|---|
| `Textures/` | 1.4 GB |
| `ThirdParty/` | 218 MB |
| `Characters/` | 90 MB |
| `Meshes/` | 44 MB |
| `Audio/` | 31 MB |
| `UI/` | 7.4 MB |
| `Materials/` | 3.3 MB |
| `Blueprints/` | 1.7 MB |
| `Maps/` | 824 KB |
| **Total** | **1.7 GB across 456 assets** |

Textures dominate by an order of magnitude, which is why the performance work targets the streaming pool rather than geometry.

---

## Merged room variants

The nine furnishing schemes (`SM_{Kitchen,Living,Dining}_Merged_1..3`) are single static meshes produced by merging what were originally loose prop hierarchies.

**Why:** each scheme becomes one draw-call cluster and one Nanite instance instead of a few dozen, and switching schemes becomes a mesh assignment rather than spawning and destroying many actors — so it completes within a frame.

**The cost, stated plainly:** the source packs the variants were merged from are no longer in `Content/`. They exist only in the trash backup. Re-dressing a scheme means going back to that backup, not editing the shipped mesh. This was an accepted trade for a project that had reached its final dressing, and it would be the wrong call earlier in production.

---

## Things that look like dead template content and are not

The most valuable output of the cleanup was the list of near-misses:

**`Blueprints/Player/*` is not unused template code.** It looks exactly like an untouched first-person template folder. In fact `DefaultEngine.ini` sets `GlobalDefaultGameMode` to `BP_FirstPersonGameMode`, whose chain is:

```
BP_FirstPersonGameMode → BP_FirstPersonPlayerController → WBP_IntroLogo
                                                            ├── Logo/transparent_white
                                                            └── Audio/BGM_PeacefulPiano
```

Deleting it removes the intro logo and the score from the packaged build — and because the reference is from config, nothing in the editor flags it.

---

## Pitfalls hit during the move

Recorded because none of them announce themselves.

### Orphan duplicates from loaded packages

Moving an asset renames the package, rewrites every referencing asset and saves them — but **if the source package is loaded in memory, the old file cannot be deleted**. The registry updates to the new path while the old file stays on disk. It looks like it worked. On the next editor restart the registry rescans and re-discovers every orphan as a duplicate asset.

Deletion has the same limitation: it drops the registry entry and leaves the locked file.

*Mitigation:* after any bulk move, diff the registry count against the on-disk `.uasset`/`.umap` count. To clean up, close the editor — or park it on an unrelated level — and remove the orphans from disk.

### Modal dialogs on rename

Renaming an asset whose **name** appears anywhere in the project's INI or source files triggers Unreal's *"Source code, config INI, and text files may need Find/Replace… Continue with rename?"* dialog. Automated tooling answers it *Cancel*, so the operation returns failure with no exception and no explanation.

The check matches the bare asset *name*, not the full path — so a generic name like `Main` always trips it, and updating the INI paths first does not help.

*Mitigation:* move that file on disk with the editor closed, then fix the config paths by hand. Config references are never rewritten by a rename in any case — `GameDefaultMap`, `GlobalDefaultGameMode`, `EditorStartupMap` and `MapsToCook` all need manual updates.

### Redirectors swept up too early

The reorganisation moved the `ObjectRedirectors` it had created into a holding folder *before* "Fix Up Redirectors" had rewritten every referencer. Packages still pointing at an old path then failed to load at editor startup.

The confirmed case: a merged kitchen variant still hard-referenced a first-person material at its pre-move path, and the 1.4 KB redirector bridging the two had been swept aside. Restoring the redirector fixed the load; the permanent fix is to run Fix Up Redirectors on the folder *first*, then delete it.

Not every stale path string is a dependency, incidentally — leftover `contentImportPath` import metadata looks alarming in a text search and is harmless.

---

## Known cosmetic issues

Recorded for honesty rather than because they affect the build:

The map holds three dangling soft references left by past map moves — stale self-references to earlier paths. They produce validation warnings only; the level loads correctly and the packaged build is unaffected. A resave does not clear them, which means an actor property in the level still holds them.
