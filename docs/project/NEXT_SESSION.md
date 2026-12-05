# Next session – handover

*Overwritten at the end of every session (max ~60 lines). Only the current position and the next action.
State: `PROJECT_STATE.md` · decisions: `PROJECT_DECISIONS.md` · tasks: `TASK_BOARD.md` · how agents work:
`AGENT_WORKFLOW.md`. Past sessions are in `history/` (not read unless the maintainer asks).*

## Where we are (2026-12-05 evening, work in progress = 0.37-dev, branch `g6-deepseek`)
Full VPX import ("R3") of the pilot script rules is complete (see `history/` for 04-05/12 morning). Today, after the
owner tested the pilot on the phone (VPX engine), the script-driven mechanics reported were fixed and verified
(`tools/prova_tutto.sh` 17/17 on a re-imported copy, the study bake, `--motore=vpx`):
- Script timers and script-enabled holes: spinning disc only after its target, the disc hole holds the ball 4 s, then
  one more ball; purple platform light follows the disc timer – 420a577.
- Fields (magnets, new "spin" field for turntables) now act with the VPX engine too; magnet holds 1.5 s – b760eb4.
  Turntable speed `GIRO_VEL` is an ESTIMATE (not measured).
- Two-state script mechanisms (centre ramp up/down from Subs changing `Collidable`/`Enabled`), conditions on several
  lights, timer→body link, a hole that holds 5 s and kicks back with one more ball; parts that already have a rule are
  skipped and declared – 92c257c.
- Score display styles (R12A): 8 styles as data (`interfaccia/tabellone_stili.gd`), per-table overrides, editor
  picker with previews and edit controls, effects rebuilt only when the score changes; tables without a style draw
  exactly as before (pixel-identical).

## NEXT (in this order)
1. Owner feedback on the 8 score display styles (photos) and on the new phone build; small overlaps of the small
   lines under the score in the light/minimal/retro styles.
2. Not yet in 2D: the metal ramp graphic does not rotate (3D-only part); the skill-shot wall mechanism is hooked but
   not tested in a guided game.
3. Script items still declared, not played: random award / extra ball, follow-the-lights, some target raises, 14
   lights, 3 still parts, DMD content.
4. Rules piece 5: other mode forms on the other study tables.
5. Attract mode sequences cost ~0.8 ms/frame: make them lighter (only recompute on change).
6. Small: sensor on a non-imported ramp says "raised floor"; `quota_pallina` returns 0 with the editor engine; Missions
   tab is a short strip. Phase A leftovers: CFG-001 (export filter misses `config/gioco.cfg`), IMP-005, MEM-003, PERF-007b.

## How to verify
`GODOT=… PE2D_PACK_STUDIO=<study pack> nice -n 10 bash tools/prova_tutto.sh --tavolo_file=<copy of the pilot>` (never the
real project file). Re-import a copy with `tools/importa_copia.tscn -- --pack=… --cottura=<study bake> --motore=vpx --out=…`.
Game checks: `--punti_tavolo`, `--bonus_tavolo`, `--regole_vpx`, `--attesa` print expected vs given values.
Concurrent runs are isolated (each run has its own `user://`).

## Rules that must not be broken
- Only VPX files with `// license:GPLv3+` are used; every engine part updates `docs/licensing/VPX_ENGINE_PORT.md`;
  every file naming VPX is declared in `docs/licensing/SOURCE_PROVENANCE.md`.
- No third-party tables or assets in the repository. Physics is never tuned by guess.
- Push to GitHub, releases and game exports only with the owner's OK.
- One coding agent at a time; never `pkill`; wait on the process id, not on its output file.
