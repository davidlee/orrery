# Notes SL-002: Key bindings via river-xkb-bindings-v1

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Design triage (2026-12-03, run dr-01a23ab9, rev 11)

- Constraining governance (user confirmed): ADR-001, ADR-002, REQ-001,
  REQ-004 (criteria 1–2; 3 out of scope), POL-001 (zero warnings, authored
  and made required this session), project conventions.
- Open questions: the inquiry map (`doctrine design tree SL-002`). Blocking:
  inq-identity, inq-edit-path, inq-seats, inq-dispatch, inq-layering
  (user-raised: layers and allowed dependencies).
- Risks: river protocol errors end the connection, so reconcile must order
  destroy before create; ISS-003 reload clobbering breaks REQ-001 if a
  protocol system is loaded by hand.
- Assumptions: libxkbcommon loadable by soname at runtime (nativeLibs);
  bindings global bound at connect, before any seat event (research Q4).
- Shaping facts: pressed/released carry no arguments (proxy → entry map
  needed); pressed is always followed by manage_start (research Q3).

## Review passes (pi delegation log)

| pass | who / profile | cost | outcome | pi got wrong |
|---|---|---|---|---|
| design premise re-grep | pi `read` (deepseek-flash) | $0.012, 9 req | all paths/symbols exist; one imprecise design sentence (wm.lisp also sends `river-seat-v1-focus-window`) | nothing found |
| commitment extraction | pi `implement` | $0.083, 35 req | 105 rows (4 implicit); quotes verified verbatim by orchestrator | none found; python3 not on its PATH (used nix store path) |
| ledger satisfaction (2 rounds + resync) | pi `implement` (one session) | $0.055 + $0.013 + $0.061 | full coverage, 108 rows, 30 proofs, 3 variances; orchestrator re-ran coverage check | first pass over-claimed proofs (VT-1 for EX-1, VH-1 for docstring) — caught by plan review |
| plan review `commitments` (RV-004) | pi `judgement`, fresh | $0.059, 21 req | 17 findings: 15 fix-now, 2 tolerated | F-10 severity overstated (major→minor) |
| plan review `sequencing` (RV-005) | pi `judgement`, fresh | $0.067, 18 req | 12 findings incl. 1 blocker (orrery/layers asd): 11 fix-now, 1 tolerated | none found |
| plan re-verify (RV-004 F-18..21, RV-005 F-13..16) | pi `judgement`, continued sessions | $0.007 + $0.009 | 7 VERIFY, 1 REOPEN (RV-005 F-15: ledger C-41 still cited PHASE-04/EX-2); orchestrator fixed C-41 + 2 stale `how` texts | none found |
| sandbox probes (PHASE-01) | pi `read`/`implement` | ~$0.004 | sandbox lacks direnv and the wayland protocol store paths → `.doctrine/state/dev-env.sh` + copied XMLs; unit+lint run, integration cannot (headless river fails) | n/a |
| PHASE-01 T1 package split | pi `implement` | $0.025, 21 req | pure move verified (bodies identical), exports each justified by a user | omitted `orrery.foreign` from every layer's :use (EX-1); fixed by orchestrator |
| PHASE-01 T2 layer tests (red) | pi `implement`, fresh | $0.034, 20 req | 6 VT-1 tests + fixture macro; red with NIL stubs | **inverted fixture layers** in upward-use/upward-import (layer 1 using layer 0, i.e. downward) — red for the wrong reason; caught by T3 worker, fixed by orchestrator. Also orrery-tree-is-clean passed vacuously vs a NIL stub → orchestrator added tree-violations-finds-planted-reference |
| PHASE-01 T3 checker + lint (green) | pi `implement`, fresh (separate from T2) | $0.029, 19 req | all green; VA-1 control passed | `sources-of` counted inherited re-exports as imports (contra its docstring); orchestrator switched to present-symbols. Brief bug (mine): told it `git diff src/` would be empty with T1 uncommitted — cancelled and corrected before any edit |
| PHASE-02 T0 libxkbcommon probe | pi `read` | $0.0005, 2 req | cffi loads libxkbcommon.so.0 under dev-env.sh in the sandbox | none |
| PHASE-02 T1 contract tests (red) | pi `implement`, fresh | $0.028, 14 req | 14 tests (VT-1/VT-2 names + keysym-lookups, key-prints-readably-tagged); red on undefined functions; 6 ambiguities listed, none blocking | `(= #xff0d (keysym-from-name "return"))` errors on the correct NIL — test could never pass; `target-kinds` let-bound the keymap special (tests dynamic, not global, value). Both fixed by orchestrator |
| PHASE-02 T2 implementation (green) | pi `implement`, fresh (separate from T1) | $0.035, 20 req | xkb.lisp, keys.lisp, keymap.lisp, asd, packages; all green first pass; no test edits; open choices listed (report wording, keysym-name NIL on invalid, unbind returns same keymap) | none found |

## PHASE-01 verification (VA-3, 2026-12-03, orchestrator)

