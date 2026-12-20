# RSK-012: Quick click on a drag binding can leave a stuck pointer grab (no op_release)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by the Opus review of SL-012 PHASE-06 (C4, 2026-12-06), from river's
source (Nix store copy of river-0.6.0-dev; line numbers are that copy's).
Evidence, not yet observed live.

- A bound pointer press puts river's cursor in `.ignore` mode (Cursor.zig
  ~L478-485). A release in `.ignore` mode with no button held returns to
  `.passthrough` and schedules no `op_release` (~L547-555); `op_release` is
  scheduled only for a release in `.op` mode (~L558-560).
- `Seat.manageFinish` starts the op whether or not a button is still held
  (~L1162-1168).
- So if the button is released before the `manage_finish` of the press's
  sequence (river batched the release before `manage_start`, or orrery was
  slow: GC, busy mailbox), `op_release` never comes. River keeps the grab;
  orrery's drag stays running and guard 3 blocks every drag until liveness
  breaks (a tree edit, a context switch, a lock).
- The design premise "every grab has a release" (§ The drag session → Start,
  guard 1) does not hold in this window.

Candidate fix (needs a decision): end the drag also on the starting pointer
binding's `released` event (post `drag-finish`; it is idempotent). That
contradicts DEC-010 ("a drag ends on op_release, never on a binding's
released"), so it needs the user's ruling and a DEC-010 amendment. PHASE-09's
headless gesture test could add a press-and-release-in-one-flush case to
measure it.

## Measurement (SL-012 PHASE-09, C5, 2026-12-07; host, headless river 0.6.0-dev)

Throwaway test in a scratch copy (not committed): two windows side by side,
`Super+MouseRight` bound to `drag-resize`, Super held, pointer moved to 10 px
inside the left tile's right edge and the seat's pointer-position awaited;
then the virtual pointer sent the press, the release and a frame in ONE
flush. Three runs, identical results:

- `op_release` arrived: one manage sequence carried `(op_delta 0 0)` then
  `op_release`. River had started the op, so the release was handled in
  `.op` mode, not `.ignore`.
- The seat's drag slot was NIL once the WM went quiet and after one more
  sequence. The divider did not move (640).
- A subsequent press 5 px left started a drag from its own start; its moves
  gave `op_delta -100 0` and an `op_release` in the release sequence; the
  divider moved 640 → 540; the slot cleared.

So a press and release in one client flush do not reproduce the stuck grab
on this host. This does not refute the risk: the window in the source
reading is the WM's manage sequence finishing after river processed the
release (orrery slow: GC, busy mailbox), which one client flush does not
force. Not measured: a delayed manage_finish (would need a WM-side stall).

## Hands-on attempt (2026-12-08)

The user tried to provoke it in a live session by hand and could not: no stuck
drag, no state where every drag is refused. Consistent with the flush
measurement above rather than new evidence — the window needs the WM's manage
sequence to finish *after* river has handled the release (a stall: GC, a busy
mailbox), and a human hand cannot time that. The risk stands, unrefuted and
unreproduced by anyone; what would settle it is a way to delay `manage_finish`
on demand.

## Source reading (2026-12-15, river dba7e0e)

The window described above looks unreachable for a mouse. `PointerBinding.pressed`
calls `dirtyWindowing`, and `Seat.processEvents` handles no queued event while
`scheduled.dirty` is set or the WM is not idle. `Seat.manageFinish` starts the op
before the WM is idle again, so the release is handled in `.op` mode however slow
orrery is. This agrees with the measurement. It is a reading, not a test with a
delayed `manage_finish`.

SL-036 PHASE-10 (2026-12-17): a click on a float's bar, shaded or open, goes through the same operation, so in this window
a click would leave the float held, and a shaded one unopened, until the next press and release. Not observed.

SL-036, checkpoint 2 (2026-12-17, RV-243 F-1, Codex, from river's source; not observed): a touch can reach it. A tap on a float's bar starts the
same pointer operation when the pointer happens to rest on that float, and lifting the finger sends no `op_release`. The float then follows the pointer until the
next click ends the operation. Older than SL-036 for an open float's title; a shaded float also stays shaded until then. River does not say
whether a press was a touch.

SL-036 audit (2026-12-18, RV-246 F-6): the user accepted the touch case as a known limit. A touch that presses a bar while
the mouse holds a float takes the place of the mouse's press, and a touch on a float's bar starts a hold that only the mouse
ends. SL-036's design records it (§ When each one acts). The risk stays open for the mouse case above.

## Update 2026-12-18 (SL-040 design run)

Confirmed against the current river source (`~/.local/src/river`): `op_start_pointer`
starts the op with no check of held buttons (`river/Seat.zig:1198-1204`); `op_release`
is scheduled only by a release during `.op` mode (`river/Cursor.zig:570-573`). While
stuck, no client has pointer focus (`Cursor.zig:548`). DEC-376 closes the race for
bar presses (a chrome `wl_pointer` release ends a hold whose button is up); the
`Super+MouseLeft` binding's race remains, with the DEC-010 question above.

## Refuted (2026-12-18, SL-040 drafting; user ruling on DEC-376's amendment)

Current river (`~/.local/src/river` ad1de75, 2026-12-17) queues input while a manage
sequence is pending: `queueEvent` processes only when the WM is idle, and
`mayProcessEvent` stops once a sequence is scheduled (`river/Seat.zig:495-560`). A bound
press (`PointerBinding.pressed`, `river/PointerBinding.zig:122-128`) and a chrome press
(`interact`, `river/Seat.zig:800-803`) both schedule one, so the release stays queued.
Input resumes only after the transaction commits and `cursor.updateState` has applied the
op (`river/WindowManager.zig:548-563`); the release is then handled in `.op` mode and
schedules `op_release`. Orrery starts the op in the press's own sequence (`start-drag`,
`act-on-presses`), so the window this risk describes does not open. To close at SL-040's
reconcile. The real hazard found instead: a touch interaction on chrome
(`river/Seat.zig:732`) with no pointer button held; DEC-376 as amended.

## Closed (SL-040 reconcile, 2026-12-20)

Refuted by river's input queue, as above (DEC-376). The touch hazard is gone too: a bar
takes a hold only for a left press its chrome pointer recorded.
