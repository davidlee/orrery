# ISS-011: Coverage evidence verifies green yet the requirement reads stale, and acceptance criteria are not addressable

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found 2026-12-06 while preparing IMP-034's requirement-verification items.
Two defects in `doctrine coverage` (0.48.3), one blocking the other's use.

## 1. `observed` never leaves `stale`

A VT cell whose check runs green still leaves the requirement's rollup at
`observed = stale`. Repro, from a clean tree with `main` promoted:

```
doctrine coverage record --slice 007 --requirement REQ-033 --change SL-007 \
  --mode VT --command echo --command OK \
  --matcher-source stdout --matcher-pattern OK
doctrine coverage verify 007        # SL-007/REQ-033/SL-007/VT: planned→verified
doctrine coverage show REQ-033      # REQ-033 │ pending │ stale │ Indeterminate
```

Ruled out by probe, each reverting after reading:

| variable | tried | result |
|---|---|---|
| mode | VT (verified), VA (`status = verified`) | stale both |
| slice state | done (SL-001, SL-007), started (SL-010) | stale both |
| authored status | `pending`, `active` | stale both |
| unpromoted trunk | before promoting; `git_anchor` then a commit behind `main` | stale |
| anchor at HEAD | after promoting, `git_anchor` = git HEAD = `main` = `7be31be0` | stale |
| re-derivation | `coverage verify --all` re-confirms green | stale |
| committing the cell | record → commit → show | stale |

The stored entry is exactly `slice, requirement, contributing_change, mode,
status = "verified", git_anchor`, plus the check. The schema also carries
**`touched_paths`, which `coverage record` never populates** in any variant
tried (`stdout` matcher, `file:<glob>` matcher, VA, literal command). If
freshness is derived from touched paths, `record` cannot supply them; if it
is derived from something else, that something is not visible in the corpus.

No shipped reference documents the derivation — `lib:reference/glossary.md`,
`using-doctrine.md`, `governance.md` and `doctrine.toml.example` mention
`coverage` and none of them its semantics. Raised to the user, who maintains
doctrine; the answer is not yet recorded here, so a fresh context must ask
rather than re-derive.

## 2. Acceptance criteria are not addressable

Criteria are a plain string array in the requirement's TOML — no ids, no
per-criterion cell. And the cell key is a 4-tuple (slice, requirement,
contributing_change, mode): recording a second cell with the same 4-tuple
**overwrites** the first (verified by recording two VTs for REQ-024; only the
last survived). So per-criterion evidence cannot be expressed at all, and
"one cell per requirement per contributing slice per mode" is the ceiling.

If criteria are meant to be the unit of evidence, `record` needs a criterion
selector and a wider key. If not, the composite-check encoding in IMP-034 is
the honest alternative and the verb's documentation should say so.

## Impact

IMP-034's items 6–8 all direct the reader to "record the evidence with
`doctrine coverage`" and then set status. Following that produces a corpus
of cells that all read `stale`, i.e. evidence that cannot be told apart from
no evidence. Do not bulk-record until this is settled.

## Cause of defect 1 (2026-12-31, doctrine 0.49.0)

A missing input to `coverage record`. The verification mode makes no difference: a passing
`VT` reads `stale` too.

- An entry is fresh when no commit since its `git_anchor` touches its `touched_paths`. With
  no paths the answer is "unknown" (`commits_touching`, doctrine's `src/git.rs:2648`), and
  `coverage show` prints unknown as `stale`.
- `coverage record` always stores an empty list, and has no option to set one
  (doctrine's `src/coverage_store.rs:381`). So no entry it records can read as verified.
- Doctrine met this in its own SL-265 (`notes.md:227`) and names the same workaround. Filed
  there as doctrine's ISS-555, 2026-12-31.

Run in a scratch clone of this repository, on REQ-033:

| step | `observed` |
|---|---|
| `record`, then `verify` | `stale` |
| `touched_paths = ["src/wm/wm.lisp"]` added to the entry by hand | `verified` |
| a commit that touches that file | `stale` |
| `verify` again | `verified` |

So expiry and repeating work as intended once an entry has paths. IMP-034 can go on with
hand-added paths, or wait for an option on `record`. Defect 2 is unchanged; doctrine's IDE-014
asks what a requirement's criteria are for.

## Resolved (2026-12-31)

**Defect 1 is fixed in doctrine** (its ISS-555, commit `7568806ad`). `coverage record` now
requires `--touches <PATH>`, repeatable, and `show` says `unknown` when evidence has no paths.
Checked with the installed binary in a scratch clone, on REQ-033: `verified` after `verify`,
and `stale` after a commit to the named file.

**Defect 2 is by design.** Doctrine's IDE-014 says that criteria are optional elaboration, and
that evidence belongs to the requirement. So several criteria share one check, as IMP-034's
proposed encoding has it.

Entries recorded before the fix have no paths. They need a fresh `record`, or paths added by
hand.
