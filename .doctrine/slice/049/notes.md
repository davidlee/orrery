# Notes SL-049: Stop cleanly, restart cleanly: the session ends whatever river does, and a restart leaves nothing broken

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-23 · design (research done) · fb0a7bc4

### Produced
- SL-049 scope — RFC-009 theme A1 cut to five items by the user (commit 21f860f1)
- SL-049 research — `.doctrine/slice/049/research/research.md` (gitignored; raw threads in `research/raw/`)

### Learned
- SL-049 research C5 — ISS-059's cause: noctalia recreated its surfaces in the restart gap (no WM bound), after a DRM hotplug at 08:46:16; river keeps mapped surfaces on WM disconnect (river `WindowManager.zig:137-160`)
- SL-049 research C1 — a last-resort stop can wake the WM thread with a river reply (sync), keeping ADR-002
- SL-049 research F9 — the launcher runs on every restart (init loop), not once; the loop is serial
- mem.fact.orrery.layer-shell-startup-race — river closes layer surfaces mapped with no WM bound; unchecked on WM disconnect (ISS-059's likely case)
- mem.fact.river.stop-inert-seats — `stop` makes every seat inert before the sequence finishes

### Open
- SL-049 OQ-1 — last-resort stop with no manage sequence; touches ADR-002
- SL-049 OQ-2 — re-request bound for an unwinding stop phase
- SL-049 OQ-3 — every wait in `main`'s cleanup bounded, so SIGTERM can be ignored
- SL-049 OQ-4 — stale vs live socket at launch
- SL-049 OQ-5 — cause evidenced (research C5); fix lives in `~/.config/river/init` (needs the user)
- mem.fact.orrery.layer-shell-startup-race — its "unchecked" line is answered (research R1); update it

## Scoping observations (2026-12-23, read in code at 21f860f1)

- ISS-021 is partly mitigated since it was raised: the drain re-requests a
  sequence when a message unwinds it, unless the phase was already `:stopped`
  (`src/wm/wm.lisp:423-428`, `:on-stranded`). Not covered: an unwind in
  `clear-ended-drags` (runs before the drain) or inside `leave-for-stop`.
- ISS-020's line cite is stale: `stop` is `src/session/session.lisp:270-284`;
  the teardown's own CAS of `*wm*` is at `:179`.
- `main`'s cleanup: `src/session/main.lisp:84-115` (saver, then socket, then
  `sb-ext:exit :timeout 2`).
- `~/.config/river/init:81-100` restarts orrery while river lives; after a
  failure it rebuilds the tools before the next start, so a restart after a
  crash is slow (why RSK-013 went post-v1). noctalia starts once, at
  `:49-56`, after the first "orrery: managing" line.

## Design surface triage (2026-12-23, design run dr-01a29e75)

Evidence: `research/research.md` (cited below by its ids F*, R*, C*).

Open questions (design inquiry nodes):
- OQ-1 last-resort stop: how the WM thread learns of a stop with no manage
  sequence. Lead: flag + `wl_display.sync` wakeup, WM thread sends `stop` (C1).
- ISS-020 report: what a stop that cannot finish returns, and `*wm*` kept (F1, C2).
- OQ-2 re-request bound for an unwinding stop sequence, and its sites (F5, C3).
- OQ-3 SIGTERM during `main`'s cleanup: masking mechanism, and each wait bounded (F6, F7).
- OQ-4 stale socket at launch: where the probe lives, what proves stale (F8, F9, C4).
- OQ-5 noctalia restart in `~/.config/river/init` (C5). User agreed to change the
  init on 2026-12-23 ("yes, i agree").
- Test seams: a stop with no manage sequence needs an orrery seam (C6).

Risks:
- A last-resort `stop` skips DEC-062's first phase: river's key-eating flag
  survives `stop` and a cancel applies only at `manage_finish`, so one key may
  be eaten after it (memory: river's key-eating flag).
- Ignoring SIGTERM makes a hung cleanup need SIGKILL; holds only if each
  mutex holder never blocks while holding (F7).
- A refused connect on a regular file: check the socket type first (C4).

Assumptions:
- River answers `wl_display.sync` while it withholds manage sequences (river's
  core protocol is outside the WM state machine; inferred, R6).
- The init loop is serial, so no orrery from it is alive at launch (F9).

Shaping decisions to make: OQ-1 mechanism; bound form; signal mechanism;
stale-probe home; init shape.

Constraining governance: ADR-002, ADR-003, REQ-027, REQ-028, REQ-032, DEC-062,
DEC-121, DEC-197/203, DEC-204, DEC-298/303, ASM-003, STD-004, STD-005.
Amendment candidates at reconcile: DEC-062, DEC-121, REQ-027, SPEC-001 § Shutdown,
`docs/control-socket.md:512`.

## Design review passes (2026-12-23)

RV-284, one adversarial pass by orrery.73 (Codex) on design rev 40: F-1..F-3
blockers (shutdown claim vs natural cleanup; non-positive join timeout; R4's
oracle), F-4 minor (re-request accounting beside on-stranded), F-5 nit (cleanup
bound row). All fixed and verified at rev 45; pass concluded.

No further pass is needed. The pass covered every section against the code and
the accepted decisions, and both mechanisms that are new to SBCL (exit on main's
thread, the shutdown claim) were checked by probe. What a further pass would
probe: R1's way of withholding sequences and R4's observable, both left to the
plan by design; the plan's own review covers them.