- `just test`: 79 checks, 0 failures; VT-1 names present: upward-use-is-a-violation, upward-import-is-a-violation, downward-and-unknown-ignored, qualified-upward-reference-found, orrery-tree-is-clean, facade-exports-public-api (+ tree-violations-finds-planted-reference).
- `just integration`: 4 checks, 0 failures; VT-2 layout-reaches-windows-and-reloads-live passes after the split.
- `just lint`: 0 warnings, 0 layer violations.
- VA-1: appended `(orrery.session:call-in-wm …)` to src/model/geometry.lisp → lint exit 1, `layer: …/src/model/geometry.lisp: orrery.session:call-in-wm`; restored → 0. An upward `:use` in packages.lisp is caught earlier by the reader (package not yet defined), as design § The layer check expects.
- VA-2: packages.lisp, orrery.asd, t/package.lisp read against EX-1/EX-3/EX-6: conform (after adding orrery.foreign uses). The facade docstring's defkeymap bullet waits for PHASE-04 (no keymaps yet).
- Facade docstring: fresh image once after the split (DEC-015). Memory path scopes repointed to new file locations.

## PHASE-02 verification (VA-1, 2026-12-03, orchestrator)

- `just test`: 240 checks, 0 failures. Each VT-1/VT-2 name run by name via `fiveam:run!` → T: parses-modifiers-and-keysym, modifier-names-are-aliases, keysym-aliases-are-one-key, shift-letter-normalised, invalid-key-reports-token, key-string-round-trips, parse-key-accepts-a-key; bind-then-lookup, bind-replaces-target, unbind-removes-and-is-idempotent, keymaps-are-values, target-kinds. (FiveAM prints names only on failure.)
- `just integration`: 4 checks, 0 failures. `just lint`: 0 warnings, 0 layer violations. (`doctrine check gate`: no `gate` recipe in the justfile; gates run directly.)
- Negative controls: Shift lowering removed → shift-letter-normalised, parse-key-accepts-a-key, key-prints-readably-tagged red; keymap-bind appending instead of replacing → bind-replaces-target, keymaps-are-values red. Restored → green.
- Gotcha: ASDF compares source and fasl dates at one-second resolution; an edit in the same second as the last compile is not recompiled (first control run looked green and a restore looked red). Sleep >1 s between mutate/restore and test.
- parse-key docstring read against EX-2: Super+exclam, Super+Shift+1, Super+plus present.
- Open for audit: a NIL target passes keymap-bind's (or symbol function) check, and keymap-lookup cannot tell it from unbound (design-level). target-kind reads symbol-value (dynamic), the design says "global value" — same for REPL use; the test sets the global value.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-03 · PHASE-02 complete · next /phase-plan PHASE-03

### Produced
- PHASE-02: src/foreign/xkb.lisp, src/model/keys.lisp, src/model/keymap.lisp, t/keys.lisp, t/keymap.lisp
- PHASE-01: src/packages.lisp (7 packages), src/<layer>/ moves, scripts/layers.lisp (orrery/layers), lint layer check, t/layers.lisp
- Scope: slice-002.md (ceeebcb2; revised in design, uncommitted)
- Research: research/research.md (gitignored; E1–E4 in research/raw/experiments.md; gliver survey research/raw/gliver-survey.md)
- ISS-003: reloading a generated protocol system replaces orrery's handlers
- Design inquiry (15/15 resolved): DEC-003..DEC-016
- Governance: POL-001 (required), ADR-003 (accepted)
- Backlog: IMP-006 (modes), IDE-001 (overlays)
- docs/GLIVER-VS-ARGEN.md (pi-prepared comparison; stays in docs/ per user)
- design.md (locked, run dr-01a23ab9 rev 63); RV-003 design review (conducted, F-1..F-3 verified)
- plan.toml (6 phases; order 01,02,03,04,06,05), plan.md, commitment-ledger.toml (108 rows, 30 proofs, 3 variances)
- RV-004 (plan review: commitments, F-1..F-21), RV-005 (plan review: sequencing, F-1..F-16): all verified, both concluded

### Learned
- mem.fact.orrery.pi-sandbox-dev-env: pi sandbox needs .doctrine/state/dev-env.sh; integration is orchestrator-only
- mem.fact.wayland.protocol-reload-clobbers-handlers (E4)
- mem.fact.orrery.agent-shell-dev-env: run just/sbcl via `direnv exec .`
- mem.fact.river.xkb-binding-matching (river source; bind base keysym + Shift)
- mem.fact.orrery.doctrine-reservation-fallback
- mem.fact.doctrine.design-apply-same-submission-refs
- research.md § Experiments: wtype drives headless river's virtual keyboard into xkb bindings (Q1 settled)

### Open
- Further design review: none needed (2026-12-03). RV-003 (GPT, cross-checked by pi) verified F-1..F-3; residual risk is empirical, not design: first red integration run must confirm wtype Shift path, cat-in-foot line delivery, and that skipping the focus_window request makes the client-side focus test fail (F-3 negative control).
- Next: /phase-plan PHASE-03 (seats, focus history, contained mailbox; integration harness), then /execute via /pi-orchestrate. PHASE-01 VT-2 reads UNATTRIBUTABLE by design (unchanged regression test)
- Audit candidates (PHASE-02): NIL target accepted by keymap-bind; target-kind uses symbol-value not the global value
- Raiser acts (verify/conclude) by the orchestrator need the user's explicit permission (classifier block on RV-003; user granted for RV-004/RV-005 2026-12-03)
- Plan assumptions to verify at first red run: cat-in-foot (PHASE-03), river accepts 2nd WM connection after stop (PHASE-04 keymap-survives-restart, fallback stated), wtype Shift path (PHASE-06 shift-binding-fires)
- User ruling 2026-12-03 (RV-003 F-2): defkeymap resets on reload (defparameter semantics), not seed-once
- DEC-008 unverified: river accepting two seats focusing one window
- Test-helper review during the slice (DEC-016)
