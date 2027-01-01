# SL-058: brief for the audit

Asked for by the user, 2027-01-01: an orchestrated audit, with several code reviewers who have different mandates and, given
the volume, different files. The mandates named by the user: correctness, test quality, maintainability. The split below is
the seat's proposal. The auditor adjusts it to the final diff.

## Size

From 5c255043 (the baseline) to the end of PHASE-17: source 44 files, +4640 -1948; tests 74 files, +15619 -1244. Notes.md, "For
the audit", has it by area, and what the run itself thinks most worth a second look. The `evidence-*` files beside this one
hold the proofs, the map from rules to tests, the changed assertions and the list for reconcile.

## Threads

Each reviewer gets one mandate and one set of files, and reports only inside them. A fault seen elsewhere is one line for
the orchestrator.

| thread | mandate | files |
|---|---|---|
| C1 | correctness: displays coming and going | `monitor`, `displacement` in `src/model` and `src/wm`; the settling, its retry and the order of events in `src/wm/wm.lisp`; `display` |
| C2 | correctness: restart file | `src/model/restart-state.lisp`, `src/wm/restore.lisp`, the saver; formats 14 and 15, refusal, old files |
| C3 | correctness: commands, focus, moves, holds | `src/commands/`, `src/wm/` `context`, `membership`, `seat`, `pads`, `tiers`; direction |
| C4 | correctness: what is drawn and said | `chrome`, `plan`, `events`, `drag`, cutting at the edge; queries and the control socket |
| T1 | test quality: displays | `t/displacement*`, `t/display-properties`, `t/monitor*`, `t/output*`, their fixtures |
| T2 | test quality: the rest | the other changed files in `t/`; above all, **assertions changed in tests older than the slice** |
| M1 | maintainability: composition, repetition, coupling, cohesion, single responsibility, names | all of `src/`, by one reader, since repetition crosses files |
| D1 | conformance: criteria, design, rulings, decisions in the Autonomy log | plan.toml, design.md, notes.md against the source |

- **Correctness:** attack by running, not only by reading. `.doctrine/state/slice/058/harness/` has random-session and
  old-against-new scripts (gitignored: only in the workspace that did the work, so audit before removing it).
- **Tests:** would this test fail if the behaviour broke? STD-001 to STD-005. Is a random test's own record independent of
  the source? Notes.md names tests never seen red. Cost too: the unit suite takes 17 to 19 s against a 5 s budget
  (16.5 s before PHASE-05), and integration stood at 21.4 s of 25 s after PHASE-13.
- **Maintainability:** the slice was written in about twenty charters by workers who did not see each other's code, so look
  for the same idea written twice, helpers with one caller, and interim code whose phase has passed. It should end with
  less code. Edge-case machinery that no likely case needs is a finding as well.

## Order

1. D1 and the measuring first: they settle the file sets and what was decided on purpose.
2. C1 to C4, T1, T2, M1 in parallel, read-only. Each that builds uses its own copy of the fasl cache (`cp -a`), and takes the
   river lock for any run that starts a river.
3. One pass over all findings: merge duplicates, then have each tried by someone who did not raise it. Only what survives
   goes on the one RV ledger, with severity and a reproduction.
4. Repairs: correctness first, each with a test; maintainability after, when behaviour is settled. Then a second read of the
   repairs only, the gate, integration, `just perturb`, and lint from an empty cache.

## Give every reviewer

- The user's rulings in notes.md ("Implementation run"): they override the locked design where they differ.
- What is known already, so that it is not found again: ISS-091, ISS-093 to ISS-101, CHR-062 to CHR-064, IMP-276, IMP-277, and the "accepted"
  and "deferred" lines of the Autonomy log.
- The trial on two real displays is deferred by the user until after the slice. It is not a finding.

## Models (user, 2027-01-01)

Mostly Anthropic models; pi as a decent second set of eyes; Codex with Sol where it really counts. This replaces the
implementation run's rule of no pi and no quotient, for the audit only. The assignment below is the seat's proposal.

| who | what |
|---|---|
| Anthropic | every thread's main reviewer: Opus for C1 to C4, T1 and M1; Sonnet may do T2 and D1, which compare against a list. Also the trying of findings, and the repairs |
| pi (quotient, read-only) | a second read of C3, C4, T2 and M1, separate from the first and without its findings. Its findings are leads until tried: it can invent details. It cannot see images or the scratch directory |
| Codex, Sol | C1 and C2, where a fault loses windows or a saved session; then the second read of the repairs to them |

Model names and tiers are in the user's global CLAUDE.md. Before the first Codex run, list the current models and tell the
user if one supersedes Sol. The strongest tier needs the user's yes first.
