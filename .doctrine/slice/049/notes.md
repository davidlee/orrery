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
