# Review RV-307 — reconciliation of SL-053

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Conformance audit of the implemented slice, PHASE-01 to PHASE-11. Surface: the jj
workspace `sl-053` at `df9eb9f5`, whose code is that of `main` (`5658ef59`), and the
personal config in the `$HOME` repository at `e0c79d47`.

Lines of attack:

- **The library stands alone.** `orrery/projects` never reaches the window manager, writes
  nothing on load, and hands out nothing that can change a snapshot.
- **Publication.** A failed, stale or discarded load changes neither the registry nor an
  export; TOML goes before JSON, and the registry last.
- **The host.** No declaration file can hold up startup, the WM thread or the end of the
  process; a superseded or retired load publishes nothing (ADR-002).
- **Refusals come before changes** (ADR-006) in every context command.
- **Argvs stay literal** from settings, project IDs and file names to the child process.
- **Captured roots** survive a context switch and a reload, and hold their files.
- **Evidence.** Each verification criterion is shown by an assertion, not by a keyword.
- **Deferred items.** Whatever the notes defer to audit gets a disposition here.
- **Canon.** The owning specs and the documents say what was delivered.

## Synthesis

The implementation does what the design says. I read all the new source against the
design and found one defect, small and already on the notes' deferred list: an empty
vector as `*project-file-source*` gave a misleading refusal. It is fixed here, as is one
missing assertion. No blocker.

**Evidence, this audit.** On `df9eb9f5`, under `nix develop`: gate, integration (232
tests, 2006 checks, 18.8 s of 25), perturb and check-config all pass. After the two fixes
all four pass again (gate: 33237 and 451 checks, 0 lint warnings), so POL-001 and POL-002
hold. `doctrine slice verify-vt` passes, but it only looks for
keywords, so a pi delegate compared each criterion with its assertions. It raised seven
gaps; I checked them, and one was real (F-2). In the live session the registry is `ready`
with 21 active projects, all three associations resolve, and the JSON and TOML hold the
same 22 projects.

**Not examined.** I did not repeat the implementers' mutation tests, rehearse the
rollback, or launch Ghostty, Kitty or the pickers. That the pickers work rests on the
user's confirmation in PHASE-11. The second delegate, for the documents, stopped at its
context limit without an answer; I read `docs/projects.md` and the added passages of the
others myself.

**How it holds together.** A load runs on its own thread and may take for ever. Only its
last step matters to others: inside the host's gate it checks that it is still the newest
load and that the host is live, replaces the exports, then publishes. The WM thread never
takes the gate, so a stuck file or disk cannot stall it. The tests that bear on this are
`t/project-host.lisp` (superseded, refused, busy and retired loads, by barriers) and
`t/projects-headless.lisp` (a declaration file that never returns, in a real session).

**Accepted.**

- At most two loads can be unfinished. Two declaration files that both hang leave reload
  refused until orrery restarts.
- The two exports are replaced one after the other, so TOML can be ahead after a failure.
- The end of the process waits at most 5 s for a commit (F-6).
- The library runs on SBCL only (F-4).

**Standing risks.** The rollback now needs the config and the core together and has not
been rehearsed. `visit-project` ships with a flow the user finds poor (F-8, IMP-239).

## Reconciliation Brief

### Per-slice (direct edit)

- **design.md §3, Host settings and reload control (F-6).** Say that teardown's wait for an
  admitted commit is bounded: 5 s in `main`, the rest of its timeout in `stop`, then a line
  on stderr. Say that when river ends a REPL session with no `stop` waiting, the host
  retires and nobody waits; the commit finishes once, on its own thread.
- **design.md §1 (F-4).** The library's locks are portable; the library is SBCL-only
  (`sb-unicode`, `sb-ext:compare-and-swap`).
- **Selectors (F-7).** Load-bearing: `doctrine slice selector add` with intent
  `design-target` for `src/commands/file-actions.lisp`, `src/commands/queries.lisp`,
  `src/session/programs.lisp`, `src/session/restart-state.lisp`, `src/wm/wm.lisp`,
  `docs/architecture.md`, `docs/contexts.md`, `docs/layout.md` and `t/**`; and
  `doctrine slice selector rm` for `config/**`, which is in another repository. Mirror both
  in design.md §7, Code impact. `notes.md` stays undeclared: PHASE-11's range is notes only.

### Governance/spec (REV)

- **SPEC-001 § Startup and shutdown (F-3).** `spawn` takes a shell string or an argv, with
  an optional directory, and checks an argv and a directory before launch. `main` requests
  the first project load after the init file and before it releases the hold, and waits for
  nothing. Tear-down retires the project host. `main`'s cleanup ends with
  `close-project-host`, after the control socket, for at most 5 s; `stop` waits for it with
  what is left of its timeout. Add a short passage on the project host: ticket, two
  unfinished loads, gate, status by mailbox. Add `src/session/projects.lisp` and
  `src/session/programs.lisp` to the sources.
- **SPEC-008 (F-4).** Present tense in place of "planned under SL-053"; expand the sources
  over `projects/`; state that it runs on SBCL only; status from draft as its evidence allows.
- **REQ-070, REQ-071, REQ-072, REQ-073 (F-4).** Record coverage, then status active.
  Evidence: `projects/t/declarations.lisp` and `relations.lisp`; `paths.lisp`; `system.lisp`,
  `snapshots.lisp`, `reload.lisp` and `publication.lisp`; `exports.lisp` and
  `publication.lisp`.
- **SPEC-005 § The exports and § Defaults (F-5).** Add the three path settings to the Session
  group; to the commands layer's paragraph the roles, adapters, `open-terminal`,
  `*file-actions*`, `default-file-actions`, `*project-file-source*` and the four project
  readers. `t/layers.lisp` is the checked list. Say that the roles are settings, not an
  extension kind.
- **SPEC-003 § The sequence (F-5).** The `project` attribute holds a project ID, read and
  written by the project commands; an unknown ID is kept; only sequence contexts take one
  through them; the registry never creates, renames or moves a context.
- **SPEC-006 § Modes (F-5).** `project-mode`, one-shot, on Super+a.
- **PRD-003, Promoting a prototype (F-5).** SL-053 has since promoted the registry, root
  resolution and launchers.

## Reconciliation Outcome

The user agreed to the drafts, to REV-058 and to the closure on 2026-12-24 ("y").

### Direct edits applied

- design.md §1: the locks are portable, the library is SBCL-only (F-4).
- design.md §3, Host settings and reload control: the bounded wait for an admitted
  commit, and a REPL session that river ends with no `stop` waiting (F-6).
- Selectors: nine `design-target` entries added, `config/**` removed, and the four
  entries under `t/` that `t/**` covers removed; design.md §7, Code impact, mirrors
  them. Conformance: 78 conformant, none undelivered, `notes.md` alone undeclared
  as the brief intends (F-7).

### REVs completed

- REV-058 (`reconcile-sl-053`): done. SPEC-001 (F-3); SPEC-008, and REQ-070 to
  REQ-073 → active, by REC-012 to REC-015 (F-4); SPEC-003, SPEC-005, SPEC-006 and
  PRD-003 (F-5). SPEC-008 stays `draft`, as every spec here is.

Coverage for the four requirements is an agent's attestation (VA) on the audit's
evidence. `doctrine coverage show SPEC-008` reads it as stale, a known
defect (ISS-011); REC-016 accepts the status so that the slice can close.

### No write needed

- F-1, F-2: fixed during the audit.
- F-8, F-9: follow-ups in IMP-239 and CHR-027.
- F-10, F-11, F-12: tolerated; the rationale is in each disposition.
