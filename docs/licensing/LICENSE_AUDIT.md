# Licence audit

*Technical record, not legal advice. Rule: **any component whose licence is not verified is BLOCKED**.*

## 1. Our project
Editor and runtime: **GPL-3.0-or-later** (D-017). Creative content of a pinball: CC BY-SA 4.0. Full structure:
`../LICENSING.md`. GPLv3+ code from VPX is compatible with our GPLv3+ code: a translated file becomes part of
one GPLv3+ work. Obligations: keep the original copyright and licence notice, mark our changes with date, give the
corresponding source with every binary (games exported by the editor include the GPL runtime), no extra
restrictions. We do **not** split modules artificially to escape the GPL.

## 2. VPX snapshot studied
| Item | Value |
|---|---|
| Repository | https://github.com/vpinball/vpinball |
| Version | 10.9.0 (`VP_VERSION_*` in `src/core/vpversion.h`) |
| Commit | **`5779a6f216b9ba3ed7bb87b04d7b17aa36e68544`** (2026-11-23 20:54 UTC). Verified 2026-11-26: all 3007 files of `src/` identical (git blob hashes) to that commit; the next commit differs in 3 files |
| Local copy | outside the repository, read only, never distributed |
| Licence file | `LICENSE`: files whose **first line** is `// license:GPLv3+` are GPLv3+; files with no licence line stay under the old "MAME-like" licence (no commercial use); some files have their own licence; `third-party/` has its own licences |

## 3. Classification of the VPX C++ sources (`src/**/*.cpp|h`, first line checked, 2026-11-26)
| Folder | GPLv3+ (A) / total | Not marked (C) |
|---|---|---|
| `src/physics` | 37 / 39 | `cabinet/MotionGainCalibratorAxis.h`, `cabinet/NudgeHandler.h` |
| `src/parts` | 49 / 51 | `Collection.cpp`, `Collection.h` |
| `src/math` | 16 / 17 | `ExponentialMovingAverage.h` |
| `src/renderer` | 53 / 55 | `AreaTex.h`, `SearchTex.h` |
| `src/core` | 49 / 57 | scripting (`Scriptable.*`, `ScriptInterpreter.*`), version and generated files |
| `src/audio` | 11 / 11 | – |
| `src/input` | 16 / 18 | `PlungerHandler.h`, `PlungerKalmanFilter.h` |
| `src/ui/live/editor` | 57 / 106 | the 46 property panels in `parts/`, `PropertyPane.*`, `EditorTheme.h` |
| **all `src`** | **621 / 733** | 112 files (full list: `../research/VPX_EXCLUDED_COMPONENTS.md`) |

Category B (own licence line) among the C++ files of `src`: **0**. Shaders (`src/shaders`, other file types):
66 A, 3 B, 11 C – see below. Category E: see `DEPENDENCY_LICENSES.md`.

**Whole checkout, every source type** (`tools/classifica_licenze_vpx.py`, 2026-11-26): 1563 files – A 906, B 11
(own licence: read it before any use; e.g. `src/shaders/hlsl_glsl/Helpers.fxh` has the GPL line not on line 1,
two bgfx shader files point to the bgfx licence, MIT/BSD files in plugins), C 389 (incl. `src/scripts` 74, Android
app 59, most of the `flexdmd` plugin), E 257 (`third-party/`). List: `../research/vpx_files_licences.csv`.

**Correction:** an earlier count of the same day reported 696/733 and "physics 22/22"; it used a different file
selection. The counts above (strict first-line rule) are the reference; the per-file list
`../research/vpx_files_licences.csv` is the authority for any single file.

## 4. Assets and tables
VPX ready-made tables (`src/assets/*Table*`), images, sounds, logos, ROMs, commercial artwork and trademarks:
**EXCLUDED**. They carry no written licence (so the old licence applies) and contain manufacturers' names and
sounds of unknown origin. We study techniques only and make original resources.


## 5. What we have taken so far
See `SOURCE_PROVENANCE.md` (one row per file) and `VPX_ENGINE_PORT.md`. Summary, 2026-11-29: the VPX table **file
format** and field meanings for the importer, and the **VPX physics engine** translated to GDScript/C++ from 19 VPX
files, every one marked `// license:GPLv3+` both in the studied snapshot and in VPX master `aa9cd017b`
(checked 2026-11-29). Nothing is taken from files without that line (section 7, category D).

## 6. Automatic checks
- **Licence guard** `tests/test_licenze.tscn` (LIC-003, active, in CI): any source naming VPX/VPE/MPF, carrying a
  `license:GPLv3+` line, a "translated/ported from" note or a non-GPL SPDX header must be listed in
  `SOURCE_PROVENANCE.md`, or the test fails.
