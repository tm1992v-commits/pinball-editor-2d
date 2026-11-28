# Benchmarks

Only real measurements. How to run: `tools/benchmark.sh [SECONDS_PER_PHASE] [OUT_DIR]` (window needed; automatic
play; phase 1 = one ball, phase 2 = multiball with 3 balls; vsync off so FPS show the real margin).
"Safety" = interventions of the stuck-ball safety rules during the run (goal 0).

## 2026-11-26 – development PC, version 0.34 (dev), 10 s per phase
Device: Linux x86_64, Intel Core i7-7700HQ (8 threads), NVIDIA GeForce GTX 1060, window 546 × 972, 240 physics steps/s.

| Table | Phase | Avg FPS | 1 % low | p99 frame | Physics | Safety |
|---|---|---|---|---|---|---|
| T1 simple | 1 ball | 454 | 226 | 3.1 ms | 0.70 ms | 0 |
| T1 simple | multiball | 407 | 115 | 4.2 ms | 1.37 ms | 0 |
| T2 medium | 1 ball | 244 | 68 | 9.4 ms | 0.74 ms | 0 |
| T2 medium | multiball | 171 | 122 | 6.9 ms | 1.07 ms | 0 |
| T3 complex | 1 ball | 452 | 142 | 6.9 ms | 1.08 ms | 0 |
| T3 complex | multiball | 361 | 137 | 6.9 ms | 1.00 ms | 0 |
| T4 graphics | 1 ball | 149 | 139 | 6.9 ms | 1.08 ms | 0 |
| T4 graphics | multiball | 144 | 143 | 6.9 ms | 1.12 ms | 0 |
| T5 stress | 1 ball | 218 | 63 | 12.8 ms | 1.04 ms | 0 |
| T5 stress | multiball | 188 | **51** | **17.1 ms** | 1.17 ms | 0 |

Readings (data): physics stays ~1 ms per frame in every table. The cost is in drawing: T2 and T5 (targets and
spinners) are the slowest and T5 multiball has its worst 1 % of frames **below 60 FPS even on this PC** – targets and
flippers are redrawn every frame (known, `TECHNICAL_DEBT.md` TD-9). Numbers vary between runs by up to ~30 % (an
earlier run of the same day: T2 246/172, T4 426/222); use several runs before comparing.
Stuck-ball hunt (300 random balls each, `tools/caccia_incastri`): 0 stopped, 0 out, 0 safety interventions on all five.

## Older
| Date | Version | Device | Table | Avg FPS | Notes |
|---|---|---|---|---|---|
| 2026-11-24 | 0.5 | development PC | ready-made table | 149 (after bake; 40 before) | before the monitor existed |

No phone or Raspberry Pi measurement yet (PERF-003, PERF-004).
