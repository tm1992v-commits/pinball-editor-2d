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
See `SOURCE_PROVENANCE.md`. Today: the VPX table **file format** and field meanings for the importer. No VPX
source file has been translated yet.

## 6. Automatic checks
- **Licence guard** `tests/test_licenze.tscn` (LIC-003, active, in CI): any source naming VPX/VPE/MPF, carrying a
  `license:GPLv3+` line, a "translated/ported from" note or a non-GPL SPDX header must be listed in
  `SOURCE_PROVENANCE.md`, or the test fails.
- **VPX classifier** `tools/classifica_licenze_vpx.py` (VPX-002, offline).
- Planned: SPDX headers in all our files (LIC-002), offline REUSE/ScanCode scan (LIC-004). Our code is never sent to online services for checks.