- **VPX classifier** `tools/classifica_licenze_vpx.py` (VPX-002, offline).
- Planned: SPDX headers in all our files (LIC-002), offline REUSE/ScanCode scan (LIC-004). Our code is never sent to online services for checks.

## 7. Component register (categories A/B/C/D, 2026-11-29)
*These letters classify **components we use or might use**; they are not the per-file letters of section 3
(where A = GPL line, B = own licence, C = not marked, E = third-party library). Rule: only A and B may enter the
repository; C stays out until it is checked; D never enters.*

- **A – reusable**: licence verified, compatible with GPL-3.0-or-later, obligations limited to keeping notices.
- **B – reusable with conditions**: allowed, but with written conditions that must be respected every time.
- **C – to verify**: not used as code or assets until checked; ideas and facts only.
- **D – not to use**: licence missing, non-commercial, unknown or third-party rights.

| Component | Where | Licence | Cat. | Conditions / notes |
|---|---|---|---|---|
| Our editor, runtime, plugin, tools, tests | `addons/`, `tools/`, `tests/` | GPL-3.0-or-later (Themelooh and contributors) | A | header notices; DCO for contributions |
| Example tables and template data | `addons/pinball_editor_2d/tavoli/` | GPL-3.0-or-later (program data) | A | original design |
| Neon Lab music and its generator | `audio/music/neon_lab_gioco.ogg`, `tools/crea_musica_neon_lab.py` | CC0-1.0 / GPL-3.0-or-later | A | made entirely by our code, no samples |
| Godot Engine 4.7.2 | runtime and editor | MIT + component licences | A | ship `LICENSES/Godot-*` with builds |
| godot-cpp (tag 10.0.0-stable, before godot-4.5-stable) | build of `motore_cpp/` | MIT | A | downloaded at build time, not modified |
| Noto Sans/Serif Display | `interfaccia/font/` | OFL-1.1 | A | distributed as separate files, name not reused |
| Freesound sounds (schafferdavid, NeatoEnt; 7 files) | `audio/effects/` | CC0-1.0 | A | credited anyway in `CREDITS.md` |
| VPX physics files marked `// license:GPLv3+` (19 files: `collide`, `collideex`, `physconst`, `hitball`, `hitflipper`, `hitplunger`, `PhysicsEngine`, `gate`, `hittarget`, `kicker`, `plunger`, `spinner`, `kickerHitMesh`, `gateWireMesh`, `PlungerHandler.cpp`, …) | `motore_vpx/`, `motore_cpp/src/` | GPL-3.0-or-later (The Visual Pinball X developers) | B | keep VPX notice in every file, credits in every exported game, row in `SOURCE_PROVENANCE.md`, re-check the GPL line on VPX master **before** translating any new file; residual risk of the historical relicensing recorded in `../LICENSING.md` §3 (pending professional review) |
| VPX default field values | `dati/predefiniti_vpx.json`, `dati/campi_vpx.json` | GPL-3.0-or-later (generated by VPX itself) | B | values only; same notices as above |
| AndroidX libraries | Android builds only | Apache-2.0 | B | keep `LICENSES/Apache-2.0.txt` and notices inside APKs |
| VPX table file format (`docs/VPZ File Format.md`, field meanings) | importer `editor/importa_vpx.gd` | the format document has **no licence line** | C | only the format facts are used (names and meaning of fields, checked against GPL `src/parts/*.cpp`); no text or code copied; to be confirmed in the legal review |
| VPX files with their own licence line (11 files, e.g. `src/shaders/hlsl_glsl/Helpers.fxh`, bgfx shaders, MIT/BSD plugins) | not used | various | C | read each licence before any proposal |
| Visual Pinball Engine, vpx-js | not used | not re-verified in this register | C | ideas and public measurements only |
| AI-generated images or music in a user's table | not in the repository | depends on the service terms | C | the user chooses and declares the licence (`../LICENSING.md` §3.3) |
| VPX files **without** `// license:GPLv3+` (112 in `src`, e.g. `src/input/PlungerHandler.h`, `src/core/Settings_properties.inl`, `src/scripts/core.vbs`) | never | old MAME-like licence (no commercial use) | D | never opened for porting; values formerly read from `PlungerHandler.h` were re-derived from GPL files (`VPX_ENGINE_PORT.md`) |
| VPX ready-made tables, images, sounds, logos, ROMs; third-party `.vpx`/`.vpz` tables (also the local pilot table) | never in the repository | no written licence / third-party rights | D | local tests only, never distributed |
| VPX `third-party/` libraries (48) | not imported | own licences | D (for now) | only after a proposal, a check and a row in `DEPENDENCY_LICENSES.md` |
| Commercial pinball artwork, sounds, trademarks | never | proprietary | D | study of techniques only |
