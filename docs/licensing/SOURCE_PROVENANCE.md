# Source provenance

One row for every piece of our code that comes from, translates, or follows an external source. A new external
source **must** get a row here in the same commit (guarded by LIC-003). Keep the original notices in the file header.

| # | Our file | Origin repository | Commit / version | Original path | Authors / copyright | Licence | What was taken | Our changes | Obligations |
|---|---|---|---|---|---|---|---|---|---|
| 1 | `addons/pinball_editor_2d/editor/importa_vpx.gd` | https://github.com/vpinball/vpinball | 10.9.0 (commit: VPX-001) | `docs/VPZ File Format.md`, field meanings from `src/parts/*.cpp` (incl. the rule own values / physics material of `SetupHitObject`, 2026-11-28), unit scale from `src/physics/physconst.h` | Visual Pinball team and contributors | GPL-3.0-or-later (files marked `// license:GPLv3+`) | file format and meaning of the fields; the conversion code is written from scratch in GDScript | our own conversion to editor pieces; shapes, positions and per-part physics values (data), no 3D objects, images, sounds or scripts | credit in `CREDITS.md`; source available (GPL); notice in the file header |
| 2 | `addons/pinball_editor_2d/motore_vpx/urti_vpx.gd`, `motore_cpp/src/statici_vpx.cpp`, `motore_cpp/src/statici_vpx.h`, `addons/pinball_editor_2d/motore_vpx/palla_vpx.gd`, `addons/pinball_editor_2d/motore_vpx/paletta_vpx.gd`, `addons/pinball_editor_2d/motore_vpx/pezzi_vpx.gd`, `addons/pinball_editor_2d/motore_vpx/fisica_vpx.gd`, `addons/pinball_editor_2d/motore_vpx/carica_vpx.gd`, `addons/pinball_editor_2d/motore_vpx/buca_vpx.gd`, `addons/pinball_editor_2d/motore_vpx/mesh_buca_vpx.gd`, `addons/pinball_editor_2d/motore_vpx/bersagli_vpx.gd` | https://github.com/vpinball/vpinball | fork commit 3cb7d51 (VPCommunity) | `src/physics/PhysicsEngine.cpp`, `collide.cpp`, `collide.h`, `collideex.cpp`, `collideex.h`, `hitball.cpp`, `hitflipper.cpp`, `hitplunger.cpp`, `physconst.h`, `src/parts/gate.cpp`, `spinner.cpp`, `plunger.cpp` (PhysicSetup), `src/parts/kicker.cpp`, `src/parts/hittarget.cpp`, `src/meshes/kickerHitMesh.h` | The Visual Pinball X developers | GPL-3.0-or-later (files marked `// license:GPLv3+`) | physics engine: hit objects, ball, flipper, spinner, gate, plunger, kicker, hit/drop targets, simulation loop | rewritten in GDScript as it is (D-031); grid instead of quadtree; loader from our bake format | notice in every file header; credit in `CREDITS.md` and in the game credits; source available (GPL) |
| 3 | `motore_cpp/vpx_originale/vpx/**` (copied unchanged), `motore_cpp/vpx_originale/vpx/core/def_fisica.h` (extract) | https://github.com/vpinball/vpinball | master `aa9cd017b` (identical blobs; our fork fd4f548) | `src/physics/collide.cpp`, `collide.h`, `collideex.cpp`, `collideex.h`, `hitball.cpp`, `hitball.h`, `physconst.h`, `src/math/math.cpp`, `math.h`, `vector.h`, `matrix.h`, `bbox.h`, `MeshUtils.h`, `src/core/def.h` (math helpers) | The Visual Pinball X developers | GPL-3.0-or-later (files marked `// license:GPLv3+`) | the original C++ hit objects and ball code, compiled as they are | none in the copied files; our own replacement headers in `motore_cpp/vpx_originale/collegamenti/` and bridge `ponte/` | keep the files unchanged with their notice; credit; source available (GPL) |
| 4 | `motore_cpp/vpx_originale/terze_parti/sse2neon.h` | https://github.com/DLTcollab/sse2neon (as shipped in VPX `third-party/include`) | as in VPX master | `sse2neon.h` | SSE2NEON Contributors | MIT | SSE → NEON translation for ARM builds | none | keep the MIT notice inside the file |

