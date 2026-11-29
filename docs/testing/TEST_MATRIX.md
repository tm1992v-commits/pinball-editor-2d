# Test matrix

## A. Suites
| Suite | What it covers | Command (from the project root) |
|---|---|---|
| Licence guard | every source naming an external project is in `SOURCE_PROVENANCE.md` | `godot --headless --path . res://tests/test_licenze.tscn` |
| Physics (brief) | the 11 cases of `PHYSICS_TESTS.md` §A, benchmark tables, monitor statistics | `godot --headless --fixed-fps 60 --path . res://tests/test_fisica.tscn` |
| Editor | commands, undo/redo, save/reopen, shapes, levels, crossings, importer, export checks | `godot --headless --path . res://tests/test_editor.tscn` |
| Engine | physics: rebounds, targets, gates, tunnelling, ramps | `godot --headless --fixed-fps 60 --path . res://tests/test_motore.tscn` |
| Mission blocks | interpreter, templates, timers inside missions | `godot --headless --fixed-fps 60 --path . res://tests/test_mattoncini.tscn` |
| Acceptance | every piece in real play, with drawing | `godot --path . res://tests/test_collaudo.tscn` (window or virtual screen) |
| Release | export packages | `godot --headless --path . res://tests/test_rilascio.tscn` |
| Bake package | manifest, SHA-256 integrity, result «riuscita / con avvisi / parziale / non riuscita» (`../BAKE_PACKAGE_FORMAT.md`) | `godot --headless --path . res://tests/test_pacchetto.tscn` |
| Plugin install | the plugin in a brand-new empty project: import, enable, autoloads, game starts, disable, re-enable | `tools/prova_plugin.sh /path/to/godot` |
| VPX bench | VPX engine against shots recorded in VPX (GDScript and native part) | `godot --headless --path . res://tools/banco_vpx.tscn -- --cottura=BAKE --misura=SHOTS.json` (needs a bake you may use) |

Results: `../project/REGRESSION_STATUS.md`.

## B. Kinds of test required by the brief
| Kind | Where | Status |
|---|---|---|
| Functional (create, edit, save, close, reopen, export, debug, ball interaction, collisions, events, drawing) | editor + acceptance | covered; mapping per element: §C |
| Integration (many objects together) | acceptance, stuck-ball hunt on full tables | covered on ready-made tables |
| Regression | all suites before and after every change | rule |
| Performance | `PERFORMANCE_TESTS.md`, `tools/benchmark.sh` | PC measured; phone and Pi missing |
| Licence | `tests/test_licenze.tscn` | active, in CI |

## C. Element matrix (task ELM-001)
Conditions: 1 editor · 2 properties · 3 saved · 4 exported · 5 runtime · 6 physics · 7 tested · 8 documented in the
manual · 9 licence recorded. Cells are filled only after checking code and tests; "?" = not checked yet.

| Element | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 |
|---|---|---|---|---|---|---|---|---|---|
| Flipper | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Bumper | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Slingshot / rubber segment | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Standup target / bank of targets | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Drop target row | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Spinner | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Rollover / sensor | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Kicker / hole / scoop / drain hole | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Plunger | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| One-way gate | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Diverter (playfield / ramp) | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Magnet, gravity well | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Captive ball | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Door / moving bar | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Wall, post, island | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Ramp, wire ramp, conveyor ramp | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Raised playfield, gap | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Light, light show | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Element from image | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Ball trough, flasher, timer, light sequence | no | no | no | no | no | no | no | no | – |
