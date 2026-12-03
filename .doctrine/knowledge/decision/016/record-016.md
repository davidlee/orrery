Decided in SL-002 design (inq-verification, option A; user assent 2026-12-03).

Unit (just test): keys parsing, aliases, Shift+letter normalisation, invalid-key contents (DEC-012/013); keymap bind/unbind/keymap targets (DEC-004/005); reconcile plans incl. changed-target no-op, empty desired destroys all, destroys before creates (DEC-003/007); focus-history operations (DEC-008); contained mailbox items (DEC-009); layer lint checker on fixture packages and the real tree (ADR-003).

Integration (just integration; headless river + foot + wtype from the flake): bound vs unbound key with a focused window (REQ-004 c1); modifiers; REPL rebind takes effect immediately with the same live binding object (REQ-004 c2, REQ-001 c2, DEC-003); unbind; Super+Return / Super+Tab / Super+Shift+Q (DEC-011, DEC-008); invalid key raises in caller and WM stays responsive (DEC-013); failing command reported and next key works (DEC-009). Commands are observed via a test-only recording command.

Manual (recorded): nested river with a physical keyboard: Super+Shift+Q closes, Super+Tab switches. Covers the real Shift path wtype's single-level keymap cannot.

Known gaps: seat arrival/removal not testable headless (one seat, outlives the virtual keyboard, research E2) - unit tests only; river's matching rule verified by source reading (mem.fact.river.xkb-binding-matching).

Test quality (user direction): during the slice, form a view on refactoring the test suite - shared helpers and fixtures, language niceties (macros) to cut boilerplate and plumbing, less brittleness, behaviour over implementation - and act on it in the slice's refactor steps; leftovers go to the backlog.

Rejected: no manual check (B); scripted multi-seat (C) - no known way to make headless river create a second seat.