## Files that name an external project without taking its code
Ideas, public measurements, physical constants, user-interface text or tools that only *read* external files.
No source code was copied or translated into these files (checked 2026-11-26). The licence guard
(`tests/test_licenze.gd`) requires every file that names an external pinball project to be listed here or above.

| Our file | External project | What it refers to |
|---|---|---|
| `addons/pinball_editor_2d/motore_vpx/script_vpx.gd` | VPX | reads the table script (VBScript) and recognises its physics rules (speed limiter, part rules, kicker kicks «Name.Kick angle, force»); our own code, nothing taken from the script library |
| `addons/pinball_editor_2d/motore/tavolo_vpx.gd`, `addons/pinball_editor_2d/motore/main.gd`, `addons/pinball_editor_2d/editor/simulatore.gd`, `addons/pinball_editor_2d/editor/progetto_editor.gd`, `addons/pinball_editor_2d/editor/editor.gd` (VPX engine switch) | VPX | our own code: connects the game (rules, lights, drawing, controls) to the rewritten VPX engine; no VPX code beyond the engine files listed above |
| `tools/banco_vpx.gd` | VPX | test bench comparing our engine with shots played in VPX (numbers only) |
| `addons/pinball_editor_2d/motore/pallina.gd` | VPX, VPE | rebound falloff idea and reference numbers (rubber 0.80, falloff 0.30) used to tune our own formula; ramp friction REWRITTEN in GDScript from VPX GPLv3+ `src/physics/hitball.cpp` (HandleStaticContact/ApplyFriction: static rolling friction capped by mu·N, wall friction in curves), 2026-11-28, D-028 |
| `addons/pinball_editor_2d/motore/binario.gd` | VPX, VPE | physics fact: a rolling sphere climbs with 5/7 of g; ramp Coulomb friction coefficient and plan curvature for the VPX friction rule (D-028) |
| `addons/pinball_editor_2d/motore/tavolo_fisico.gd` | VPX, VPE, MPF, a commercial game (studied) | ramp entry only from its own level; slingshot segment with parabolic kick; magnet hold/release times (1.5 s / 0.5 s) and attraction fields as ideas |
| `addons/pinball_editor_2d/editor/curve_editor.gd` | VPX, VPE | idea of "drag points" (smooth/sharp points with slingshot segments) |
| `addons/pinball_editor_2d/grafica/vista_2d.gd` | VPE | idea: rubber drawn in two poses when hit |
| `addons/pinball_editor_2d/editor/editor.gd` | VPX | menu text of the table importer |
| `addons/pinball_editor_2d/editor/progetto_editor.gd` | VPX | command that calls the importer (`addons/pinball_editor_2d/editor/importa_vpx.gd`) |
| `addons/pinball_editor_2d/editor/schede.gd` | VPX | property text of the kicker |
| `addons/pinball_editor_2d/editor/importa_cottura.gd` | VPX | reads the files written by our own 2D export (play2d.json, PNG layers, camera matrices); no VPX code; skips hidden script-driven parts by name |
| `addons/pinball_editor_2d/editor/pacchetto_cottura.gd`, `tests/test_pacchetto.gd` | VPX | checks the versioned bake package (manifest, SHA-256 integrity, result «riuscita / con avvisi / parziale / non riuscita»); only mentions the VPX engine physics file of our own bake format; our own code, no VPX code |
| `addons/pinball_editor_2d/editor/importa_tabellone.gd` | Visual Pinball / B2S | reads the backglass image from a .directb2s file (public XML format, base64 image); no B2S or VPX code |
| `addons/pinball_editor_2d/editor/luci_script_vpx.gd` | VPX | reads the table script as plain text (light names, routine names, collections) to choose our own light rules; no VPX code, nothing executed |
| `addons/pinball_editor_2d/editor/meccaniche_script_vpx.gd` | VPX | reads the table script as plain text (walls removed/restored by trigger routines, rotations in timers) to create our own doors and spinning decorations; no VPX code, nothing executed |
| `addons/pinball_editor_2d/editor/fisica_vpx.gd` | VPX | reads numbers only: physics parameters written by our own 2D export (`editor2d.json`) and results of test shots played in the real table (`misura2d.json`: ball position/speed and flipper angle over time); turns them into values of our own engine (gravity, measured flipper motion curve, bumper/slingshot exit speeds, flipper angles); no VPX formula or code |
| `tools/misura_affiancata.gd` | VPX | side-by-side measurement: plays the same test shots in our engine and compares results with the numbers measured in VPX; searches our own "flipper load" value by bisection; no VPX code |
| `addons/pinball_editor_2d/motore/parametri.gd` | VPX | comment only: table physics values may come from measurements made in VPX; no VPX code |
| `tests/test_fisica.gd` | VPX | comment only: the default gravity was measured in VPX; no VPX code |
| `addons/pinball_editor_2d/editor/modelli_missioni.gd` | VPX | only reads the `vpx` field (original part name kept by the converter) to recognise a hole by its name; our own code |
| `addons/pinball_editor_2d/interfaccia/hud.gd` | VPX | only mentions the VPX backglass as one possible source of the scoreboard image; our own code |
| `addons/pinball_editor_2d/grafica/cotto.gd` | VPX | comment: baked frame images usually come from the VPX 2D export; the frame format and drawing are ours |
| `addons/pinball_editor_2d/editor/guida_pezzi.gd` | VPX, VPE | built-in tips based on general pinball design rules |
| `tests/test_motore.gd` | VPX | reference numbers for the falloff test |
| `tests/test_editor.gd` | VPX | tests of the importer |
| `tests/test_licenze.gd` | VPX, VPE, MPF | this guard (names the projects it looks for) |
| `tools/misura_rimbalzi.gd` | VPX | measurement made before choosing the falloff |
| `addons/pinball_editor_2d/editor/copertura_vpx.gd` | VPX | import coverage report: compares each pack value with VPX defaults; field names from VPX `utils/JSONSerializer.cpp` (GPLv3+), no code copied |
| `tools/rapporto_copertura.gd` | VPX | command-line coverage report for any VPX pack (uses `addons/pinball_editor_2d/editor/copertura_vpx.gd`) |
| `addons/pinball_editor_2d/dati/predefiniti_vpx.json`, `addons/pinball_editor_2d/dati/campi_vpx.json` | VPX | data generated from VPX (GPLv3+) itself: default value of every field (`-Convert` of empty parts) and field categories from the VPX source; values only |
| `addons/pinball_editor_2d/editor/licenze_progetto.gd` | VPX | credit entry only: writes the VPX copyright notice into every exported game's `CREDITS.md` and `LICENSE_MANIFEST.json` |
| `addons/pinball_editor_2d/interfaccia/menu.gd` | VPX | credit page only: shows the VPX copyright notice in the game's CREDITS pages |
| `tools/misura_magnete.gd` | VPX | calibration by MEASUREMENT only: our magnet («attira» in `addons/pinball_editor_2d/motore/tavolo_fisico.gd`) is compared with ball paths recorded in VPX on our own test table; VPX magnets live in `core.vbs` (category C, NOT GPL): never copied or translated |
| `addons/pinball_editor_2d/editor/meccaniche_script_vpx.gd` (magnets) | VPX | reads which parts and numbers a table script gives to `cvpmMagnet` (sensor, strength, timer): text of the table, no VPX code |
| `tools/classifica_licenze_vpx.py` | VPX | offline tool that reads a VPX checkout to classify licences (writes `../research/vpx_files_licences.csv`) |

Other editors studied for ideas only: listed in `../research/VPX_RESEARCH.md`.
| `motore_cpp/src/register_types.cpp`, `motore_cpp/SConstruct`, `addons/pinball_editor_2d/motore_vpx/pinball_vpx.gdextension` | godot-cpp (https://github.com/godotengine/godot-cpp, tag godot-4.5-stable) | build and registration of the native library; godot-cpp is MIT (Godot Engine contributors), downloaded at build time, not modified |
| `addons/pinball_editor_2d/plugin.gd` | VPX | our own code: the EditorPlugin only mentions the VPX engine in its description; no VPX code |
| `addons/pinball_editor_2d/audio/music/neon_lab_gioco.ogg`, `tools/crea_musica_neon_lab.py` | our own (no external source) | example music of the "Neon Lab" table, composed and synthesised entirely by the script (no samples, no third-party material); music CC0-1.0, script GPL-3.0-or-later; rebuild with `python3 tools/crea_musica_neon_lab.py out.wav` |
